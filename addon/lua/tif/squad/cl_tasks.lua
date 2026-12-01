local TIF = TIF

TIF.TasksCL = TIF.TasksCL or {}
local C = TIF.TasksCL
C.view = C.view or nil
C.at = C.at or 0
C.STALE = 2
C.LABEL_DIST = 3000

local COL = {
	sel = Color(255, 210, 60),
	task = Color(90, 200, 255),
	auto = Color(150, 150, 150, 160),
	draft = Color(120, 255, 120),
	gun = Color(255, 110, 70),
}
local UP = Vector(0, 0, 8)
local HEAD = Vector(0, 0, 90)
local ENDS = { loop = "loop", back = "there and back", hold = "stop and hold" }

net.Receive("tif_task_view", function()
	C.view = net.ReadTable()
	C.at = RealTime()
end)

function C.Holding()
	local ply = LocalPlayer()
	local w = IsValid(ply) and ply:GetActiveWeapon()
	return IsValid(w) and w:GetClass() == "gmod_tool" and GetConVarString("gmod_toolmode") == "tif_tasking"
end

local function line(a, b, col)
	render.DrawLine(a + UP, b + UP, col, true)
end

local function dot(p, col, size)
	render.DrawWireframeSphere(p + UP, size or 10, 8, 8, col, true)
end

local function draw_route(pts, ends, col)
	for i = 1, #pts do
		dot(pts[i], col, i == 1 and 14 or 9)

		if i > 1 then
			line(pts[i - 1], pts[i], col)
		end
	end

	if ends == "loop" and #pts > 2 then
		line(pts[#pts], pts[1], col)
	end
end

local function label(pos, text, col)
	local eye = EyePos()
	if eye:DistToSqr(pos) > C.LABEL_DIST * C.LABEL_DIST then return end

	local ang = (pos - eye):Angle()
	ang:RotateAroundAxis(ang:Right(), 90)
	ang:RotateAroundAxis(ang:Up(), -90)
	cam.Start3D2D(pos, ang, 0.12)
	draw.SimpleTextOutlined(text, "DermaLarge", 0, 0, col, TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM, 2, color_black)
	cam.End3D2D()
end

local function describe(row)
	local def = TIF.Factions and TIF.Factions[row.fac]
	local who = (def and def.name or row.fac) .. " x" .. row.n

	if row.auto then return who .. ": auto patrol" end
	if row.kind == "patrol" then return who .. ": route, " .. (ENDS[row.ends] or row.ends) .. ", " .. (row.pace or "walk") end
	if row.kind == "hold" then return who .. ": post" .. (row.gun and (row.mounted and ", on the gun" or ", gun assigned") or "") end

	return who .. ": " .. row.kind
end

hook.Add("PostDrawTranslucentRenderables", "tif_tasks_view", function(depth, sky)
	if depth or sky then return end

	local v = C.view
	if not v or RealTime() - C.at > C.STALE or not C.Holding() then return end

	render.SetColorMaterial()

	for _, row in ipairs(v.squads or {}) do
		local selected = row.id == v.sel
		local col = selected and COL.sel or (row.auto and COL.auto or COL.task)

		if row.route then
			draw_route(row.route, row.ends, col)
		end

		if row.post then
			dot(row.post, col, 18)
			local r = math.rad(row.yaw or 0)
			line(row.post, row.post + Vector(math.cos(r), math.sin(r), 0) * 80, col)
			line(row.lead, row.post, col)
		end

		if row.gun then
			dot(row.gun, COL.gun, 22)
			line(row.gunner, row.gun, COL.gun)
		end

		if selected then
			dot(row.lead, COL.sel, 30)
		end
	end

	local d = v.draft or {}
	if #d > 0 then
		draw_route(d, "open", COL.draft)
	end

	for _, row in ipairs(v.squads or {}) do
		local selected = row.id == v.sel
		label(row.lead + HEAD, describe(row), selected and COL.sel or (row.auto and COL.auto or COL.task))
	end

	for i, p in ipairs(d) do
		label(p + Vector(0, 0, 30), tostring(i), COL.draft)
	end
end)
