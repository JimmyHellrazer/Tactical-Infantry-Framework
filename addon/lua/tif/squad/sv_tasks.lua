local TIF = TIF
local AW = TIF.AWARE

TIF.Tasks = TIF.Tasks or {}
local T = TIF.Tasks

T.CALM = 15
T.TICK = 1
T.RING = { 1000, 2600 }
T.POINTS = { 4, 6 }
T.MAX_DZ = 200
T.MAX_AREAS = 4000
T.RETRY = 60
T.BUILDS_PER_TICK = 2
T.GUARD_SHARE = 0.5
T.VIEW_EVERY = 0.5
T.MAX_DRAFT = 32
T.GUN_RESTORE = 160
T.ENDS = { loop = true, back = true, hold = true }
T.PACES = { walk = true, careful = true, run = true }

local cvAuto = CreateConVar("tif_auto_patrol", "1", FCVAR_ARCHIVE + FCVAR_NOTIFY,
	"Calm squads without a task walk a patrol loop around where they spawned (1/0)")
local cvAdmin = CreateConVar("tif_tasking_adminonly", "1", FCVAR_ARCHIVE + FCVAR_NOTIFY,
	"Only admins can use the TIF Tasking tool in multiplayer (1/0)")

util.AddNetworkString("tif_task_view")

function T.CanUse(ply)
	if not IsValid(ply) then return false end
	if game.SinglePlayer() or not cvAdmin:GetBool() then return true end

	return ply:IsAdmin()
end

local function members(sq)
	return TIF.Squad.Members(sq)
end

function T.Eligible(sq)
	if sq.noAutoPatrol or sq.tifTask or sq.static or sq.cqb or sq.mount or sq.tifAttack then return false end
	if not sq.order or sq.order.kind ~= "free" then return false end

	local L = sq.leader
	if not IsValid(L) or L:IsPlayer() then return false end

	local list = members(sq)
	if #list == 0 then return false end

	local guards = 0

	for _, m in ipairs(list) do
		if m.tifBase or m.tifHunter or m.tifPress or m.tifGuardPost or m.tifLeash or m.tifVeh or m.tifHeli or m.tifRVBPost then
			return false
		end

		if m.tifArchId == "guard" then
			guards = guards + 1
		end
	end

	if guards / #list > T.GUARD_SHARE then return false end

	return hook.Run("TIF_AutoPatrol", sq) ~= false
end

local function calm(sq)
	for _, m in ipairs(members(sq)) do
		if (m.tifAware or AW.UNAWARE) > AW.UNAWARE then return false end
	end

	return true
end

