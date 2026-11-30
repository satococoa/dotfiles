local M = {}

-- The third result distinguishes a missing tool from one that may still be starting.
local function typescript_hint(buf, root, major)
  local hint, workspace, missing
  root(buf, function(dir)
    workspace = dir
    local version = major(dir)
    if not version then
      missing = true
      hint = 'TypeScript がワークスペースに見つかりません。まず案件の手順で依存をインストールしてください。'
    elseif version < 7 then
      missing = vim.fn.executable(vim.fs.joinpath(dir, 'node_modules/.bin/typescript-language-server')) ~= 1
      hint = missing
          and 'TS 6 以前: 案件の開発依存に typescript-language-server を追加してください（pnpm なら pnpm add -D typescript-language-server）。'
        or 'ts_ls の実行ファイルはあります。接続しない場合は :checkhealth vim.lsp を確認してください。'
    else
      missing = vim.fn.executable(vim.fs.joinpath(dir, 'node_modules/.bin/tsc')) ~= 1
      hint = missing and 'TS 7 以降: 案件の node_modules/.bin/tsc が見つかりません。依存の導入状況を確認してください。'
        or 'TS 7 以降: 案件の tsc を利用します。接続しない場合は :checkhealth vim.lsp を確認してください。'
    end
  end)
  return hint or 'Node 向けの TS 設定の対象外です。Deno など、案件のツールチェーンを確認してください。',
    workspace, missing
end

local function typescript_project(buf, dir)
  if not dir then return false end
  local config = vim.fs.root(buf, { 'tsconfig.json', 'jsconfig.json' })
  if config and (config == dir or vim.startswith(config, dir .. '/')) then return true end
  local read, lines = pcall(vim.fn.readfile, vim.fs.joinpath(dir, 'package.json'))
  if not read then return false end
  local ok, manifest = pcall(vim.json.decode, table.concat(lines, '\n'))
  if not ok or type(manifest) ~= 'table' then return false end
  for _, field in ipairs({ 'dependencies', 'devDependencies' }) do
    if type(manifest[field]) == 'table' and manifest[field].typescript then return true end
  end
  return false
end

local function automatic_hints(ts_root, ts_major, preferred)
  local announced = {}
  local function notify_once(root, reason, message)
    root = vim.uv.fs_realpath(root) or vim.fs.normalize(root)
    local key = root .. '\n' .. reason
    if announced[key] then return end
    announced[key] = true
    vim.schedule(function()
      vim.notify(message .. ' ほかの候補は :LspSuggest。', vim.log.levels.WARN, { title = 'Project LSP' })
    end)
  end

  local function missing_hint(buf)
    if vim.bo[buf].buftype ~= '' or vim.api.nvim_buf_get_name(buf) == '' then return end
    local ft = vim.bo[buf].filetype
    if vim.tbl_contains(vim.lsp.config.ts_ls.filetypes, ft) then
      local hint, root, missing = typescript_hint(buf, ts_root, ts_major)
      if missing and typescript_project(buf, root) then notify_once(root, 'typescript', hint) end
    elseif ft == 'go' and vim.fn.executable('gopls') ~= 1 then
      local root = vim.fs.root(buf, { 'go.work', 'go.mod' })
      if root then notify_once(root, 'gopls', 'Go プロジェクトに gopls がありません。必要なら :MasonInstall gopls の後に Neovim を開き直してください。') end
    elseif ft == 'ruby' and vim.fn.executable('ruby-lsp') ~= 1 then
      local root = vim.fs.root(buf, 'Gemfile')
      if root then notify_once(root, 'ruby_lsp', 'Ruby プロジェクトに ruby-lsp がありません。案件の Ruby を有効にし、案件の導入手順を確認してください。個人で使うなら gem install ruby-lsp。') end
    end
  end

  vim.api.nvim_create_autocmd({ 'FileType', 'BufEnter' }, {
    group = vim.api.nvim_create_augroup('ProjectLspHints', { clear = true }),
    desc = 'プロジェクトで必要な LSP 実行ファイルの不足を案内',
    callback = function(event)
      if event.buf == vim.api.nvim_get_current_buf() then missing_hint(event.buf) end
    end,
  })

  local watched = vim.tbl_keys(preferred)
  vim.list_extend(watched, { 'ts_ls', 'tsc' })
  for _, name in ipairs(watched) do
    local existing = vim.lsp.config[name].on_exit
    local callbacks = type(existing) == 'table' and vim.list_extend({}, existing) or (existing and { existing } or {})
    table.insert(callbacks, function(code, signal, id)
      if vim.v.exiting ~= vim.NIL or (code == 0 and (signal == 0 or signal == 15)) then return end
      local client = vim.lsp.get_client_by_id(id)
      local root = client and client.config.root_dir
      if type(root) == 'string' and not client.initialized then
        notify_once(root, name .. ':startup', name .. ' が初期化前に終了しました。:checkhealth vim.lsp で実行ファイルとログの場所を確認してください。')
      end
    end)
    vim.lsp.config(name, { on_exit = callbacks })
  end
