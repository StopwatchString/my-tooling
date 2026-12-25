vim.g.mapleader = ' '
vim.g.maplocalleader = ' '

-- In-place restart, first so it works even when something below is broken
vim.keymap.set('n', '<leader>R', function()
    local session = vim.fn.stdpath('state') .. '/restart_session.vim'
    vim.cmd('mksession! ' .. vim.fn.fnameescape(session))
    vim.cmd('restart source ' .. vim.fn.fnameescape(session))
end, { desc = 'Restart Neovim' })

-- Each module loads on its own, so a broken one doesn't take down the rest.
-- plugins is last: it's the only one that needs the network (first run).
local modules = { 'options', 'autocmds', 'keymaps', 'bookmarks', 'treesitter', 'lsp', 'plugins' }
for _, name in ipairs(modules) do
    local ok, err = pcall(require, 'base.' .. name)
    if not ok then
        vim.notify(('Failed to load base.%s: %s'):format(name, err), vim.log.levels.ERROR)
    end
end
