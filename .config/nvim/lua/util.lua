local ARGS = {
	"rg",
	"--smart-case",
	"--hidden",
	"--no-ignore-vcs",
	"--ignore-file=" .. vim.env.HOME .. "/.config/fd/ignore",
	"--no-messages" -- for :grep
	-- "--sort=path"
}
local SEARCH_CMD = table.concat(ARGS, " ")

local unpack_what = function(what)
	return unpack(what and { what } or {})
end

local M = {}

M.is_loc = function(winid)
	return vim.fn.getwininfo(winid or vim.fn.win_getid())[1].loclist == 1
end

M.get_list = function(opts)
	opts = opts or {}
	if opts.is_loc then return vim.fn.getloclist(0, unpack_what(opts.what)) end
	return vim.fn.getqflist(unpack_what(opts.what))
end

M.set_list = function(opts)
	opts = opts or {}
	local action = opts.action or ' '
	if opts.is_loc then
		vim.fn.setloclist(0, {}, action, unpack_what(opts.what))
	else
		vim.fn.setqflist({}, action, unpack_what(opts.what))
	end
end

M.search = {
	constants = {
		FIND_CMD = SEARCH_CMD,
		FIND_EFM = "%f",
		GREP_CMD = SEARCH_CMD .. ' --vimgrep',
		GREP_FIXED_STRING_FLAGS = {
			'-F',
			'--multiline',
			'--'
		},
		GREP_EFM = "%f:%l:%c:%m,%f:%l:%c:", -- fallback to guard against %m being empty
	},
	arg_to_list = function(args)
		local list = type(args) == "string" and vim.split(args, "%s+", { trimempty = true }) or args
		return list
	end,
	args_shellescape = function(args)
		for i, arg in ipairs(args) do args[i] = vim.fn.shellescape(arg) end
	end,
	args_enable_fuzzy = function(args)
		for i, arg in ipairs(args) do
			if #args == 1 or not vim.startswith(arg, "-") then
				if vim.startswith(arg, "*") then args[i] = arg:gsub("^%*", ""):gsub(".", ".*%0") .. ".*" end
				break
			end
		end
	end,
	get_result = function(cmd, stdin)
		local out = vim.system(cmd, { text = true, stdin = stdin }):wait().stdout
		return out and vim.split(out, "\n", { trimempty = true }) or {}
	end
}

M.search.find_or_filter = function(s, _, from_list)
	local args = M.search.arg_to_list(s)

	local idx, dir = vim.iter(args)
			:enumerate()
			:filter(function(_, arg) return not vim.startswith(arg, "-") end)
			:nth(2)
	if idx then table.remove(args, idx) end
	from_list = from_list or
			M.search.get_result(vim.list_extend(vim.deepcopy(ARGS), { "--files", (dir and dir ~= "") and dir or nil }))

	M.search.args_enable_fuzzy(args)
	local cmd = vim.list_extend(vim.deepcopy(ARGS), args)

	return M.search.get_result(cmd, from_list)
end

M.shorten_path = function(path)
	if path ~= "" then
		path = vim.fn.fnamemodify(path, ":~:.")
	end
	return path
end

M.open_or_focus_qf = function(opts)
	opts = opts or {}
	local open = opts.is_loc and vim.cmd.lopen or vim.cmd.copen
	local size = M.get_list({ is_loc = opts.is_loc, what = { size = 1 } }).size
	if size > 0 then open() end
end

M.files_to_loclist = function(files, opts)
	opts = opts or {}
	local winid = opts.winid or 0
	local action = opts.action or ' '
	local title = opts.title or 'Results'

	vim.fn.setloclist(winid, {}, action, {
		lines = files,
		efm = M.search.constants.FIND_EFM,
		title = title,
		quickfixtextfunc = function(info)
			local lines = {}
			local items = vim.fn.getloclist(info.winid, { id = info.id, items = 1 }).items
			if not items then return end
			for i = info.start_idx, info.end_idx do
				local item = items[i]
				local f = item and item.bufnr > 0 and M.shorten_path(vim.fn.bufname(item.bufnr)) or ''
				if opts.show_modified and vim.fn.getbufvar(f, '&mod') == 1 then
					f = f .. ' [+]'
				end
				if opts.show_lastused and f ~= '' then
					local bufinfo = vim.fn.getbufinfo(f)[1]
					if bufinfo then
						f = f .. ' | ' .. os.date("%Mm %Ss", vim.uv.gettimeofday() - bufinfo.lastused) .. ' ago'
					end
				end
				table.insert(lines, f)
			end
			return lines
		end
	})
end

M.run_shell_cmd = function(cmd)
	if not cmd or cmd == "" then return end

	-- local w = vim.api.nvim_get_current_win()
	local scratch_buf = vim.api.nvim_create_buf(false, true)
	vim.fn.jobstart({ vim.o.sh, "-c", cmd }, {
		on_stdout = function(_, data, _)
			vim.api.nvim_buf_set_lines(scratch_buf, -2, -1, false, data)
		end,
		on_stderr = function(_, data, _)
			vim.api.nvim_buf_set_lines(scratch_buf, -2, -1, false, data)
		end,
	})
	vim.cmd.sb(scratch_buf)
	-- vim.api.nvim_set_current_win(w)
end

return M
