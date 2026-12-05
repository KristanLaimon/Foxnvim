local M = { active = false }
local saved_maps, rendered_buffers = {}, {}
local keys = { "\\c", "\\q", "\\m", "\\d", "\\e", "\\s", "\\[", "\\]" }

local function context()
	local root = require("fox.core.project").root() or vim.fn.getcwd()
	local name = vim.api.nvim_buf_get_name(0)
	local file = vim.b.fox_review_file or vim.fs.relpath(root, name)
	return root, file
end

function M.current()
	if M.active then
		return "review"
	end
	local query = package.loaded["fox.query"]
	if query then
		for _, state in pairs(query.states) do
			if state.mode == "query" and state.tab and vim.api.nvim_tabpage_is_valid(state.tab) then
				return "query"
			end
		end
	end
	return "editor"
end

function M.disable()
	if not M.active then
		return
	end
	M.active = false
	for _, key in ipairs(keys) do
		pcall(vim.keymap.del, "n", key)
		if saved_maps[key] and not vim.tbl_isempty(saved_maps[key]) then
			vim.fn.mapset("n", false, saved_maps[key])
		end
	end
	for buf in pairs(rendered_buffers) do
		if vim.api.nvim_buf_is_valid(buf) and vim.b[buf].fox_review_file then
			require("plugins.fox.git.review").clear_buffer(buf)
		end
	end
	rendered_buffers = {}
	vim.cmd("redrawstatus")
end

function M.render()
	if not M.active or vim.bo.buftype ~= "" then
		return
	end
	local root, file = context()
	if file and file ~= "" then
		local review = require("plugins.fox.git.review")
		review.ensure_session(root)
		local buf = vim.api.nvim_get_current_buf()
		review.render_annotations(buf, file)
		rendered_buffers[buf] = true
	end
end

function M.edit_nearest()
	if not M.active then
		vim.notify("Enable Review Mode first", vim.log.levels.WARN, { title = "Review Mode" })
		return
	end
	local root, file = context()
	if file then
		require("plugins.fox.git.review").edit_nearest_annotation(file, vim.api.nvim_win_get_cursor(0)[1], root)
	end
end

function M.toggle()
	if M.active then
		M.disable()
		return
	end
	local query = package.loaded["fox.query"]
	if query then
		for _, state in pairs(query.states) do
			if state.mode == "query" then
				query.hide(state)
			end
		end
	end
	M.active = true
	local actions = {
		function(r, root, file)
			if file then
				r.add_annotation(file, vim.api.nvim_win_get_cursor(0)[1], root)
			end
		end,
		function(r, root, file)
			if file then
				r.quick_suggestion(file, vim.api.nvim_win_get_cursor(0)[1], root)
			end
		end,
		function(r, root, file)
			if file then
				r.edit_nearest_annotation(file, vim.api.nvim_win_get_cursor(0)[1], root)
			end
		end,
		function(r, root, file)
			if file then
				r.delete_annotation(file, vim.api.nvim_win_get_cursor(0)[1], root)
			end
		end,
		function(r, root)
			r.export_to_clipboard(root)
		end,
		function(r, root)
			r.session_menu(root)
		end,
		function(r, root, file)
			r.jump_session_annotation(file, root, -1)
		end,
		function(r, root, file)
			r.jump_session_annotation(file, root, 1)
		end,
	}
	for i, key in ipairs(keys) do
		saved_maps[key] = vim.fn.maparg(key, "n", false, true)
		vim.keymap.set("n", key, function()
			local root, file = context()
			actions[i](require("plugins.fox.git.review"), root, file)
		end, { silent = true, desc = "Review annotations" })
	end
	M.render()
	vim.cmd("redrawstatus")
	vim.notify("Review mode enabled. Press F1 for shortcuts.", vim.log.levels.INFO, { title = "Review Mode" })
end

vim.api.nvim_create_autocmd({ "BufEnter", "BufFilePost" }, {
	group = vim.api.nvim_create_augroup("FoxReviewMode", { clear = true }),
	callback = M.render,
})

return M
