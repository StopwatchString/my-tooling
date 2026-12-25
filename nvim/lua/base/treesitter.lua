vim.filetype.add({
    extension = { jai = 'jai' },
    pattern = {
        -- Templates in a Helm chart aren't valid YAML
        ['.*/templates/.*%.ya?ml'] = function(path)
            return vim.fs.root(path, 'Chart.yaml') and 'helm' or nil
        end,
        ['.*/templates/.*%.tpl'] = function(path)
            return vim.fs.root(path, 'Chart.yaml') and 'helm' or nil
        end,
    },
})

-- Parsers whose name differs from the filetype
vim.treesitter.language.register('bash', 'sh')
vim.treesitter.language.register('json', 'jsonc')
vim.treesitter.language.register('slang', 'shaderslang')
vim.treesitter.language.register('tsx', 'typescriptreact')

-- Highlight every filetype that has a parser and queries. Neovim bundles a few
-- (C, Lua, Markdown, ...); NixOS adds more in nixos-config's
-- modules/common/nvim-parsers.nix. The rest keep Vim's regex syntax.
vim.api.nvim_create_autocmd('FileType', {
    group = vim.api.nvim_create_augroup('base.treesitter', {}),
    callback = function(ev)
        local lang = vim.treesitter.language.get_lang(ev.match)
        if not lang or not vim.treesitter.language.add(lang) then
            return
        end
        -- Fails when the queries are for another version of the parser
        local ok, query = pcall(vim.treesitter.query.get, lang, 'highlights')
        if ok and query then
            vim.treesitter.start(ev.buf, lang)
        end
    end,
})
