--- @since 26.8.15

local menu_keys = {
	{ on = "<Esc>", run = "quit" },
	{ on = "<C-[>", run = "quit" },
	{ on = "<C-c>", run = "quit" },
	{ on = "q", run = "quit" },
	{ on = "<Enter>", run = "submit" },
	{ on = "l", run = "submit" },
	{ on = "<Right>", run = "submit" },
	{ on = "k", run = -1 },
	{ on = "j", run = 1 },
	{ on = "<Up>", run = -1 },
	{ on = "<Down>", run = 1 },
	{ on = { "g", "g" }, run = "top" },
	{ on = "G", run = "bottom" },
}

local open_menu = ya.sync(function(self, titles)
	self.titles, self.cursor, self.offset = titles, 0, 0
	self.children = Modal:children_add(self, 10)
	ui.render()
end)

local close_menu = ya.sync(function(self)
	Modal:children_remove(self.children)
	self.children = nil
	ui.render()
end)

local move = ya.sync(function(self, step)
	local last = #self.titles - 1
	if step == "top" then
		self.cursor = 0
	elseif step == "bottom" then
		self.cursor = last
	else
		self.cursor = ya.clamp(0, self.cursor + step, last)
	end
	ui.render()
end)

local chosen = ya.sync(function(self) return self.titles[self.cursor + 1] end)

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

local navigation = { arrow = true, leave = true, enter = true, back = true, forward = true }

local function key_name(key)
	local mods = (key.super and "D-" or "") .. (key.ctrl and "C-" or "") .. (key.alt and "A-" or "")
	if key.type ~= "Char" then
		return "<" .. mods .. (key.shift and "S-" or "") .. key.type .. ">"
	elseif key.value == " " then
		return "<" .. mods .. "Space>"
	end
	return mods == "" and key.value or "<" .. mods .. key.value .. ">"
end

