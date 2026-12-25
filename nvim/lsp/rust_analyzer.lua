return {
    cmd = { 'rust-analyzer' },
    filetypes = { 'rust' },
    -- In order: Cargo.lock is at the top of a workspace, Cargo.toml in each crate.
    root_markers = { 'Cargo.lock', 'rust-project.json', 'Cargo.toml', '.git' },
}
