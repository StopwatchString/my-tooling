vim.bo.commentstring = '// %s'

-- Trim trailing whitespace on save. Only here: other filetypes can depend on it.
vim.api.nvim_create_autocmd('BufWritePre', {
    group = vim.api.nvim_create_augroup('base.jai.' .. vim.api.nvim_get_current_buf(), {}),
    buffer = 0,
    callback = function()
        local view = vim.fn.winsaveview()
        vim.cmd([[keeppatterns %s/\s\+$//e]])
        vim.fn.winrestview(view)
    end,
})
