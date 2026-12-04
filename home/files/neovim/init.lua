vim.opt.expandtab = true
vim.opt.tabstop = 4
vim.opt.softtabstop = 4
vim.opt.shiftwidth = 4
vim.opt.number = true

vim.opt.termguicolors = false
vim.opt.background = "dark"
vim.cmd.colorscheme("vim")

require("nvim-autopairs").setup({})
