local sources = {
  'folke/which-key.nvim',
  'nvim-mini/mini.pick',
  'nvim-tree/nvim-tree.lua',
  'stevearc/aerial.nvim',
  'neovim/nvim-lspconfig',
  'mason-org/mason.nvim',
  'mason-org/mason-lspconfig.nvim',
  'blackhat-7/vellum.nvim',
  'lewis6991/gitsigns.nvim',
}
local specs = { { src = 'https://github.com/catppuccin/nvim', name = 'catppuccin' } }
for _, source in ipairs(sources) do
  table.insert(specs, { src = 'https://github.com/' .. source })
end
vim.api.nvim_create_autocmd('PackChanged', {
  callback = function(event)
    local data = event.data
    if data.spec.name == 'vellum.nvim' and (data.kind == 'install' or data.kind == 'update') then
      dofile(data.path .. '/build.lua')
    end
  end,
})

vim.pack.add(specs, { confirm = false })
vim.cmd.colorscheme('catppuccin-frappe')

require('which-key').setup({
  delay = 200,
  triggers = { { '<leader>', mode = 'n' } },
  icons = { mappings = false },
})
require('mini.pick').setup()
require('nvim-tree').setup({
  view = { width = 23 },
  renderer = { icons = { show = { file = false, folder = false, git = false } } },
})
require('aerial').setup({
  backends = { 'lsp', 'markdown', 'treesitter' },
  layout = { default_direction = 'right', min_width = 16, max_width = 28 },
})
require('vellum').setup({})
require('gitsigns').setup({})

vim.api.nvim_create_user_command('PluginsUpdate', function(args)
  local names
  if args.args ~= '' then names = { args.args } end
  vim.pack.update(names)
end, {
  nargs = '?',
  desc = 'プラグイン更新を確認',
  complete = function(prefix)
    local names = {}
    for _, plugin in ipairs(vim.pack.get()) do
      if vim.startswith(plugin.spec.name, prefix) then table.insert(names, plugin.spec.name) end
    end
    return names
  end,
})
