local function root()
  return vim.fs.root(0, '.git') or vim.fn.getcwd()
end

local function map(key, action, desc, buffer)
  vim.keymap.set('n', '<leader>' .. key, action, { desc = desc, buffer = buffer })
end

local pick = require('mini.pick').builtin
map('e', function()
  require('nvim-tree.api').tree.toggle({ path = root() })
end, 'ファイルツリー')
map('f', function()
  pick.files(nil, { source = { cwd = root() } })
end, 'ファイル検索')
map('g', function()
  pick.grep_live(nil, { source = { cwd = root() } })
end, '全文検索')
map('b', pick.buffers, 'バッファ一覧')
map('o', '<cmd>AerialToggle!<cr>', 'アウトライン')

vim.api.nvim_create_autocmd('FileType', {
  pattern = 'markdown',
  callback = function(event)
    vim.wo.wrap = true
    vim.wo.linebreak = true
    vim.wo.breakindent = true
    map('m', '<cmd>RenderMarkdown buf_toggle<cr>', 'Markdown 表示切替', event.buf)
  end,
})

local actions = {
  { 's', 'workspace/symbol', vim.lsp.buf.workspace_symbol, 'シンボル検索' },
  { 'd', 'textDocument/definition', vim.lsp.buf.definition, '定義へ移動' },
  { 'r', 'textDocument/references', vim.lsp.buf.references, '参照を検索' },
  { '=', 'textDocument/formatting', vim.lsp.buf.format, '整形' },
}
vim.api.nvim_create_autocmd({ 'LspAttach', 'LspDetach' }, {
  callback = function(event)
    vim.schedule(function()
      if not vim.api.nvim_buf_is_valid(event.buf) then return end
      for _, action in ipairs(actions) do
        if #vim.lsp.get_clients({ bufnr = event.buf, method = action[2] }) > 0 then
          map(action[1], action[3], action[4], event.buf)
        else
          pcall(vim.keymap.del, 'n', '<leader>' .. action[1], { buffer = event.buf })
        end
      end
    end)
  end,
})
local servers = {
  ruby_lsp = 'ruby-lsp', gopls = 'gopls',
  marksman = 'marksman', lua_ls = 'lua-language-server',
}
for name, executable in pairs(servers) do
  if vim.fn.executable(executable) == 1 then vim.lsp.enable(name) end
end

-- Resolve availability for each workspace when the server is project-local.
local ts_root = vim.lsp.config.ts_ls.root_dir
vim.lsp.config('ts_ls', {
  root_dir = function(buffer, on_dir)
    ts_root(buffer, function(dir)
      local local_cmd = vim.fs.joinpath(dir, 'node_modules/.bin/typescript-language-server')
      if vim.fn.executable(local_cmd) == 1 or vim.fn.executable('typescript-language-server') == 1 then
        on_dir(dir)
      end
    end)
  end,
})
vim.lsp.enable('ts_ls')
