-- Opinionated defaults™

local function apply()
    local o = vim.opt
    o.clipboard = "unnamedplus"
    o.termguicolors = true
    vim.cmd("colorscheme default")
    vim.cmd("highlight clear")
    if vim.fn.exists("syntax_on") == 1 then
        vim.cmd("syntax reset")
    end

    local theme_ok, theme = pcall(require, "svim.theme")
    if theme_ok then
        vim.api.nvim_set_hl(0, "Normal", { fg = theme.foreground, bg = theme.background })
        vim.api.nvim_set_hl(0, "NormalFloat", { fg = theme.foreground, bg = theme.surface })
        vim.api.nvim_set_hl(0, "CursorLine", { bg = theme.surface })
        vim.api.nvim_set_hl(0, "LineNr", { fg = theme.muted })
        vim.api.nvim_set_hl(0, "CursorLineNr", { fg = theme.accent, bold = true })
        vim.api.nvim_set_hl(0, "Directory", { fg = theme.accent })
        vim.api.nvim_set_hl(0, "ErrorMsg", { fg = theme.urgent })
        vim.api.nvim_set_hl(0, "WarningMsg", { fg = theme.warning })
    end

    o.fillchars = { eob = " " }
    o.number = true
    o.relativenumber = true
    o.shiftwidth = 4

    if vim.fn.argc() == 0 then
        vim.api.nvim_create_autocmd("VimEnter", {
            callback = function()
                local dash = require("svim.dashboard")
                local buf = vim.api.nvim_create_buf(false, true)
                vim.api.nvim_set_current_buf(buf)
                dash.render(buf)
                dash.keymaps(buf)

                vim.api.nvim_create_autocmd("VimResized", {
                    buffer = buf,
                    callback = function() dash.render(buf) end
                })
            end
        })
    end
end

apply()
