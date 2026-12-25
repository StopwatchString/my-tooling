-- TypeScript 7's built-in server. Older versions of tsc don't have one.
return {
    cmd = { 'tsc', '--lsp', '--stdio' },
    filetypes = { 'javascript', 'javascriptreact', 'typescript', 'typescriptreact' },
    root_markers = { 'tsconfig.json', 'jsconfig.json', 'package.json', '.git' },
}
