-- Finds compile_commands.json in the project root (or a direct subdirectory).
return {
    cmd = { 'clice', 'serve' },
    filetypes = { 'c', 'cpp', 'objc', 'objcpp', 'cuda' },
    root_markers = { 'clice.toml', 'compile_commands.json', '.git' },
}
