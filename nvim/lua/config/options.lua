-- Loaded by LazyVim after its own lazyvim/config/options.lua, which sets
-- vim.g.snacks_animate = true. That variable is the master switch every snacks
-- animation falls back to (snacks/animate/init.lua: Snacks.animate.enabled),
-- so per-module opts in lua/plugins/snacks.lua cannot reach it -- it is read
-- from vim.g, not from the merged plugin opts.
vim.g.snacks_animate = false

-- Over ssh, yank via OSC 52 to the local terminal's clipboard. ghostty asks
-- before answering OSC 52 reads, so paste returns nvim's own unnamed register.
-- Locally nvim autodetects wl-clipboard, which reads and writes.
if vim.env.SSH_CONNECTION then
  local osc52 = require("vim.ui.clipboard.osc52")
  local function paste()
    return { vim.split(vim.fn.getreg(""), "\n"), vim.fn.getregtype("") }
  end
  vim.g.clipboard = {
    name = "OSC 52",
    copy = { ["+"] = osc52.copy("+"), ["*"] = osc52.copy("*") },
    paste = { ["+"] = paste, ["*"] = paste },
  }
end
vim.opt.clipboard = "unnamedplus"
