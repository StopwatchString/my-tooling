vim.filetype.add({ extension = { jai = 'jai' } })

-- Parsers whose name differs from the filetype
vim.treesitter.language.register('bash', 'sh')
vim.treesitter.language.register('json', 'jsonc')

-- Highlight every filetype that has a parser and queries. Neovim bundles a few
-- (C, Lua, Markdown, ...); NixOS adds more in nixos-config's
-- modules/common/nvim-parsers.nix. The rest keep Vim's regex syntax.
vim.api.nvim_create_autocmd('FileType', {
    group = vim.api.nvim_create_augroup('base.treesitter', {}),
    callback = function(ev)
        local lang = vim.treesitter.language.get_lang(ev.match)
        if lang and vim.treesitter.language.add(lang) and vim.treesitter.query.get(lang, 'highlights') then
            vim.treesitter.start(ev.buf, lang)
        end
    end,
})
