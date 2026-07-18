local config = require("leaf.config")
local preview = require("leaf.preview")

local api = vim.api

local function make_file(suffix)
	local path = vim.fn.tempname() .. (suffix or ".md")
	vim.fn.writefile({ "# test" }, path)
	return vim.fn.resolve(path)
end

local function win_count()
	return #api.nvim_tabpage_list_wins(0)
end

local function preview_win_and_buf()
	for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
		local buf = api.nvim_win_get_buf(win)
		if vim.bo[buf].filetype == "leaf" then
			return win, buf
		end
	end
	return nil, nil
end

local function wait_for_content(buf, needle, timeout)
	vim.wait(timeout or 2000, function()
		if not api.nvim_buf_is_valid(buf) then
			return false
		end
		local joined = table.concat(api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
		return joined:find(needle, 1, true) ~= nil
	end, 20)
	return table.concat(api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
end

describe("leaf.preview (buffer mode)", function()
	local notifications

	before_each(function()
		preview.close()
		vim.cmd("silent! only")
		vim.cmd("enew")
		config.reset()
		-- mock leaf: echo appends its args, giving deterministic stdout
		config.setup({ mode = "buffer", cmd = "echo", args = { "hello-leaf" } })
		notifications = {}
		---@diagnostic disable-next-line: duplicate-set-field
		vim.notify = function(msg, level)
			table.insert(notifications, { msg = msg, level = level })
		end
	end)

	after_each(function()
		preview.close()
	end)

	it("opens a scratch buffer preview in a vsplit", function()
		vim.cmd("edit " .. make_file())
		local start_win = api.nvim_get_current_win()

		preview.toggle()

		assert.is_true(preview.is_open())
		assert.are.same(2, win_count())
		local win, buf = preview_win_and_buf()
		assert.is_not_nil(win)
		assert.are.same("nofile", vim.bo[buf].buftype)
		assert.are.same(false, vim.bo[buf].modifiable)
		-- focus = false keeps cursor in editing window
		assert.are.same(start_win, api.nvim_get_current_win())
	end)

	it("renders leaf stdout into the buffer", function()
		vim.cmd("edit " .. make_file())
		preview.toggle()
		local _, buf = preview_win_and_buf()

		local joined = wait_for_content(buf, "hello-leaf")
		assert.is_truthy(joined:find("hello-leaf", 1, true))
	end)

	it("strips ANSI escapes when baleia is unavailable", function()
		package.loaded["baleia"] = nil
		package.preload["baleia"] = function()
			error("baleia not installed")
		end
		config.setup({
			mode = "buffer",
			cmd = "sh",
			args = { "-c", "printf '\\033[31mRED\\033[0m\\n'" },
		})
		vim.cmd("edit " .. make_file())
		preview.toggle()
		local _, buf = preview_win_and_buf()

		local joined = wait_for_content(buf, "RED")
		assert.is_truthy(joined:find("RED"))
		-- raw ESC (\27) must not remain
		assert.is_nil(joined:find("\27", 1, true))
		package.preload["baleia"] = nil
	end)

	it("re-runs leaf on BufWritePost of the source file", function()
		local file = make_file()
		vim.cmd("edit " .. file)
		local source_buf = api.nvim_get_current_buf()
		preview.toggle()
		local _, buf = preview_win_and_buf()
		wait_for_content(buf, "hello-leaf")

		-- swap the mock so a fresh run yields different output
		config.setup({ mode = "buffer", cmd = "echo", args = { "changed-output" } })
		-- fire the autocmd directly to avoid depending on the user's :write autocmds
		api.nvim_exec_autocmds("BufWritePost", { buffer = source_buf })

		local joined = wait_for_content(buf, "changed-output")
		assert.is_truthy(joined:find("changed-output", 1, true))
	end)

	it("switches to the new file when toggled from a different buffer", function()
		local file_a = make_file("_a.md")
		local file_b = make_file("_b.md")
		vim.cmd("edit " .. file_a)
		preview.toggle()
		wait_for_content(select(2, preview_win_and_buf()), "hello-leaf")

		vim.cmd("edit " .. file_b)
		preview.toggle()

		assert.is_true(preview.is_open())
		assert.are.same(2, win_count())
		assert.are.same(file_b, preview.state().file)
	end)

	it("closes preview and window on toggle of the same file", function()
		vim.cmd("edit " .. make_file())
		preview.toggle()
		preview.toggle()
		assert.is_false(preview.is_open())
		assert.are.same(1, win_count())
	end)

	it("notifies an error on unnamed buffers and opens nothing", function()
		vim.cmd("enew")
		preview.toggle()
		assert.is_false(preview.is_open())
		assert.are.same(1, win_count())
		assert.are.same(1, #notifications)
		assert.are.same(vim.log.levels.ERROR, notifications[1].level)
	end)

	it("notifies an error when the executable is missing", function()
		config.setup({ mode = "buffer", cmd = "definitely-not-a-real-binary-xyz" })
		vim.cmd("edit " .. make_file())
		preview.toggle()
		assert.is_false(preview.is_open())
		assert.are.same(1, win_count())
		assert.are.same(1, #notifications)
		assert.are.same(vim.log.levels.ERROR, notifications[1].level)
	end)
end)
