-- Neovim's own keys come first; a mapping here has to add something they lack.
-- LSP keys are in lsp.lua, search keys in plugins.lua.
local map = vim.keymap.set

map('', '<F1>', '<Nop>')

-- This config's init.lua ($MYVIMRC is only the stub setup.sh generates)
local config_dir = vim.fs.normalize(vim.fs.joinpath(vim.fs.dirname(debug.getinfo(1, 'S').source:sub(2)), '../..'))
map('n', '<leader>rc', function()
    vim.cmd.edit(vim.fn.fnameescape(vim.fs.joinpath(config_dir, 'init.lua')))
end, { desc = 'Edit Neovim config' })

map('n', '<leader>.', function()
    vim.cmd.edit(vim.fn.fnameescape(vim.fn.expand('%:p:h')))
end, { desc = "Browse this file's directory" })

-- Move lines
map('n', '<A-j>', ':m .+1<CR>==', { silent = true, desc = 'Move line down' })
map('n', '<A-k>', ':m .-2<CR>==', { silent = true, desc = 'Move line up' })
map('x', '<A-j>', ":m '>+1<CR>gv=gv", { silent = true, desc = 'Move selection down' })
map('x', '<A-k>', ":m '<-2<CR>gv=gv", { silent = true, desc = 'Move selection up' })

-- Undo tree (bundled with Neovim)
map('n', '<leader>u', function()
    vim.cmd.packadd('nvim.undotree')
    require('undotree').open({ command = 'botright 45vnew' })
end, { desc = 'Undo tree' })

-- Open buffers, most recent first
map('n', '<leader>fb', function()
    local buffers = vim.fn.getbufinfo({ buflisted = 1 })
    table.sort(buffers, function(a, b) return a.lastused > b.lastused end)
    vim.ui.select(buffers, {
        prompt = 'Buffers',
        format_item = function(buf)
            local name = buf.name == '' and '[No Name]' or vim.fn.fnamemodify(buf.name, ':~:.')
            return name .. (buf.changed == 1 and ' [+]' or '')
        end,
    }, function(buf)
        if buf then
            vim.api.nvim_set_current_buf(buf.bufnr)
        end
    end)
end, { desc = 'Buffers' })
