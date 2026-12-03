local ROOT_DIR = vim.fs.normalize('~/Dropbox/notes')
local DEF_SYNTAX = 'markdown'
local DEF_EXT = '.md'

local IGNORE = {
	['fh'] = true,
	['.obsidian'] = true
}

local function get_notes()
	local notes = {}
	for dir, type in vim.fs.dir(ROOT_DIR) do
		if type == 'directory' and not IGNORE[dir] then
			notes[#notes + 1] = {
				name = dir,
				path = vim.fs.joinpath(ROOT_DIR, dir),
				syntax = DEF_SYNTAX,
				ext = DEF_EXT,
			}
		end
	end

	return notes
end

return {
	'vimwiki/vimwiki',
	keys = {
		{ '<leader>ww', '<cmd>VimwikiIndex<cr>' },
		{ '<leader>wt', '<cmd>VimwikiTabIndex<cr>' },
		{ '<leader>ws', '<cmd>VimwikiUISelect<cr>' }
	},
	ft = 'markdown',
	init = function()
		vim.g.vimwiki_list = get_notes()
		vim.g.vimwiki_key_mappings = {
			headers = 0,
			lists = 0,
			table_mappings = 0,
			links = 0
		}
		vim.g.vimwiki_hl_cb_checked = 2
		vim.cmd [[
			function! VimwikiLinkHandler(link)
				if a:link =~# '^file:'
					let l:target = expand('%:p:h') . '/' . a:link[5:]
					execute 'edit ' . fnameescape(l:target)
					return 1
				endif
				return 0
			endfunction
		]]
	end
}
