-- Finds schemas for well-known files (compose, GitHub workflows, ...) by name.
-- Kubernetes manifests have no fixed name, so these paths count as such.
return {
    cmd = { 'yaml-language-server', '--stdio' },
    filetypes = { 'yaml' },
    root_markers = { '.git' },
    settings = {
        redhat = { telemetry = { enabled = false } },
        yaml = {
            format = { enable = true },
            schemas = {
                kubernetes = { '**/k8s/**/*.y*ml', '**/kubernetes/**/*.y*ml', '**/manifests/**/*.y*ml', '*.k8s.y*ml' },
            },
        },
    },
}
