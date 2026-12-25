-- jdtls keeps an index per project; it must be outside the project and not shared.
return {
    cmd = function(dispatchers, config)
        local root = config.root_dir or vim.fn.getcwd()
        local data = vim.fs.joinpath(vim.fn.stdpath('cache'), 'jdtls',
            vim.fs.basename(root) .. '-' .. vim.fn.sha256(root):sub(1, 8))
        return vim.lsp.rpc.start({ 'jdtls', '-data', data }, dispatchers, { cwd = root })
    end,
    filetypes = { 'java' },
    -- The wrappers and settings files are at the top of a multi-module project.
    root_markers = {
        { 'gradlew', 'mvnw', 'settings.gradle', 'settings.gradle.kts' },
        { 'build.gradle', 'build.gradle.kts', 'pom.xml' },
        '.git',
    },
}
