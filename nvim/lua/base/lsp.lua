-- Each server's settings are in nvim/lsp/<name>.lua. This maps a server to the
-- program it runs, and skips it where that isn't installed: not every machine
-- has every toolchain (NixOS: nixos-config's modules/common/languages.nix).
local servers = {
    bashls = 'bash-language-server',
    clice = 'clice',
    glsl_analyzer = 'glsl_analyzer',
    gopls = 'gopls',
    helm_ls = 'helm_ls',
    jails = 'jails',
    jdtls = 'jdtls',
    lua_ls = 'lua-language-server',
    neocmakelsp = 'neocmakelsp',
    nixd = 'nixd',
    ols = 'ols',
    ruff = 'ruff',
    rust_analyzer = 'rust-analyzer',
    slangd = 'slangd',
    tsc = 'tsc',
    ty = 'ty',
    yamlls = 'yaml-language-server',
    zls = 'zls',
}
for name, program in pairs(servers) do
    if vim.fn.executable(program) == 1 then
        vim.lsp.enable(name)
    end
end

vim.api.nvim_create_autocmd('LspAttach', {
    group = vim.api.nvim_create_augroup('base.lsp', {}),
    callback = function(ev)
        local client = vim.lsp.get_client_by_id(ev.data.client_id)
        if client and client:supports_method('textDocument/completion') then
            vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
        end

        -- Neovim has the rest: grn rename, gra code action, grr references,
        -- gri implementation, grt type, gO symbols, K hover, insert Ctrl-S signature
        vim.keymap.set('n', 'gd', vim.lsp.buf.definition, { buffer = ev.buf, desc = 'Go to definition' })
        vim.keymap.set('n', 'gD', vim.lsp.buf.declaration, { buffer = ev.buf, desc = 'Go to declaration' })
    end,
})

vim.keymap.set({ 'n', 'x' }, '<leader>f=', function() vim.lsp.buf.format() end, { desc = 'Format' })

-- Diagnostics: full text under the current line. Built in: ]d [d, Ctrl-W d popup
vim.diagnostic.config({ virtual_lines = { current_line = true } })
vim.keymap.set('n', ']e', function()
    vim.diagnostic.jump({ count = 1, severity = vim.diagnostic.severity.ERROR })
end, { desc = 'Next error' })
vim.keymap.set('n', '[e', function()
    vim.diagnostic.jump({ count = -1, severity = vim.diagnostic.severity.ERROR })
end, { desc = 'Previous error' })
