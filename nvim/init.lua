vim.g.mapleader = ' '
vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.clipboard:append('unnamedplus')
vim.opt.list = true
vim.opt.listchars = { tab = '│ ', trail = '·' }
vim.opt.updatetime = 350
vim.opt.autoread = true
vim.api.nvim_create_autocmd({ 'FocusGained', 'BufEnter', 'CursorHold' }, {
  callback = function()
    vim.schedule(function()
      if vim.fn.getcmdwintype() == '' then vim.cmd.checktime() end
    end)
  end,
})

require('plugins')
require('navigation')
