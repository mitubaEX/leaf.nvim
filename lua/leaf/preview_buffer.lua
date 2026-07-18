local config = require("leaf.config")

local api = vim.api

local M = {}

local state = { win = nil, buf = nil, file = nil, source_buf = nil, group = nil }

local ANSI_PATTERN = "\27%[[%d;%?]*[%a]"

local function notify_error(msg)
	vim.notify("[leaf.nvim] " .. msg, vim.log.levels.ERROR)
end

local function resolve_width(width)
	if width < 2 then
		return math.floor(vim.o.columns * width)
	end
	return math.floor(width)
end

local function strip_ansi(line)
	return (line:gsub(ANSI_PATTERN, ""))
end

local function try_baleia()
	local ok, mod = pcall(require, "baleia")
	if not ok then
		return nil
	end
	local instance_ok, instance = pcall(mod.setup, {})
	if not instance_ok then
		return nil
	end
	return instance
end

local function build_cmd(file)
	local opts = config.get()
	local cmd = { opts.cmd }
	local has_inline = false
	for _, a in ipairs(opts.args) do
		-- --watch is redundant in buffer mode; nvim's BufWritePost drives updates
		if a ~= "--watch" and a ~= "-w" then
			table.insert(cmd, a)
		end
		if a == "--inline" or a:sub(1, 9) == "--inline=" then
			has_inline = true
		end
	end
	-- leaf needs --inline to render to stdout instead of the TUI
	if not has_inline then
		table.insert(cmd, "--inline")
	end
	table.insert(cmd, file)
	return cmd
end

local function render(buf, lines)
	if not buf or not api.nvim_buf_is_valid(buf) then
		return
	end
	vim.bo[buf].modifiable = true
	local baleia = try_baleia()
	if baleia and baleia.buf_set_lines then
		baleia.buf_set_lines(buf, 0, -1, false, lines)
	else
		local stripped = {}
		for i, l in ipairs(lines) do
			stripped[i] = strip_ansi(l)
		end
		api.nvim_buf_set_lines(buf, 0, -1, false, stripped)
	end
	vim.bo[buf].modifiable = false
end

local function run_leaf(file, buf)
	local cmd = build_cmd(file)
	-- leaf without --watch exits immediately, so a synchronous run is fine
	local output = vim.fn.systemlist(cmd)
	if vim.v.shell_error ~= 0 then
		render(buf, { ("leaf exited with code %d"):format(vim.v.shell_error) })
		return
	end
	render(buf, output)
end

local function setup_watcher(source_buf, buf, file)
	local group = api.nvim_create_augroup("leaf_preview_buffer_" .. buf, { clear = true })
	api.nvim_create_autocmd("BufWritePost", {
		group = group,
		buffer = source_buf,
		callback = function()
			if api.nvim_buf_is_valid(buf) then
				run_leaf(file, buf)
			end
		end,
	})
	return group
end

function M.is_open()
	return state.win ~= nil and api.nvim_win_is_valid(state.win)
end

function M.state()
	return {
		win = state.win,
		buf = state.buf,
		file = state.file,
		source_buf = state.source_buf,
	}
end

function M.close()
	local win, buf, group = state.win, state.buf, state.group
	state.win, state.buf, state.file, state.source_buf, state.group = nil, nil, nil, nil, nil
	if group then
		pcall(api.nvim_del_augroup_by_id, group)
	end
	if win and api.nvim_win_is_valid(win) then
		pcall(api.nvim_win_close, win, true)
	end
	if buf and api.nvim_buf_is_valid(buf) then
		pcall(api.nvim_buf_delete, buf, { force = true })
	end
end

local function switch(file, source_buf)
	if state.group then
		pcall(api.nvim_del_augroup_by_id, state.group)
		state.group = nil
	end
	state.file = file
	state.source_buf = source_buf
	state.group = setup_watcher(source_buf, state.buf, file)
	run_leaf(file, state.buf)
end

function M.open(file)
	local source_buf = api.nvim_get_current_buf()
	file = file or api.nvim_buf_get_name(0)
	if file == "" then
		notify_error("current buffer has no file to preview")
		return
	end

	local opts = config.get()
	if vim.fn.executable(opts.cmd) == 0 then
		notify_error(
			"'" .. opts.cmd .. "' is not executable. Is leaf installed? (:checkhealth leaf)"
		)
		return
	end

	local prev_win = api.nvim_get_current_win()
	vim.cmd("botright vsplit")
	local win = api.nvim_get_current_win()
	api.nvim_win_set_width(win, resolve_width(opts.width))

	local buf = api.nvim_create_buf(false, true)
	vim.bo[buf].buftype = "nofile"
	vim.bo[buf].bufhidden = "wipe"
	vim.bo[buf].swapfile = false
	vim.bo[buf].filetype = "leaf"
	vim.bo[buf].modifiable = false
	api.nvim_win_set_buf(win, buf)

	state.win, state.buf, state.file, state.source_buf = win, buf, file, source_buf
	state.group = setup_watcher(source_buf, buf, file)

	api.nvim_create_autocmd("WinClosed", {
		pattern = tostring(win),
		once = true,
		callback = function()
			if state.win == win then
				state.win = nil
				M.close()
			end
		end,
	})

	run_leaf(file, buf)

	if not opts.focus then
		if api.nvim_win_is_valid(prev_win) then
			api.nvim_set_current_win(prev_win)
		end
	end
end

function M.toggle()
	if M.is_open() then
		local source_buf = api.nvim_get_current_buf()
		local file = api.nvim_buf_get_name(0)
		if file ~= "" and file ~= state.file then
			switch(file, source_buf)
		else
			M.close()
		end
		return
	end
	M.close()
	M.open()
end

return M
