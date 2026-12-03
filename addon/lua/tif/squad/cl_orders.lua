local TIF = TIF
TIF.OrdersCL = TIF.OrdersCL or {}
local O = TIF.OrdersCL

O.MARKER_TIME = 10
O.MARKER_FADE = 2
O.FLASH_TIME = 3
O.SCAN = 0.5
O.HEAD = Vector(0, 0, 84)
O.MARKER_UP = Vector(0, 0, 24)
O.ICON = 30
O.HEAD_ICON = 16
O.FLASH_ICON = 24
O.FADE_NEAR, O.FADE_FAR = 600, 3000
O.MARKED = { hold = true, advance = true, clear = true }
O.LABEL = { hold = "HOLD", advance = "ADVANCE", clear = "CLEAR" }
O.PING_TIME = 8
O.PING_MAX = 8
O.PING_LABEL = { enemy = "ENEMY", grenade = "GRENADE", search = "CHECK", look = "LOOK" }
O.PING_COLOR = {
	enemy = Color(255, 90, 70),
	grenade = Color(255, 170, 60),
	search = Color(120, 200, 255),
	look = Color(255, 255, 255),
}
O.pings = O.pings or {}

O.mine = O.mine or {}
O.flash = O.flash or {}
O.flashUntil = O.flashUntil or 0
O.marker = O.marker or nil

local cvShow = CreateClientConVar("tif_cl_squad_markers", "1", true, false,
	"Show your squad above their heads, where you sent them, and pings", 0, 1)

local mats = {}
local function icon(name)
	local m = mats[name]
	if not m then
		m = Material("tif/radial/icon_" .. name .. ".png", "smooth mips")
		mats[name] = m
	end

	return m
end

net.Receive("tif_order_ack", function()
	local text = net.ReadString()
	local kind = net.ReadString()
	local pos = net.ReadBool() and net.ReadVector() or nil
	local flash = {}

	for _ = 1, net.ReadUInt(6) do
		local e = net.ReadEntity()
		if IsValid(e) then
			flash[e] = true
		end
	end

	notification.AddLegacy(text, NOTIFY_GENERIC, 3)
	O.flash, O.flashUntil = flash, RealTime() + O.FLASH_TIME

	if pos and O.MARKED[kind] then
		O.marker = { kind = kind, pos = pos, untilT = RealTime() + O.MARKER_TIME }
	elseif kind ~= "" then
		O.marker = nil
	end
end)

net.Receive("tif_ping", function()
	local kind = net.ReadString()
	local pos = net.ReadVector()
	local by = net.ReadEntity()
	if not O.PING_LABEL[kind] then return end

	table.insert(O.pings, 1, { kind = kind, pos = pos, by = by, untilT = RealTime() + O.PING_TIME })
	O.pings[O.PING_MAX + 1] = nil
	surface.PlaySound("tif/ui/wheel_hover.wav")
end)

local nextScan = 0
local function scan(now)
	if now < nextScan then return end
	nextScan = now + O.SCAN

	local me = LocalPlayer()
	local mine = {}
	for _, e in ipairs(ents.FindByClass("tif_soldier")) do
		if e:GetNW2Entity("tif_sqlead", NULL) == me then
			mine[#mine + 1] = e
		end
	end

	O.mine = mine
end

local function draw_icon(name, x, y, size, alpha, col)
	surface.SetMaterial(icon(name))
	surface.SetDrawColor(col and col.r or 255, col and col.g or 255, col and col.b or 255, alpha)
	surface.DrawTexturedRect(x - size / 2, y - size / 2, size, size)
end

local function distance_alpha(pos, eye)
	local d = pos:Distance(eye)
	return 255 * (1 - math.Clamp((d - O.FADE_NEAR) / (O.FADE_FAR - O.FADE_NEAR), 0, 0.7))
end

local function head(e, eye, size)
	if not IsValid(e) or e:IsDormant() or e:Health() <= 0 then return end

	local pos = e:GetPos() + O.HEAD
	local s = pos:ToScreen()
	if not s.visible then return end

	draw_icon("squad", s.x, s.y, size, distance_alpha(pos, eye))
end

local function draw_heads(now, eye)
	local flashing = now < O.flashUntil
	local seen = {}

	for _, e in ipairs(O.mine) do
		seen[e] = true
		head(e, eye, flashing and O.flash[e] and O.FLASH_ICON or O.HEAD_ICON)
	end

	if not flashing then return end

	for e in pairs(O.flash) do
		if not seen[e] then
			head(e, eye, O.FLASH_ICON)
		end
	end
end

local function draw_marker(now, eye)
	local m = O.marker
	if not m then return end

	if now >= m.untilT then
		O.marker = nil
		return
	end

	local pos = m.pos + O.MARKER_UP
	local s = pos:ToScreen()
	if not s.visible then return end

	local alpha = 255 * math.Clamp((m.untilT - now) / O.MARKER_FADE, 0, 1)
	draw_icon(m.kind, s.x, s.y, O.ICON, alpha)

	local meters = math.floor(pos:Distance(eye) * 0.01905)
	draw.SimpleTextOutlined(O.LABEL[m.kind] .. "  " .. meters .. " m", "tif_radial_hint", s.x, s.y + O.ICON * 0.6,
		Color(255, 255, 255, alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 1, Color(0, 0, 0, alpha))
end

local function label(text, x, y, col, alpha)
	draw.SimpleTextOutlined(text, "tif_radial_hint", x, y, ColorAlpha(col, alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 1, Color(0, 0, 0, alpha))
end

local function draw_pings(now, eye)
	local me = LocalPlayer()
	for i = #O.pings, 1, -1 do
		local p = O.pings[i]
		if now >= p.untilT then
			table.remove(O.pings, i)
		else
			local pos = p.pos + O.MARKER_UP
			local s = pos:ToScreen()
			if s.visible then
				local alpha = 255 * math.Clamp((p.untilT - now) / O.MARKER_FADE, 0, 1)
				local col = O.PING_COLOR[p.kind]
				draw_icon("ping_" .. p.kind, s.x, s.y, O.ICON, alpha, col)

				local text = O.PING_LABEL[p.kind] .. "  " .. math.floor(pos:Distance(eye) * 0.01905) .. " m"
				if IsValid(p.by) and p.by ~= me then
					text = p.by:Nick() .. ": " .. text
				end

				label(text, s.x, s.y + O.ICON * 0.6, col, alpha)
			end
		end
	end
end

hook.Add("HUDPaint", "tif_squad_orders", function()
	if not cvShow:GetBool() then return end

	local now = RealTime()
	local eye = EyePos()
	scan(now)
	draw_heads(now, eye)
	draw_marker(now, eye)
	draw_pings(now, eye)
end)
