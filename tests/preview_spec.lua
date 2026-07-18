local config = require("leaf.config")
local preview = require("leaf.preview")

local api = vim.api

local function make_file(suffix)
	local path = vim.fn.tempname() .. (suffix or ".md")
	vim.fn.writefile({ "# test" }, path)
	-- resolve symlinks (/var -> /private/var on macOS) to match buffer names
	return vim.fn.resolve(path)
end

local function win_count()
	return #api.nvim_tabpage_list_wins(0)
end

local function preview_win()
	for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
		local buf = api.nvim_win_get_buf(win)
		if vim.bo[buf].buftype == "terminal" then
			return win
		end
	end
	return nil
end

describe("leaf.preview", function()
	local notifications

	before_each(function()
		preview.close()
		vim.cmd("silent! only")
		vim.cmd("enew")
		config.reset()
		-- long-running stand-in for leaf: `tail -f <file>` never exits on its own
		config.setup({ mode = "terminal", cmd = "tail", args = { "-f" } })
		notifications = {}
		---@diagnostic disable-next-line: duplicate-set-field
		vim.notify = function(msg, level)
			table.insert(notifications, { msg = msg, level = level })
		end
	end)

	after_each(function()
		preview.close()
	end)

	it("opens a terminal preview in a vsplit and keeps focus", function()
		vim.cmd("edit " .. make_file())
		local start_win = api.nvim_get_current_win()

		preview.toggle()

		assert.is_true(preview.is_open())
		assert.are.same(2, win_count())
		assert.is_not_nil(preview_win())
		-- focus = false: cursor stays in the editing window
		assert.are.same(start_win, api.nvim_get_current_win())
	end)

	it("moves focus into the preview when focus = true", function()
		config.setup({ mode = "terminal", cmd = "tail", args = { "-f" }, focus = true })
		vim.cmd("edit " .. make_file())
		local start_win = api.nvim_get_current_win()

		preview.toggle()

		assert.are_not.same(start_win, api.nvim_get_current_win())
		assert.are.same(preview_win(), api.nvim_get_current_win())
	end)

	it("closes preview and process on second toggle for the same file", function()
		vim.cmd("edit " .. make_file())
		preview.toggle()
		local job = preview.state().job

		preview.toggle()

		assert.is_false(preview.is_open())
		assert.are.same(1, win_count())
		-- jobwait with 0 timeout: -1 means still running, anything else means dead
		vim.wait(1000, function()
			return vim.fn.jobwait({ job }, 0)[1] ~= -1
		end)
		assert.are_not.same(-1, vim.fn.jobwait({ job }, 0)[1])
	end)

	it("switches to the new file when toggled from a different buffer", function()
		local file_a = make_file("_a.md")
		local file_b = make_file("_b.md")
		vim.cmd("edit " .. file_a)
		preview.toggle()
		local first_job = preview.state().job

		vim.cmd("edit " .. file_b)
		preview.toggle()

		assert.is_true(preview.is_open())
		assert.are.same(2, win_count())
		assert.are.same(file_b, preview.state().file)
		assert.are_not.same(first_job, preview.state().job)
	end)

	it("notifies an error on unnamed buffers and opens nothing", function()
		vim.cmd("enew")

		preview.toggle()

		assert.is_false(preview.is_open())
		assert.are.same(1, win_count())
		assert.are.same(1, #notifications)
		assert.are.same(vim.log.levels.ERROR, notifications[1].level)
	end)

	it("recovers when the preview window is closed externally", function()
		vim.cmd("edit " .. make_file())
		preview.toggle()
		local win = preview_win()

		api.nvim_win_close(win, true)
		vim.wait(1000, function()
			return not preview.is_open()
		end)

		assert.is_false(preview.is_open())

		preview.toggle()
		assert.is_true(preview.is_open())
		assert.are.same(2, win_count())
	end)

	it("closes the window when the process exits on its own", function()
		-- stand-in that exits immediately, like pressing q inside leaf
		config.setup({ mode = "terminal", cmd = "sh", args = { "-c", "exit 0", "leaf-mock" } })
		vim.cmd("edit " .. make_file())

		preview.toggle()
		vim.wait(2000, function()
			return not preview.is_open()
		end)

		assert.is_false(preview.is_open())
		assert.are.same(1, win_count())
	end)

	it("applies ratio width", function()
		config.setup({ mode = "terminal", cmd = "tail", args = { "-f" }, width = 0.5 })
		vim.cmd("edit " .. make_file())

		preview.toggle()

		local expected = math.floor(vim.o.columns * 0.5)
		assert.are.same(expected, api.nvim_win_get_width(preview_win()))
	end)

	it("applies absolute column width", function()
		config.setup({ mode = "terminal", cmd = "tail", args = { "-f" }, width = 30 })
		vim.cmd("edit " .. make_file())

		preview.toggle()

		assert.are.same(30, api.nvim_win_get_width(preview_win()))
	end)

	it("notifies an error when the executable is missing", function()
		config.setup({ mode = "terminal", cmd = "definitely-not-a-real-binary-xyz" })
		vim.cmd("edit " .. make_file())

		preview.toggle()

		assert.is_false(preview.is_open())
		assert.are.same(1, win_count())
		assert.are.same(1, #notifications)
		assert.are.same(vim.log.levels.ERROR, notifications[1].level)
	end)
end)
