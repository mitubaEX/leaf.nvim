local M = {}

function M.check()
	local health = vim.health
	health.start("leaf.nvim")

	local cmd = require("leaf.config").get().cmd
	if vim.fn.executable(cmd) == 1 then
		local version = vim.trim(vim.fn.system({ cmd, "--version" }))
		if vim.v.shell_error == 0 and version ~= "" then
			health.ok(("'%s' is executable (%s)"):format(cmd, version))
		else
			health.ok(("'%s' is executable"):format(cmd))
		end
	else
		health.error(
			("'%s' is not executable"):format(cmd),
			{
				"Install leaf: https://github.com/rivolink/leaf",
				"Or point `cmd` in require('leaf').setup() to the leaf binary",
			}
		)
	end
end

return M
