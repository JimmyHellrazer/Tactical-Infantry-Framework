local TIF = TIF

local cvShow = CreateClientConVar("tif_debug_octree", "0", true, false,
	"Visualize the precomputed cover Octree cells and baked cover spots (0/1)", 0, 1)
local cvRadius = CreateClientConVar("tif_debug_octree_radius", "1600", true, false,
	"View radius for the Octree cover visualization (400-4000)", 400, 4000)

local state = {
	version = -1,
	ready = false,
	total = 0,
	qLeft = 0,
	ain = 0,
	hints = 0,
	nav = 0,
	boxes = {},
	spots = {},
	lastReq = 0,
	lastOrigin = nil,
	lastRadius = 0,
}

local DEPTH_COLS = {
	[0] = Color(90, 110, 150, 90),
	[1] = Color(80, 140, 190, 110),
	[2] = Color(70, 180, 220, 130),
	[3] = Color(60, 215, 225, 155),
	[4] = Color(70, 235, 190, 180),
	[5] = Color(120, 245, 145, 200),
	[6] = Color(195, 245, 105, 215),
	[7] = Color(255, 210, 90, 230),
	[8] = Color(255, 145, 85, 240),
}

local LEAF_FILL = Color(55, 200, 220, 16)
local COL_LOW = Color(90, 255, 135, 255)
local COL_HIGH = Color(85, 205, 255, 255)
local COL_AIN = Color(255, 205, 75, 255)
local COL_HINT = Color(255, 125, 65, 255)
local COL_EDGE = Color(255, 240, 110, 255)
local COL_NORM = Color(255, 255, 255, 230)
local COL_BG = Color(10, 14, 20, 205)
local COL_TXT = Color(220, 240, 255, 255)
local COL_SUB = Color(155, 185, 210, 255)

local ZERO_ANG = Angle(0, 0, 0)
local ZERO_VEC = Vector(0, 0, 0)
local SPOT_MINS = Vector(-6, -6, 0)
local SPOT_MAXS_LOW = Vector(6, 6, 34)
local SPOT_MAXS_HIGH = Vector(6, 6, 58)
local UP_LOW = Vector(0, 0, 30)
local UP_HIGH = Vector(0, 0, 52)
local UP_NORM = Vector(0, 0, 22)

net.Receive("tif_covermap_dbg", function()
	state.version = net.ReadUInt(24)
	state.ready = net.ReadBool()
	state.total = net.ReadUInt(16)
	state.qLeft = net.ReadUInt(16)
	state.ain = net.ReadUInt(16)
	state.hints = net.ReadUInt(16)
	state.nav = net.ReadUInt(16)

	local nBoxes = net.ReadUInt(10)
	local boxes = {}
	for i = 1, nBoxes do
		local minX, minY, minZ = net.ReadFloat(), net.ReadFloat(), net.ReadFloat()
		local maxX, maxY, maxZ = net.ReadFloat(), net.ReadFloat(), net.ReadFloat()
		local depth = net.ReadUInt(4)
		local count = net.ReadUInt(8)
		boxes[i] = {
			mins = Vector(minX, minY, minZ),
			maxs = Vector(maxX, maxY, maxZ),
			depth = depth,
			count = count,
		}
	end
	state.boxes = boxes

	local nSpots = net.ReadUInt(10)
	local spots = {}
	for i = 1, nSpots do
		local pos = net.ReadVector()
		local ny = net.ReadInt(10)
		local flags = net.ReadUInt(5)
		local r = math.rad(ny)
		local nx, nyv = math.cos(r), math.sin(r)
		spots[i] = {
			pos = pos,
			normal = Vector(nx, nyv, 0),
			left = Vector(nyv, -nx, 0),
			right = Vector(-nyv, nx, 0),
			high = bit.band(flags, 1) ~= 0,
			edgeL = bit.band(flags, 2) ~= 0,
			edgeR = bit.band(flags, 4) ~= 0,
			ain = bit.band(flags, 8) ~= 0,
			hint = bit.band(flags, 16) ~= 0,
		}
	end
	state.spots = spots
end)

local function maybe_request()
	local now = RealTime()
	local radius = math.Clamp(math.floor(cvRadius:GetFloat()), 400, 4000)
	local origin = EyePos()
	local moved = not state.lastOrigin or state.lastOrigin:DistToSqr(origin) > 96 * 96
	local interval = (not state.ready or moved or radius ~= state.lastRadius) and 0.45 or 1.5

	if now - state.lastReq < interval then return end

	state.lastReq = now
	state.lastOrigin = Vector(origin)
	state.lastRadius = radius

	net.Start("tif_covermap_dbg_req")
	net.WriteUInt(radius, 13)
	net.SendToServer()
end

hook.Add("PostDrawTranslucentRenderables", "tif_covermap_octree_viz", function(depth, sky)
	if depth or sky or not cvShow:GetBool() then return end

	maybe_request()

	render.SetColorMaterial()

	local boxes = state.boxes
	for i = 1, #boxes do
		local b = boxes[i]
		local col = DEPTH_COLS[b.depth] or DEPTH_COLS[8]
		if b.count > 0 then
			render.DrawBox(ZERO_VEC, ZERO_ANG, b.mins, b.maxs, LEAF_FILL, true)
		end
		render.DrawWireframeBox(ZERO_VEC, ZERO_ANG, b.mins, b.maxs, col, true)
	end

	local spots = state.spots
	for i = 1, #spots do
		local s = spots[i]
		local pos = s.pos
		local col = s.hint and COL_HINT or (s.ain and COL_AIN or (s.high and COL_HIGH or COL_LOW))

		render.DrawWireframeBox(pos, ZERO_ANG, SPOT_MINS, s.high and SPOT_MAXS_HIGH or SPOT_MAXS_LOW, col, true)

		local base = pos + UP_NORM
		render.DrawLine(base, base + s.normal * 22, COL_NORM, true)

		local ez = pos + (s.high and UP_HIGH or UP_LOW)
		if s.edgeL then
			render.DrawLine(ez, ez + s.left * 24, COL_EDGE, true)
		end
		if s.edgeR then
			render.DrawLine(ez, ez + s.right * 24, COL_EDGE, true)
		end
	end
end)

hook.Add("HUDPaint", "tif_covermap_octree_hud", function()
	if not cvShow:GetBool() then return end

	local status = state.ready and "ready" or ("baking (" .. state.qLeft .. " seeds left)")
	local line1 = string.format("TIF Cover Octree: %d spots [%s] | shown: %d cells, %d spots",
		state.total, status, #state.boxes, #state.spots)
	local line2 = string.format("Sources: .ain=%d  hints=%d  nav=%d  |  Green=Low  Cyan=High  Yellow=Peek Edge  Gold=AIN",
		state.ain, state.hints, state.nav)

	surface.SetFont("DermaDefaultBold")
	local w1, h1 = surface.GetTextSize(line1)
	surface.SetFont("DermaDefault")
	local w2, h2 = surface.GetTextSize(line2)

	local w = math.max(w1, w2) + 18
	local h = h1 + h2 + 16
	local x, y = 16, 16

	surface.SetDrawColor(COL_BG)
	surface.DrawRect(x, y, w, h)

	surface.SetFont("DermaDefaultBold")
	surface.SetTextColor(COL_TXT)
	surface.SetTextPos(x + 9, y + 6)
	surface.DrawText(line1)

	surface.SetFont("DermaDefault")
	surface.SetTextColor(COL_SUB)
	surface.SetTextPos(x + 9, y + 8 + h1)
	surface.DrawText(line2)
end)
