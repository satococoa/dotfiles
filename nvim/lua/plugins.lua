local sources = {
  'folke/which-key.nvim',
  'nvim-mini/mini.pick',
  'nvim-tree/nvim-tree.lua',
  'stevearc/aerial.nvim',
  'neovim/nvim-lspconfig',
  'mason-org/mason.nvim',
  'mason-org/mason-lspconfig.nvim',
  'MeanderingProgrammer/render-markdown.nvim',
  'lewis6991/gitsigns.nvim',
}
local specs = {}
for _, source in ipairs(sources) do
  table.insert(specs, { src = 'https://github.com/' .. source })
end
vim.pack.add(specs, { confirm = false })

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
require('render-markdown').setup({})
require('gitsigns').setup({})
