-- Minimal init file for running tests with plenary.busted

local plenary_candidates = {
	os.getenv("PLENARY_DIR"),
	vim.fn.expand("~/.local/share/nvim/lazy/plenary.nvim"),
	"/tmp/plenary.nvim",
}

local plenary_dir
for _, dir in ipairs(plenary_candidates) do
	if dir and vim.fn.isdirectory(dir) == 1 then
		plenary_dir = dir
		break
	end
end

if not plenary_dir then
	plenary_dir = "/tmp/plenary.nvim"
	vim.fn.system({
		"git",
		"clone",
		"--depth=1",
		"https://github.com/nvim-lua/plenary.nvim",
		plenary_dir,
	})
end

vim.opt.rtp:append(".")
vim.opt.rtp:append(plenary_dir)

vim.cmd("runtime! plugin/plenary.vim")
