local M = {}

local function typescript_hint(buf, root, major)
  local hint
  root(buf, function(dir)
    local version = major(dir)
    if not version then
      hint = 'TypeScript がワークスペースに見つかりません。まず案件の手順で依存をインストールしてください。'
    elseif version < 7 then
      if vim.fn.executable(vim.fs.joinpath(dir, 'node_modules/.bin/typescript-language-server')) == 1 then
        hint = 'ts_ls の実行ファイルはあります。接続しない場合は :checkhealth vim.lsp を確認してください。'
      else
        hint = 'TS 6 以前: 案件の開発依存に typescript-language-server を追加してください（pnpm なら pnpm add -D typescript-language-server）。'
      end
    elseif vim.fn.executable(vim.fs.joinpath(dir, 'node_modules/.bin/tsc')) == 1 then
      hint = 'TS 7 以降: 案件の tsc を利用します。接続しない場合は :checkhealth vim.lsp を確認してください。'
    else
      hint = 'TS 7 以降: 案件の node_modules/.bin/tsc が見つかりません。依存の導入状況を確認してください。'
    end
  end)
  return hint or 'Node 向けの TS 設定の対象外です。Deno など、案件のツールチェーンを確認してください。'
end

function M.setup(ts_root, ts_major, preferred)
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
