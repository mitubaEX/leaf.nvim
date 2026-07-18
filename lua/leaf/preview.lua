local config = require("leaf.config")

local api = vim.api

local M = {}

local state = { win = nil, buf = nil, job = nil, file = nil }

local function notify_error(msg)
	vim.notify("[leaf.nvim] " .. msg, vim.log.levels.ERROR)
end

local function resolve_width(width)
	if width < 2 then
		return math.floor(vim.o.columns * width)
	end
	return math.floor(width)
end

function M.is_open()
	return state.win ~= nil and api.nvim_win_is_valid(state.win) and state.job ~= nil
end

function M.state()
	return { win = state.win, buf = state.buf, job = state.job, file = state.file }
end

function M.close()
	local job, win, buf = state.job, state.win, state.buf
	-- clear state first so WinClosed / on_exit re-entrancy becomes a no-op
	state.job, state.win, state.buf, state.file = nil, nil, nil, nil
	if job then
		pcall(vim.fn.jobstop, job)
	end
	if win and api.nvim_win_is_valid(win) then
		pcall(api.nvim_win_close, win, true)
	end
	if buf and api.nvim_buf_is_valid(buf) then
		pcall(api.nvim_buf_delete, buf, { force = true })
	end
end

-- Start `cmd .. args .. file` as a terminal job inside `win`.
local function start_in_window(win, file)
	local opts = config.get()
	local buf = api.nvim_create_buf(false, false)
	api.nvim_win_set_buf(win, buf)

	local cmd = { opts.cmd }
	vim.list_extend(cmd, opts.args)
	table.insert(cmd, file)

	local job
	api.nvim_win_call(win, function()
		job = vim.fn.jobstart(cmd, {
			term = true,
			on_exit = function(job_id)
				vim.schedule(function()
					-- only react if this job is still the active preview
					if state.job == job_id then
						M.close()
					end
				end)
			end,
		})
	end)

	if not job or job <= 0 then
		pcall(api.nvim_buf_delete, buf, { force = true })
		notify_error("failed to start '" .. opts.cmd .. "'")
		return false
	end

	state.win, state.buf, state.job, state.file = win, buf, job, file
	return true
end

local function switch(file)
	local old_job, old_buf = state.job, state.buf
	state.job = nil
	if old_job then
		pcall(vim.fn.jobstop, old_job)
	end
	if not start_in_window(state.win, file) then
		M.close()
		return
	end
	if old_buf and api.nvim_buf_is_valid(old_buf) then
		pcall(api.nvim_buf_delete, old_buf, { force = true })
	end
end

function M.open(file)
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

	if not start_in_window(win, file) then
		pcall(api.nvim_win_close, win, true)
		api.nvim_set_current_win(prev_win)
		return
	end

	if not opts.focus then
		api.nvim_set_current_win(prev_win)
	end
end

function M.toggle()
	if M.is_open() then
		local file = api.nvim_buf_get_name(0)
		if file ~= "" and file ~= state.file then
			switch(file)
		else
			M.close()
		end
		return
	end
	M.close() -- drop any stale half-open state before reopening
	M.open()
end

return M
