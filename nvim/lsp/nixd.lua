local nixd = {
  nixpkgs = {
    expr = 'import <nixpkgs> { }',
  },
  formatting = {
    command = { 'nixfmt' },
  },
}

-- NixOS option completion, on a machine whose configuration is a flake in
-- ~/dev/nixos-config/hosts/<hostname>. Elsewhere only packages complete.
local host = vim.uv.os_gethostname():match('^[^.]+')
local repo = vim.fs.normalize('~/dev/nixos-config')
if host and vim.uv.fs_stat(repo .. '/hosts/' .. host .. '/flake.nix') then
  nixd.options = {
    nixos = {
      expr = ('(builtins.getFlake "git+file://%s?dir=hosts/%s").nixosConfigurations.%s.options')
        :format(repo, host, host),
    },
  }
end

return {
  cmd = { 'nixd' },
  filetypes = { 'nix' },
  root_markers = { 'flake.nix', '.git' },
  settings = { nixd = nixd },
}
