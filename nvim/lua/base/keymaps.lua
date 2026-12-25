vim.keymap.set('', '<F1>', '<Nop>')

-- This config's init.lua ($MYVIMRC is only the stub setup.sh generates)
local config_dir = vim.fs.normalize(vim.fs.joinpath(vim.fs.dirname(debug.getinfo(1, 'S').source:sub(2)), '../..'))
vim.keymap.set('n', '<leader>rc', function()
    vim.cmd.edit(vim.fn.fnameescape(vim.fs.joinpath(config_dir, 'init.lua')))
end, { desc = 'Edit Neovim config' })

-- Open the project root
vim.keymap.set('n', '<leader>pr', function()
    vim.cmd.edit(vim.fn.fnameescape(vim.fs.root(0, '.git') or vim.fn.getcwd()))
end, { desc = 'Open project root' })

-- Open directory of current file
vim.keymap.set("n", "<leader>.", function()
    vim.cmd.edit(vim.fn.expand("%:p:h"))
end, { desc = "Open directory of current file" })

-- Alternate file quick flip
vim.keymap.set('n', '<leader><leader>', '<C-^>')

-- Development Accessors
vim.keymap.set('n', '<leader>dev', ':e ~/dev<CR>')

-- alt+j and alt+k for line-nudges in normal and visual mode
vim.keymap.set('n', '<A-j>', ':m .+1<CR>==', { silent = true })
vim.keymap.set('n', '<A-k>', ':m .-2<CR>==', { silent = true })
vim.keymap.set('v', '<A-j>', ":m '>+1<CR>gv=gv", { silent = true })
vim.keymap.set('v', '<A-k>', ":m '<-2<CR>gv=gv", { silent = true })

-- Set escape to be able to exit Terminal mode
vim.keymap.set('t', '<Esc>', '<C-\\><C-n>', { silent = true })

-- Window manipulation
-- Navigate between windows: <leader> + hjkl
vim.keymap.set('n', '<leader>h', '<C-w>h', { desc = 'Go to window left' })
vim.keymap.set('n', '<leader>j', '<C-w>j', { desc = 'Go to window down' })
vim.keymap.set('n', '<leader>k', '<C-w>k', { desc = 'Go to window up' })
vim.keymap.set('n', '<leader>l', '<C-w>l', { desc = 'Go to window right' })

-- Shift = duplicate current window in that direction (same buffer)
vim.keymap.set('n', '<leader>H', '<cmd>leftabove vsplit<cr>',  { desc = 'Duplicate window left' })
vim.keymap.set('n', '<leader>J', '<cmd>belowright split<cr>',  { desc = 'Duplicate window down' })
vim.keymap.set('n', '<leader>K', '<cmd>aboveleft split<cr>',   { desc = 'Duplicate window up' })
vim.keymap.set('n', '<leader>L', '<cmd>rightbelow vsplit<cr>', { desc = 'Duplicate window right' })

-- Ctrl = move current window to that edge
vim.keymap.set('n', '<leader><C-h>', '<C-w>H', { desc = 'Move window left' })
vim.keymap.set('n', '<leader><C-j>', '<C-w>J', { desc = 'Move window down' })
vim.keymap.set('n', '<leader><C-k>', '<C-w>K', { desc = 'Move window up' })
vim.keymap.set('n', '<leader><C-l>', '<C-w>L', { desc = 'Move window right' })

-- Ctrl+Shift = open terminal in that direction
local function term_split(direction)
    return function()
        local dir = vim.fn.expand('%:p:h')
        vim.cmd(direction .. ' | lcd ' .. vim.fn.fnameescape(dir) .. ' | terminal')
    end
end
vim.keymap.set('n', '<leader>th', term_split('leftabove vsplit'),  { desc = 'Terminal left' })
vim.keymap.set('n', '<leader>tj', term_split('belowright split'),  { desc = 'Terminal down' })
vim.keymap.set('n', '<leader>tk', term_split('aboveleft split'),   { desc = 'Terminal up' })
vim.keymap.set('n', '<leader>tl', term_split('rightbelow vsplit'), { desc = 'Terminal right' })

-- Close window
vim.keymap.set('n', '<leader>q', '<cmd>close<cr>', { desc = 'Close window' })

-- Comments
vim.keymap.set('n', '<leader>c', 'gcc', { remap = true, desc = 'Toggle comment line' })
vim.keymap.set('x', '<leader>c', 'gc',  { remap = true, desc = 'Toggle comment selection' })

-- Undo tree (bundled with Neovim)
vim.keymap.set('n', '<leader>u', function()
    vim.cmd.packadd('nvim.undotree')
    require('undotree').open({ command = 'botright 45vnew' })
end, { desc = 'Undo tree' })

-- Opens the OS file manager in the current location
vim.keymap.set('n', '<leader>fv', function()
    vim.ui.open(vim.fn.expand('%:p:h'))
end, { desc = 'Open file manager here' })
