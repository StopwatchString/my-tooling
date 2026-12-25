local group = vim.api.nvim_create_augroup('base.autocmds', {})

-- Reopen files at the last position
vim.api.nvim_create_autocmd('BufReadPost', {
    group = group,
    callback = function(ev)
        local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
        if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(ev.buf) then
            vim.api.nvim_win_set_cursor(0, mark)
        end
    end,
})

-- Create missing parent directories on save
vim.api.nvim_create_autocmd('BufWritePre', {
    group = group,
    callback = function(ev)
        if ev.match:match('^%w%w+:[\\/][\\/]') then
            return -- skip URLs like scp://, http://
        end
        local file = vim.uv.fs_realpath(ev.match) or ev.match
        vim.fn.mkdir(vim.fs.dirname(file), 'p')
    end,
})
