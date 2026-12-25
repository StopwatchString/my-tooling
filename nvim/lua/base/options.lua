-- Indentation
vim.o.tabstop = 4
vim.o.shiftwidth = 4
vim.o.expandtab = true

-- Visuals
vim.o.list = true
vim.opt.listchars = { tab = '→ ', trail = '·', space = '·' }
vim.o.number = true
vim.o.signcolumn = 'yes'     -- Always shown, so diagnostics don't shift the text
vim.o.wrap = false
vim.o.scrolloff = 8
vim.o.sidescrolloff = 8
vim.o.colorcolumn = '80,120'
vim.api.nvim_set_hl(0, 'ColorColumn', { bg = '#1e1e1e' })

-- Editing
vim.o.timeoutlen = 2000
vim.o.virtualedit = 'block'  -- Visual-block selections can go past line ends
vim.opt.completeopt = { 'menuone', 'noselect', 'fuzzy', 'nosort' }

-- Files: persistent undo instead of swapfiles, save when leaving a buffer
vim.o.undofile = true
vim.o.undolevels = 10000
vim.o.swapfile = false
vim.o.autowriteall = true

-- No remote-plugin providers
vim.g.loaded_python3_provider = 0
vim.g.loaded_ruby_provider = 0
vim.g.loaded_perl_provider = 0
vim.g.loaded_node_provider = 0
