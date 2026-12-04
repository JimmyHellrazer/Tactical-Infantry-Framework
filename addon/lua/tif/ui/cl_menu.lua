local TIF = TIF

local MAT_DIR = "tif/radial/"
local TEX = 512
local R_OUT, R_IN = 240, 104
local R_ITEMS = 172
local ICON = 54
local DOT = 44

local COL_BASE = Color(0, 0, 0)
local COL_HOVER = Color(255, 255, 255)
local COL_TEXT = Color(255, 255, 255)
local COL_DIM = Color(170, 170, 170)
local COL_DARK = Color(0, 0, 0)

local MENUS = {
	main = {
		title = "SQUAD",
		items = {
			{ name = "Follow", label = "Follow me", icon = "follow", cmd = "tif_order follow" },
			{ name = "Hold", label = "Hold", icon = "hold", cmd = "tif_order hold" },
			{ name = "Advance", label = "Advance", icon = "advance", cmd = "tif_order advance" },
			{ name = "Regroup", label = "Regroup", icon = "regroup", cmd = "tif_order regroup" },
			{ name = "Clear", label = "Clear building", icon = "clear", cmd = "tif_order clear" },
			{ name = "Free", label = "Free", icon = "free", cmd = "tif_order free" },
			{ name = "Formation", label = "Formation", icon = "formation", sub = "formation" },
			{ name = "Squad", label = "Squad", icon = "squad", sub = "squad" },
		},
	},
	formation = {
		title = "FORMATION",
		items = {
			{ name = "Wedge", label = "Wedge", icon = "wedge", cmd = "tif_formation wedge" },
			{ name = "Column", label = "Column", icon = "column", cmd = "tif_formation column" },
			{ name = "Line", label = "Line", icon = "line", cmd = "tif_formation line" },
			{ name = "File", label = "File", icon = "file", cmd = "tif_formation file" },
		},
	},
	ping = {
		title = "PING",
		root = true,
		items = {
			{ name = "Enemy", label = "Enemy there", icon = "ping_enemy", cmd = "tif_ping enemy" },
			{ name = "Grenade", label = "Grenade there", icon = "ping_grenade", cmd = "tif_ping grenade" },
			{ name = "Check", label = "Check it out", icon = "ping_search", cmd = "tif_ping search" },
			{ name = "Look", label = "Look there", icon = "ping_look", cmd = "tif_ping look" },
		},
	},
	squad = {
		title = "SQUAD",
		items = {
			{ name = "Take command", label = "Take command", icon = "command", cmd = "tif_follow" },
			{ name = "Dismiss", label = "Dismiss", icon = "dismiss", cmd = "tif_dismiss" },
		},
	},
}

local cvKey = CreateClientConVar("tif_cl_key_squad", "", true, false,
	"Key that opens the squad wheel while held (key name, empty = unbound)")
local cvPing = CreateClientConVar("tif_cl_key_ping", "", true, false,
	"Key to ping: tap to mark what is under your crosshair, hold for the ping wheel (key name, empty = unbound)")
local TAP = 0.2

surface.CreateFont("tif_radial_title", { font = "Roboto", size = 24, weight = 800, antialias = true })
surface.CreateFont("tif_radial_hint", { font = "Roboto", size = 15, weight = 500, antialias = true })
surface.CreateFont("tif_radial_item", { font = "Roboto", size = 15, weight = 700, antialias = true })

local mats = {}
local function mat(name)
	local m = mats[name]
	if not m then
		m = Material(MAT_DIR .. name .. ".png", "smooth mips")
		mats[name] = m
	end

	return m
end

local function tex(name, x, y, size, rot, col, alpha)
	surface.SetMaterial(mat(name))
	surface.SetDrawColor(col.r, col.g, col.b, alpha)
	surface.DrawTexturedRectRotated(x, y, size, size, rot or 0)
end

local function mix(a, b, t)
	return Color(Lerp(t, a.r, b.r), Lerp(t, a.g, b.g), Lerp(t, a.b, b.b))
end

local panel

local function close()
	if IsValid(panel) then
		panel:Remove()
	end

	panel = nil
end

local function show(self, key)
	self.menu = MENUS[key]
	self.key = key
	self.glow = {}
	self.hover = nil
	self.shownAt = SysTime()
	input.SetCursorPos(ScrW() * 0.5, ScrH() * 0.5)
end

local function hovered(self)
	local mx, my = input.GetCursorPos()
	local dx, dy = mx - ScrW() * 0.5, my - ScrH() * 0.5
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist < (R_IN - 10) * self.scale then return nil end

	local n = #self.menu.items
	local step = 360 / n
	local ang = math.deg(math.atan2(dx, -dy)) % 360
	return math.floor((ang + step * 0.5) / step) % n + 1
end

local function back(self)
	if self.key ~= "main" and not self.menu.root then
		surface.PlaySound("tif/ui/wheel_back.wav")
		show(self, "main")
	else
		close()
	end
end

local function choose(self, index)
	local item = index and self.menu.items[index]
	if not item then
		back(self)
		return
	end

	if item.sub then
		surface.PlaySound("tif/ui/wheel_sub.ogg")
		self.hold = false
		show(self, item.sub)
		return
	end

	surface.PlaySound("tif/ui/wheel_select.wav")
	LocalPlayer():ConCommand(item.cmd)
	close()
end