end

function M.setup(ts_root, ts_major, preferred)
  automatic_hints(ts_root, ts_major, preferred)
  vim.api.nvim_create_user_command('LspSuggest', function()
    local buf = vim.api.nvim_get_current_buf()
    local ft = vim.bo[buf].filetype
    if ft == '' then
      vim.api.nvim_echo({ { 'ファイルタイプが未判定です。形式や案件のエディタ設定を確認してください。' } }, true, {})
      return
    end

    local clients = vim.lsp.get_clients({ bufnr = buf })
    local active = {}
    for _, client in ipairs(clients) do active[client.name] = true end
    local lines = { 'LSP 候補 (' .. ft .. ')：インストールは実行しません。' }
    local ok, mappings = pcall(require('mason-lspconfig').get_mappings)
    local packages = ok and mappings.lspconfig_to_package or {}
    local registry = require('mason-registry')
    local configs = {}
    for _, path in ipairs(vim.api.nvim_get_runtime_file('lsp/*.lua', true)) do
      configs[vim.fn.fnamemodify(path, ':t:r')] = true
    end

    local ts_hint
    local primary, other = {}, {}
    for _, name in ipairs(vim.tbl_keys(configs)) do
      local loaded, config = pcall(function() return vim.lsp.config[name] end)
      if loaded and config and vim.tbl_contains(config.filetypes or {}, ft) then
        local pkg = packages[name]
        local cmd = type(config.cmd) == 'table' and config.cmd[1]
        local hint
        if active[name] then
          hint = '接続済み'
        elseif name == 'ts_ls' or name == 'tsc' then
          if not active.ts_ls and not active.tsc then
            ts_hint = ts_hint or typescript_hint(buf, ts_root, ts_major)
          end
        elseif name == 'ruby_lsp' then
          hint = '案件の Ruby で gem install ruby-lsp'
        elseif name == 'marksman' and vim.fn.executable('marksman') ~= 1 then
          hint = '必要なら mise use -g marksman'
        elseif cmd and vim.fn.executable(cmd) == 1 then
          hint = '実行ファイルあり。 :checkhealth vim.lsp で状態を確認'
        elseif pkg and registry.has_package(pkg) then
          hint = registry.is_installed(pkg) and 'Mason 導入済み。 :checkhealth vim.lsp で状態を確認'
            or ':MasonInstall ' .. pkg
          if name ~= 'gopls' and name ~= 'lua_ls' then
            hint = hint .. '（導入後は LSP の有効化も必要）'
          end
        else
          hint = '導入方法は案件の手順か上流のドキュメントを確認'
        end
        if hint then
          local group = (active[name] or preferred[name] or vim.lsp.is_enabled(name)) and primary or other
          table.insert(group, name .. ': ' .. hint)
        end
      end
    end
    if ts_hint then table.insert(primary, 'TypeScript: ' .. ts_hint) end
    table.sort(primary)
    table.sort(other)
    vim.list_extend(lines, primary)
    if #other > 0 then
      table.insert(lines, 'その他、ファイルタイプが一致する候補:')
      vim.list_extend(lines, other)
    end
    if #lines == 1 then
      table.insert(lines, '登録済みの候補はありません。案件の README や公式のエディタ設定を確認してください。')
    end
    vim.api.nvim_echo({ { table.concat(lines, '\n') } }, true, {})
  end, { desc = '現在のファイルの LSP 候補と導入方法を表示' })
end

return M
