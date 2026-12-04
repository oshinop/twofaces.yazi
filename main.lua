--- @since 26.8.15

local keys = "abcdefghijklmnopqrstuvwxyz0123456789"

local hovered = ya.sync(function()
	local h = cx.active.current.hovered
	return h and { tostring(h.path) } or {}
end)

local selected_or_hovered = ya.sync(function()
	local files = {}
	for _, file in pairs(cx.active.selected) do
		files[#files + 1] = tostring(file.path)
	end
	local h = cx.active.current.hovered
	if #files == 0 and h then
		files[1] = tostring(h.path)
	end
	return files
end)

local function bin()
	return tostring(rt.path.config_dir:join("plugins/twofaces.yazi/bin/twofaces"))
end

local function quoted(files)
	local out = {}
	for i, f in ipairs(files) do
		out[i] = ya.quote(f)
	end
	return table.concat(out, " ")
end

local function notify(content, level)
	ya.notify { title = "twofaces", content = content, timeout = 5, level = level or "error" }
end

local function run(args)
	local output, err = Command(bin()):arg(args):stdout(Command.PIPED):stderr(Command.PIPED):output()
	if not output then
		notify("Cannot run the helper: " .. tostring(err))
	elseif not output.status.success then
		notify(output.stderr)
	else
		return output.stdout
	end
end

local function services(files)
	local list = run { "services", table.unpack(files) }
	if not list then
		return
	end
	local titles, cands = {}, {}
	for title in list:gmatch("[^\n]+") do
		if #titles == #keys then
			break
		end
		titles[#titles + 1] = title
		cands[#cands + 1] = { on = keys:sub(#titles, #titles), desc = title }
	end
	if #titles == 0 then
		return notify("No services for this selection", "info")
	end
	local choice = ya.which { cands = cands }
	if choice then
		run { "perform", titles[choice], table.unpack(files) }
	end
end

return {
	entry = function(_, job)
		local action = job.args[1]
		if action ~= "look" then
			ya.emit("escape", { visual = true })
		end
		local files = action == "look" and hovered() or selected_or_hovered()
		if #files == 0 then
			return notify("No file selected", "warn")
		end
		if action == "look" then
			ya.emit("shell", {
				string.format('pkill -x twofaces || %s look --follow "$YAZI_ID" %s', ya.quote(bin()), quoted(files)),
				orphan = true,
			})
		elseif action == "drag" or action == "reveal" then
			ya.emit("shell", { string.format("%s %s %s", ya.quote(bin()), action, quoted(files)), orphan = true })
		elseif action == "services" then
			services(files)
		else
			notify("Unknown action: " .. tostring(action) .. " (look, drag, reveal, services)")
		end
	end,
}
