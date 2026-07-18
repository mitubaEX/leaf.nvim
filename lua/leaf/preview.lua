local config = require("leaf.config")

local M = {}

local function backend()
	local mode = config.get().mode or "buffer"
	return require("leaf.preview_" .. mode)
end

function M.is_open()
	return backend().is_open()
end

function M.state()
	return backend().state()
end

function M.close()
	backend().close()
end

function M.open(file)
	backend().open(file)
end

function M.toggle()
	backend().toggle()
end

return M
