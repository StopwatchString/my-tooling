-- Plugin revisions are pinned in nvim/nvim-pack-lock.json, which setup.sh links
-- into ~/.config/nvim. `:lua vim.pack.update()` moves them; commit the result.

-- fff.nvim needs its binary fetched after an install or update. Must be set up
-- before the first vim.pack call.
vim.api.nvim_create_autocmd('PackChanged', {
    group = vim.api.nvim_create_augroup('base.plugins', {}),
    callback = function(ev)
        if ev.data.spec.name == 'fff.nvim' and (ev.data.kind == 'install' or ev.data.kind == 'update') then
            -- On install the plugin isn't on the runtimepath yet
            if not ev.data.active then
                vim.cmd.packadd('fff.nvim')
            end
            require('fff.download').download_or_build_binary()
        end
    end,
})

-- A failed install (no network) mustn't stop the plugins that are there
local added, add_err = pcall(vim.pack.add, {
    'https://github.com/dmtrKovalenko/fff.nvim',
    'https://github.com/folke/lazydev.nvim',
    'https://github.com/folke/which-key.nvim',
})
if not added then
    vim.notify('Plugins: ' .. add_err, vim.log.levels.ERROR)
end

-- Neovim's API and types for the Lua language server
local has_lazydev, lazydev = pcall(require, 'lazydev')
if has_lazydev then
    lazydev.setup()
end

-- Popup of the keys that can follow: pause after Space, g, z, [, ], Ctrl-W, ...
local has_which_key, which_key = pcall(require, 'which-key')
if has_which_key then
    which_key.setup()
    which_key.add({
        { '<leader>f', group = 'find / format' },
        { 'gr', group = 'LSP' },
    })
    vim.keymap.set('n', '<leader>?', function() which_key.show() end, { desc = 'All keys' })
end

-- File search
local has_fff, fff = pcall(require, 'fff')
if has_fff then
    -- In case the install hook above failed: fetch the binary if it's missing
    local download = require('fff.download')
    if not vim.uv.fs_stat(download.get_binary_path()) then
        download.ensure_downloaded({}, function(ok, err)
            if not ok then
                vim.schedule(function()
                    vim.notify('fff.nvim binary download failed: ' .. (err or 'unknown error'), vim.log.levels.ERROR)
                end)
            end
        end)
    end

    local function project_root()
        return vim.fs.root(0, '.git') or vim.fn.getcwd()
    end
    vim.keymap.set('n', '<leader>ff', function() fff.find_files_in_dir(project_root()) end, { desc = 'Files in project' })
    vim.keymap.set('n', '<leader>fd', function() fff.find_files_in_dir(vim.fs.normalize('~/dev')) end, { desc = 'Files in ~/dev' })
    vim.keymap.set('n', '<leader>fg', function() fff.live_grep({ cwd = project_root() }) end, { desc = 'Grep project' })
end
