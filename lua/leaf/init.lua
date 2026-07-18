local M = {}

function M.setup(opts)
	require("leaf.config").setup(opts)
end

function M.toggle()
	require("leaf.preview").toggle()
end

function M.open(file)
	require("leaf.preview").open(file)
end

function M.close()
	require("leaf.preview").close()
end

return M
