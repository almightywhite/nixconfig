-- Opinionated defaults™

local function apply()
    local o = vim.opt
    o.clipboard = "unnamedplus"
    o.termguicolors = false
    vim.cmd("colorscheme default")
    vim.cmd("highlight clear")
    if vim.fn.exists("syntax_on") == 1 then
        vim.cmd("syntax reset")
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