function T.BuildLoop(home)
	if not (navmesh and navmesh.GetNavAreaCount and navmesh.GetNavAreaCount() > 0) then return nil end

	local start = navmesh.GetNearestNavArea(home, false, 300, false, true)
	if not IsValid(start) then return nil end

	local lo, hi = T.RING[1], T.RING[2]
	local mid = (lo + hi) * 0.5
	local count = math.random(T.POINTS[1], T.POINTS[2])
	local turn = math.Rand(0, 360)
	local seen, queue, head = { [start] = true }, { start }, 1
	local sectors = {}

	while head <= #queue and #queue < T.MAX_AREAS do
		local a = queue[head]
		head = head + 1
		local c = a:GetCenter()
		local dx, dy = c.x - home.x, c.y - home.y
		local d = math.sqrt(dx * dx + dy * dy)

		if d <= hi then
			if d >= lo and math.abs(c.z - home.z) <= T.MAX_DZ and not a:IsUnderwater() then
				local ang = (math.deg(math.atan2(dy, dx)) - turn) % 360
				local s = math.floor(ang / (360 / count)) + 1
				local score = -math.abs(d - mid) + math.random() * 300
				local best = sectors[s]

				if not best or score > best.score then
					sectors[s] = { pos = c, score = score }
				end
			end

			for _, nb in ipairs(a:GetAdjacentAreas()) do
				if not seen[nb] then
					seen[nb] = true
					queue[#queue + 1] = nb
				end
			end
		end
	end

	local route = { Vector(home) }

	for s = 1, count do
		if sectors[s] then
			route[#route + 1] = sectors[s].pos
		end
	end

	if #route < 3 then return nil end

	return route
end

function T.SetRoute(sq, pts, ends, pace, quiet)
	local route = {}

	for i, p in ipairs(pts) do
		route[i] = TIF.Move.Snap(p) or Vector(p)
	end

	if quiet then
		sq.order = { kind = "patrol", time = CurTime() }

		for _, m in ipairs(members(sq)) do
			m.tifPost = nil
			m.tifSearch = nil
		end
	else
		TIF.Squad.SetOrder(sq, "patrol")
	end

	local o = sq.order
	o.route = route
	o.ends = T.ENDS[ends] and ends or "loop"
	o.pace = T.PACES[pace] and pace or "walk"

	if o.ends ~= "loop" then
		o.i = 1
	end

	TIF.Squad.Publish(sq)
	return route
end

function T.StartAuto(sq, now)
	local L = sq.leader
	local home = sq.tifHome or L:GetPos()
	sq.tifHome = home

	local route = T.BuildLoop(home)
	if not route then
		sq.tifAutoRetry = now + T.RETRY
		return false
	end

	T.SetRoute(sq, route, "loop", "walk", true)
	sq.tifAuto = true

	if TIF.Event then
		TIF.Event("tasks", "squad ", sq.id, " ", sq.faction or "", ": auto patrol, ", #route, " points")
	end

	return true
end

function T.StopAuto(sq)
	if not sq.tifAuto then return end

	sq.tifAuto, sq.tifCalmSince = nil, nil
	sq.order = { kind = "free", time = CurTime() }
	TIF.Squad.Publish(sq)
end

local function tick()
	if not cvAuto:GetBool() or (TIF.AIDisabled and TIF.AIDisabled()) then return end

	local now = CurTime()
	local builds = 0

	for _, sq in pairs(TIF.Squad.List) do
		if T.Eligible(sq) then
			if calm(sq) then
				sq.tifCalmSince = sq.tifCalmSince or now

				if now - sq.tifCalmSince >= T.CALM and now >= (sq.tifAutoRetry or 0) and builds < T.BUILDS_PER_TICK then
					builds = builds + 1
					T.StartAuto(sq, now)
				end
			else
				sq.tifCalmSince = nil
			end
		end
	end
end

T.Tick = tick
timer.Create("tif_auto_patrol", T.TICK, 0, tick)

cvars.AddChangeCallback("tif_auto_patrol", function(_, _, new)
	if tonumber(new) ~= 0 then return end

	for _, sq in pairs(TIF.Squad.List) do
		T.StopAuto(sq)
	end
end, "tif_tasks")

local function drop_gunners(sq)
	for _, m in ipairs(members(sq)) do
		if m.tifRVBPost then
			m.tifRVBPost = nil

			if m.tifRVB and TIF.RVB then
				TIF.RVB.Dismount(m, "task changed")
			end
		end
	end
end

function T.Clear(sq)
	drop_gunners(sq)
	sq.tifTask, sq.tifAuto, sq.tifCalmSince, sq.tifAutoRetry = nil, nil, nil, nil
	TIF.Squad.SetOrder(sq, "free")
end

function T.AssignGun(sq, pos, radius)
	local R = TIF.RVB
	if not (R and R.On and R.On() and R.FindGun) then return nil end

	local gun = R.FindGun(pos, radius or R.POST_DIST)
	if not gun then return nil end

	local pick

	for _, m in ipairs(members(sq)) do
		if m ~= sq.leader and not m.tifRVBPost and not (m.tifArch and m.tifArch.bomber) then
			pick = m
			break
		end
	end

	pick = pick or (IsValid(sq.leader) and sq.leader.TIFSoldier and sq.leader) or nil
	if not pick then return nil end

	pick.tifRVBPost = gun
	sq.order.gunAt = gun:GetPos()

	if sq.tifTask then
		sq.tifTask.gun = gun
	end

	return gun, pick
end

function T.Post(sq, pos, yaw, useGun)
	drop_gunners(sq)
	local p = TIF.Move.Snap(pos) or Vector(pos)
	TIF.Squad.SetOrder(sq, "hold", p, yaw)
	sq.tifTask = { kind = "post", pos = p, yaw = yaw }
	sq.tifAuto = nil

	local gun
	if useGun then
		gun = T.AssignGun(sq, p)
	end

	if TIF.Event then
		TIF.Event("tasks", "squad ", sq.id, ": guard post", gun and (" with " .. gun:GetClass()) or "")
	end

	return gun
end

function T.Route(sq, pts, ends, pace)
	if #pts < 2 then return nil end

	drop_gunners(sq)
	local route = T.SetRoute(sq, pts, ends, pace, false)
	sq.tifTask = { kind = "route" }
	sq.tifAuto = nil

	if TIF.Event then
		TIF.Event("tasks", "squad ", sq.id, ": route, ", #route, " points, ", sq.order.ends, ", ", sq.order.pace)
	end

	return route
end

function T.Split(npc)
	if not (IsValid(npc) and npc.TIFSoldier) then return nil end

	local sq = npc.tifSquad
	if sq and #members(sq) == 1 then return sq end

	return TIF.API.FormSquad({ npc })
end

function T.Restore(sq, o)
	if o.gunAt then
		sq.tifTask = sq.tifTask or { kind = "post", pos = sq.order.pos, yaw = sq.order.yaw }
		T.AssignGun(sq, o.gunAt, T.GUN_RESTORE)
	end
end

function T.Selected(ply)
	local id = ply.tifTaskSel
	local sq = id and TIF.Squad.List[id]
	if not sq or #members(sq) == 0 then
		ply.tifTaskSel = nil
		return nil
	end

	return sq
end

function T.Select(ply, sq)
	ply.tifTaskSel = sq and sq.id or nil
	ply.tifTaskDraft = {}
end

function T.AddDraft(ply, pos)
	local d = ply.tifTaskDraft or {}
	ply.tifTaskDraft = d
	if #d >= T.MAX_DRAFT then return false end

	d[#d + 1] = Vector(pos)
	return true
end

local function holding_tool(ply)
	local w = ply:GetActiveWeapon()
	return IsValid(w) and w:GetClass() == "gmod_tool" and ply:GetInfo("gmod_toolmode") == "tif_tasking"
end

T.HoldingTool = holding_tool

local function view_of(ply)
	local out = { sel = ply.tifTaskSel or 0, draft = ply.tifTaskDraft or {}, squads = {} }

	for id, sq in pairs(TIF.Squad.List) do
		local L = sq.leader
		local list = members(sq)

		if IsValid(L) and not L:IsPlayer() and #list > 0 and #out.squads < 64 then
			local o = sq.order or {}
			local row = { id = id, lead = L:GetPos(), n = #list, fac = sq.faction or "", kind = o.kind or "free",
				auto = sq.tifAuto == true, task = sq.tifTask and sq.tifTask.kind or nil }

			if o.kind == "patrol" and o.route then
				row.route, row.ends, row.pace, row.i = o.route, o.ends or "loop", o.pace or "walk", o.i
			elseif o.kind == "hold" and o.pos then
				row.post, row.yaw = o.pos, o.yaw
			end

			for _, m in ipairs(list) do
				local gun = m.tifRVBPost
				if IsValid(gun) then
					row.gun, row.gunner, row.mounted = gun:GetPos(), m:GetPos(), m.tifRVB ~= nil
				end
			end

			out.squads[#out.squads + 1] = row
		end
	end

	return out
end

T.ViewOf = view_of

timer.Create("tif_task_view", T.VIEW_EVERY, 0, function()
	for _, ply in player.Iterator() do
		if holding_tool(ply) and T.CanUse(ply) then
			net.Start("tif_task_view")
			net.WriteTable(view_of(ply))
			net.Send(ply)
		end
	end
end)
