-- Each server's settings are in nvim/lsp/<name>.lua. This maps a server to the
-- program it runs, and skips it where that isn't installed: not every machine
-- has every toolchain (NixOS: nixos-config's modules/common/languages.nix).
local servers = {
    clice = 'clice',
    gopls = 'gopls',
    jails = 'jails',
    jdtls = 'jdtls',
    lua_ls = 'lua-language-server',
    neocmakelsp = 'neocmakelsp',
    nixd = 'nixd',
    ols = 'ols',
    rust_analyzer = 'rust-analyzer',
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

        local function map(lhs, rhs, desc)
            vim.keymap.set('n', lhs, rhs, { buffer = ev.buf, desc = desc })
        end
        map('gd', vim.lsp.buf.definition, 'Go to definition')
        map('gD', vim.lsp.buf.declaration, 'Go to declaration')
        map('gi', vim.lsp.buf.implementation, 'Go to implementation')
        map('gr', vim.lsp.buf.references, 'References')
        map('gy', vim.lsp.buf.type_definition, 'Go to type definition')
        map('<C-k>', vim.lsp.buf.signature_help, 'Signature help')
        map('<leader>ca', vim.lsp.buf.code_action, 'Code action')
        map('<leader>rn', vim.lsp.buf.rename, 'Rename')
    end,
})

-- Diagnostics popup
vim.o.updatetime = 0
vim.api.nvim_create_autocmd('CursorHold', {
    group = vim.api.nvim_create_augroup('base.diagnostics', {}),
    callback = function()
        vim.diagnostic.open_float(nil, { focusable = false })
    end,
})
vim.keymap.set('n', ']d', function() vim.diagnostic.jump({ count = 1, float = true }) end)
vim.keymap.set('n', '[d', function() vim.diagnostic.jump({ count = -1, float = true }) end)
vim.keymap.set('n', ']e', function()
    vim.diagnostic.jump({ count = 1, severity = vim.diagnostic.severity.ERROR })
end, { desc = 'Next error' })
vim.keymap.set('n', '[e', function()
    vim.diagnostic.jump({ count = -1, severity = vim.diagnostic.severity.ERROR })
end, { desc = 'Previous error' })
