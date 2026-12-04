--- @sync entry
return {
	entry = function()
		local bin = rt.path.config_dir:join("plugins/twofaces.yazi/bin/twofaces")
		local files = {}
		for _, file in pairs(cx.active.selected) do
			files[#files + 1] = ya.quote(tostring(file.url))
		end
		if #files == 0 then
			local hovered = cx.active.current.hovered
			if not hovered then
				return
			end
			files[1] = ya.quote(tostring(hovered.url))
		end
		ya.emit("shell", {
			string.format('pkill -x twofaces || %s --follow "$YAZI_ID" %s', ya.quote(tostring(bin)), table.concat(files, " ")),
			orphan = true,
		})
	end,
}