local function words(cmd)
	local out, args = { cmd.name }, cmd.args
	for _, v in ipairs(args) do
		out[#out + 1] = tostring(v)
	end
	for k, v in pairs(args) do
		if type(k) == "string" then
			out[#out + 1] = v == true and "--" .. k or "--" .. k .. "=" .. tostring(v)
		end
	end
	return out
end

local keymap = ya.sync(function()
	local bindings = {}
	for _, chord in pairs(km.mgr.rules:match()) do
		local on, run = {}, {}
		for _, key in ipairs(chord.on) do
			on[#on + 1] = key_name(key)
		end
		for _, action in ipairs(chord.run) do
			if not navigation[action.cmd.name] then
				run = {}
				break
			end
			run[#run + 1] = words(action.cmd)
		end
		bindings[#bindings + 1] = { on = on, run = #run > 0 and run or nil }
	end
	return ya.json_encode(bindings)
end)

local function notify(content, level)
	ya.notify { title = "twofaces", content = content, timeout = 5, level = level or "error" }
end

local function build()
	local assets = Url(tostring(rt.path.config_dir:join("plugins/twofaces.yazi/assets")))
	local entries, err = fs.read_dir(assets, {})
	if not entries then
		return nil, "Cannot read " .. tostring(assets) .. ": " .. tostring(err)
	end
	local sources, parts = {}, {}
	for _, entry in ipairs(entries) do
		if entry.name:match("%.swift$") then
			sources[#sources + 1] = tostring(entry.url)
		end
	end
	table.sort(sources)
	for _, source in ipairs(sources) do
		local file = io.open(source, "rb")
		parts[#parts + 1] = source:match("[^/]+$") .. "\0" .. file:read("a")
		file:close()
	end

	local cache = os.getenv("HOME") .. "/Library/Caches/twofaces.yazi"
	local dir = cache .. "/" .. ya.hash(table.concat(parts, "\0"))
	local bin = dir .. "/twofaces"
	if fs.cha(Url(bin)) then
		return bin
	end

	notify("Building the helper, this takes a few seconds", "info")
	fs.create("dir_all", Url(dir))
	local tmp = string.format("%s/twofaces.%d", dir, math.floor(ya.time() * 1e6))
	local output, run_err = Command("swiftc"):arg({ "-O", "-o", tmp }):arg(sources):stderr(Command.PIPED):output()
	if not output then
		return nil, "Cannot run swiftc (" .. tostring(run_err) .. "). Install Apple's Command Line Tools: xcode-select --install"
	elseif not output.status.success then
		fs.remove("file", Url(tmp))
		local hint = output.stderr:match("xcrun") and "\nInstall Apple's Command Line Tools: xcode-select --install" or ""
		return nil, "Building the helper failed:\n" .. output.stderr .. hint
	end
	fs.rename(Url(tmp), Url(bin))

	for _, old in ipairs(fs.read_dir(Url(cache), {}) or {}) do
		if tostring(old.url) ~= dir then
			fs.remove("dir_all", old.url)
		end
	end
	return bin
end

local function quoted(files)
	local out = {}
	for i, f in ipairs(files) do
		out[i] = ya.quote(f)
	end
	return table.concat(out, " ")
end

local function run(bin, args)
	local output, err = Command(bin):arg(args):stdout(Command.PIPED):stderr(Command.PIPED):output()
	if not output then
		notify("Cannot run the helper: " .. tostring(err))
	elseif not output.status.success then
		notify(output.stderr)
	else
		return output.stdout
	end
end

local function services(bin, files)
	local list = run(bin, { "services", table.unpack(files) })
	if not list then
		return
	end
	local titles = {}
	for title in list:gmatch("[^\n]+") do
		titles[#titles + 1] = title
	end
	if #titles == 0 then
		return notify("No services for this selection", "info")
	end
	open_menu(titles)
	while true do
		local idx = ya.which { cands = menu_keys, silent = true }
		local action = idx and menu_keys[idx].run
		if action == "quit" then
			return close_menu()
		elseif action == "submit" then
			local title = chosen()
			close_menu()
			return run(bin, { "perform", title, table.unpack(files) })
		elseif action then
			move(action)
		end
	end
end

local M = {}

function M:new(area)
	self._area = area
	return self
end

function M:reflow() return { self } end

function M:redraw()
	local area, titles = self._area, self.titles
	local width = 0
	for _, title in ipairs(titles) do
		width = math.max(width, ui.Line(title):width())
	end
	local w = math.min(math.max(width + 6, 30), area.w - 4)
	local rows = math.min(#titles, math.max(area.h - 8, 3))
	local rect = ui.Rect { x = area.x + (area.w - w) // 2, y = area.y + (area.h - rows - 2) // 3, w = w, h = rows + 2 }

	if self.cursor < self.offset then
		self.offset = self.cursor
	elseif self.cursor >= self.offset + rows then
		self.offset = self.cursor - rows + 1
	end
	local items = {}
	for i = self.offset + 1, self.offset + rows do
		if i == self.cursor + 1 then
			items[#items + 1] = ui.Line("\u{eb70} " .. titles[i]):style(th.pick.active)
		else
			items[#items + 1] = ui.Line("  " .. titles[i]):style(th.pick.inactive)
		end
	end

	return {
		ui.Clear(rect),
		ui.Border(ui.Edge.ALL):area(rect):type(ui.Border.ROUNDED):style(th.pick.border):title(ui.Line("Services:")),
		ui.List(items):area(rect:pad(ui.Pad(1, 1, 1, 1))),
	}
end

function M:entry(job)
	local action = job.args[1]
	if action ~= "look" then
		ya.emit("escape", { visual = true })
	end
	local files = action == "look" and hovered() or selected_or_hovered()
	if #files == 0 then
		return notify("No file selected", "warn")
	end
	local bin, err = build()
	if not bin then
		return notify(err)
	end
	if action == "look" then
		ya.emit("shell", {
			string.format(
				'pkill -x twofaces || exec %s look --follow "$YAZI_ID" --keys %s %s',
				ya.quote(bin),
				ya.quote(keymap()),
				quoted(files)
			),
			orphan = true,
		})
	elseif action == "drag" or action == "reveal" then
		ya.emit("shell", { string.format("%s %s %s", ya.quote(bin), action, quoted(files)), orphan = true })
	elseif action == "services" then
		services(bin, files)
	else
		notify("Unknown action: " .. tostring(action) .. " (look, drag, reveal, services)")
	end
end

return M