local function paint(self, w, h)
	local cx, cy = w * 0.5, h * 0.5
	local t = math.Clamp((SysTime() - self.shownAt) / 0.12, 0, 1)
	local ease = 1 - (1 - t) * (1 - t)
	local size = math.Clamp(h * 0.46, 380, 560)
	self.scale = size / TEX
	local draw_size = size * (0.92 + 0.08 * ease)
	local k = draw_size / TEX
	local a = ease

	local items = self.menu.items
	local n = #items
	local step = 360 / n
	local hover = hovered(self)

	if hover ~= self.hover then
		self.hover = hover
		if hover then
			surface.PlaySound("tif/ui/wheel_hover.wav")
		end
	end

	tex("ring" .. n, cx, cy, draw_size, 0, COL_BASE, 200 * a)

	local ft = FrameTime()
	for i = 1, n do
		local g = math.Approach(self.glow[i] or 0, i == hover and 1 or 0, ft * 10)
		self.glow[i] = g

		if g > 0 then
			tex("wedge" .. n, cx, cy, draw_size, -(i - 1) * step, COL_HOVER, 235 * g * a)
		end
	end

	tex("center", cx, cy, draw_size, 0, COL_BASE, 200 * a)

	for i = 1, n do
		local item = items[i]
		local g = self.glow[i] or 0
		local ang = math.rad(-90 + (i - 1) * step)
		local x, y = cx + math.cos(ang) * R_ITEMS * k, cy + math.sin(ang) * R_ITEMS * k
		local col = mix(COL_TEXT, COL_DARK, g)
		local s = ICON * k

		tex("icon_" .. item.icon, x, y - 9 * k, s, 0, col, 255 * a)
		draw.SimpleText(item.name, "tif_radial_item", x, y + 26 * k, ColorAlpha(col, 255 * a), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	local item = hover and items[hover]
	if item then
		draw.SimpleText(item.label, "tif_radial_title", cx, cy, ColorAlpha(COL_TEXT, 255 * a), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	elseif self.key ~= "main" and not self.menu.root then
		tex("icon_back", cx, cy - 10, 34 * k, 0, COL_DIM, 255 * a)
		draw.SimpleText("Back", "tif_radial_hint", cx, cy + 20, ColorAlpha(COL_DIM, 255 * a), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	else
		draw.SimpleText(self.menu.title, "tif_radial_title", cx, cy, ColorAlpha(COL_TEXT, 255 * a), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	local mx, my = input.GetCursorPos()
	tex("center", mx, my, DOT * k, 0, color_white, 235 * a)
end

local function open(hold, key)
	close()

	panel = vgui.Create("EditablePanel")
	panel:SetSize(ScrW(), ScrH())
	panel:SetPos(0, 0)
	panel:MakePopup()
	panel:SetKeyboardInputEnabled(false)
	panel:SetCursor("blank")
	panel.hold = hold
	panel.scale = 1
	panel.Paint = paint

	panel.OnMousePressed = function(self, code)
		if code == MOUSE_LEFT then
			choose(self, hovered(self))
		elseif code == MOUSE_RIGHT then
			back(self)
		end
	end

	panel.Think = function(self)
		local ply = LocalPlayer()
		if not IsValid(ply) or not ply:Alive() or gui.IsGameUIVisible() then
			close()
		end
	end

	show(panel, key or "main")
end

local function release()
	if not IsValid(panel) or not panel.hold then return end

	local index = hovered(panel)
	if index then
		choose(panel, index)
	else
		close()
	end
end

local keyCache = {}

local function key_code(cv)
	local raw = cv:GetString()
	local c = keyCache[cv]
	if c and c.raw == raw then return c.code end

	local name = string.lower(string.Trim(raw))
	local code = name ~= "" and input.GetKeyCode(name) or 0
	code = code and code > 0 and code or 0
	keyCache[cv] = { raw = raw, code = code }
	return code
end

local function input_blocked()
	if gui.IsGameUIVisible() or gui.IsConsoleVisible() then return true end

	local ply = LocalPlayer()
	if not IsValid(ply) or not ply:Alive() or ply:IsTyping() then return true end

	local focus = vgui.GetKeyboardFocus()
	return IsValid(focus) and focus ~= panel
end

local KEYS = {
	{ cv = cvKey, menu = "main" },
	{ cv = cvPing, menu = "ping", tap = "tif_ping auto" },
}

local function key_pressed(k)
	k.downAt = RealTime()
	if not k.tap and not IsValid(panel) and not input_blocked() then
		open(true, k.menu)
		k.opened = true
	end
end

local function key_held(k)
	if k.tap and not k.opened and k.downAt and RealTime() - k.downAt > TAP and not IsValid(panel) and not input_blocked() then
		open(true, k.menu)
		k.opened = true
	end
end

local function key_released(k)
	if k.opened then
		release()
	elseif k.tap and k.downAt and not input_blocked() then
		LocalPlayer():ConCommand(k.tap)
	end

	k.opened, k.downAt = false, nil
end

hook.Add("Think", "tif_squad_wheel_key", function()
	for _, k in ipairs(KEYS) do
		local code = key_code(k.cv)
		local down = code > 0 and input.IsButtonDown(code)

		if down and not k.wasDown then
			key_pressed(k)
		elseif down then
			key_held(k)
		elseif k.wasDown then
			key_released(k)
		end

		k.wasDown = down
	end
end)

concommand.Add("tif_menu", function()
	if IsValid(panel) then
		close()
	else
		open(false)
	end
end, nil, "Open the squad order wheel")
concommand.Add("+tif_menu", function() open(true) end)
concommand.Add("tif_ping_menu", function()
	if IsValid(panel) then
		close()
	else
		open(false, "ping")
	end
end, nil, "Open the ping wheel")
concommand.Add("-tif_menu", release)
