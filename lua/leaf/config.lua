local M = {}

local defaults = {
	-- Rendering backend: "buffer" (scratch buffer, scrollable) | "terminal" (leaf's TUI)
	mode = "buffer",
	-- Path to the leaf executable
	cmd = "leaf",
	-- Extra arguments passed to leaf (the file path is appended last).
	-- In buffer mode, `--watch` / `-w` are stripped automatically since updates
	-- are driven by nvim's BufWritePost.
	args = { "--watch" },
	-- Preview window width: 0-1 = ratio of current columns, >=2 = columns
	width = 0.4,
	-- Move the cursor into the preview window when it opens
	focus = false,
}

local options = vim.deepcopy(defaults)

function M.setup(opts)
	options = vim.tbl_deep_extend("force", vim.deepcopy(defaults), opts or {})
	-- lists must be replaced wholesale, not merged index-by-index
	if opts and opts.args then
		options.args = vim.deepcopy(opts.args)
	end
end

function M.get()
	return options
end

function M.reset()
	options = vim.deepcopy(defaults)
end

return M
