local M = {}

-- A generic Git root alone says nothing about whether a tool is wanted.
local function specific_markers(markers)
  local result = {}
  for _, marker in ipairs(markers or {}) do
    if type(marker) == 'table' then
      local group = specific_markers(marker)
      if #group > 0 then table.insert(result, group) end
    elseif marker ~= '.git' then
      table.insert(result, marker)
    end
  end
  return result
end

function M.setup(profiles)
  local announced, index = {}, nil
  local function notify_once(root, reason, message)
    root = vim.uv.fs_realpath(root) or vim.fs.normalize(root)
    local key = root .. '\n' .. reason
    if announced[key] then return end
    announced[key] = true
    vim.schedule(function()
      vim.notify(message, vim.log.levels.WARN, { title = 'Project LSP' })
    end)
  end

  -- Build the filetype index on demand; never execute root_dir or cmd callbacks
  -- from the candidate catalog. A configured toolchain can supply its own resolver.
  local function candidates(buf)
    if not index then
      local ok, configs = pcall(vim.lsp.get_configs)
      if not ok then return {} end
      index = {}
      for _, config in ipairs(configs) do
        for _, ft in ipairs(config.filetypes or {}) do
          index[ft] = index[ft] or {}
          table.insert(index[ft], config.name)
        end
      end
    end
    local result = {}
    for _, name in ipairs(index[vim.bo[buf].filetype] or {}) do
      local p = profiles[name] or {}
      if not p.alias then
        local config = vim.lsp.config[name]
        local root, bin, install, actual
        if p.resolve then
          root, bin, install, actual = p.resolve(buf)
        else
          local markers = specific_markers(p.markers or config.root_markers)
          if #markers > 0 then root = vim.fs.root(buf, markers) end
          bin = p.cmd or (type(config.cmd) == 'table' and config.cmd[1]) or nil
          install = p.install
        end
        table.insert(result, {
          name = actual or name, root = root, bin = bin, install = install,
          managed = p.managed, enabled = vim.lsp.is_enabled(actual or name), unresolved = p.resolve and not root,
        })
      end
    end
    return result
  end

  local function status(c)
    if c.unresolved then return 'この設定に対応する作業環境を確認できません。' end
    if (c.bin and vim.fn.executable(c.bin) ~= 1) or (not c.bin and c.install) then
      if c.install then
        return c.bin and (vim.fs.basename(c.bin) .. ' が見つかりません。' .. c.install) or c.install
      end
      local ok, mappings = pcall(require('mason-lspconfig').get_mappings)
      local registry_ok, registry = pcall(require, 'mason-registry')
      local pkg = ok and mappings.lspconfig_to_package[c.name]
      if pkg and registry_ok and registry.has_package(pkg) then
        local next_step = registry.is_installed(pkg) and 'Mason の導入状況と PATH を確認してください。'
          or ('プロジェクトの導入手順を優先。Mason なら :MasonInstall ' .. pkg .. '。'
            .. (not c.managed and '導入後は LSP の有効化も必要です。' or ''))
        return c.bin .. ' が見つかりません。' .. next_step
      end
      return c.bin .. ' が見つかりません。プロジェクトの導入手順を確認してください。'
    end
    if not c.enabled then
      if c.bin and c.managed then return '実行ファイルはあります。Neovim を開き直してください。' end
      return (c.bin and '実行ファイルはありますが、' or '')
        .. ('LSP が有効になっていません。試すには :lua vim.lsp.enable(%q)'):format(c.name)
    end
    return '設定は有効です。接続しない場合は :checkhealth vim.lsp を確認してください。'
  end

  local function suggest(buf)
    if vim.bo[buf].buftype ~= '' or vim.api.nvim_buf_get_name(buf) == '' then return end
    if #vim.lsp.get_clients({ bufnr = buf }) > 0 then return end
    local best, ambiguous, score
    for _, c in ipairs(candidates(buf)) do
      if c.root then
        -- Compare proximity first, then prefer the editor's selected server.
        local rank = #c.root * 2 + ((c.managed or c.enabled) and 1 or 0)
        if not score or rank > score then
          best, ambiguous, score = c, false, rank
        elseif rank == score then
          ambiguous = true
        end
      end
    end
    if not best or ambiguous then return end
    local missing = best.bin and vim.fn.executable(best.bin) ~= 1
    if missing or not best.enabled or (not best.bin and best.install) then
      notify_once(best.root, best.name .. (missing and ':missing' or ':setup'),
        best.name .. ': ' .. status(best) .. ' 候補一覧は :LspSuggest。')
    end
  end

  vim.api.nvim_create_autocmd({ 'FileType', 'BufEnter' }, {
    group = vim.api.nvim_create_augroup('ProjectLspHints', { clear = true }),
    desc = '根拠を確認できるプロジェクトの LSP 設定不足を案内',
    callback = function(event)
      vim.schedule(function()
        if event.buf == vim.api.nvim_get_current_buf() then suggest(event.buf) end
      end)
    end,
  })

  local function report_exit(code, signal, id)
    if vim.v.exiting ~= vim.NIL or (code == 0 and (signal == 0 or signal == 15)) then return end
    local client = vim.lsp.get_client_by_id(id)
    local root = client and client.config.root_dir
    if type(root) == 'string' and not client.initialized then
      notify_once(root, client.name .. ':startup',
        client.name .. ' が初期化前に終了しました。:checkhealth vim.lsp で実行ファイルとログの場所を確認してください。')
    end
  end

  local function with_exit(callback)
    local callbacks = type(callback) == 'table' and vim.list_extend({}, callback) or (callback and { callback } or {})
    table.insert(callbacks, report_exit)
    return callbacks
  end

  -- A wildcard handles new configs without a bespoke callback. Preserve callbacks
  -- on the server configs already selected at startup, including Mason's Lua server.
  local default_exit = vim.lsp.config['*'].on_exit
  local watched = {}
  for _, cfg in ipairs(vim.lsp.get_configs({ enabled = true })) do watched[cfg.name] = true end
  for name in pairs(profiles) do watched[name] = true end
  for name in pairs(watched) do
    local cfg = vim.lsp.config[name]
    if cfg and cfg.on_exit ~= default_exit then
      vim.lsp.config(name, { on_exit = with_exit(cfg.on_exit) })
    end
  end
  vim.lsp.config('*', { on_exit = with_exit(default_exit) })

  vim.api.nvim_create_user_command('LspSuggest', function()
    local buf = vim.api.nvim_get_current_buf()
    local ft = vim.bo[buf].filetype
    local lines = { 'LSP (' .. (ft == '' and 'ファイルタイプ未判定' or ft) .. ')：インストールは実行しません。' }
    local active = {}
    for _, client in ipairs(vim.lsp.get_clients({ bufnr = buf })) do active[client.name] = true end
    local attached = vim.tbl_keys(active)
    table.sort(attached)
    for _, name in ipairs(attached) do
      table.insert(lines, name .. ': 接続済み')
    end
    local primary, other = {}, {}
    for _, c in ipairs(candidates(buf)) do
      if not active[c.name] then
        local group = not c.unresolved and (c.root or c.enabled) and primary or other
        table.insert(group, c.name .. ': ' .. status(c))
      end
    end
    table.sort(primary)
    table.sort(other)
    vim.list_extend(lines, primary)
    if #other > 0 then
      table.insert(lines, 'その他、ファイルタイプが一致する候補:')
      vim.list_extend(lines, other)
    end
    if #lines == 1 then
      table.insert(lines, '登録済みの候補はありません。プロジェクトの README や公式のエディタ設定を確認してください。')
    end
    vim.api.nvim_echo({ { table.concat(lines, '\n') } }, true, {})
  end, { desc = '現在のファイルの LSP 接続状況・候補・導入方法を表示' })
end

return M
