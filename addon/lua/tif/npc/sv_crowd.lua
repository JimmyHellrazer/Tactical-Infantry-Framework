local TIF = TIF
TIF.Crowd = TIF.Crowd or {}
TIF.Civ = TIF.Civ or {}
local Crowd = TIF.Crowd
TIF.Prof = TIF.Prof or {}
local Prof = TIF.Prof
local RSPATIAL = rtxlib.spatial

local cvCrowd = GetConVar("tif_crowd")

function Crowd.On()
	return cvCrowd:GetBool()
end

Crowd.LOOK = 80
Crowd.LANE = 26
Crowd.SCAN_T = 0.2
Crowd.SIDE = 36
Crowd.WEIGHT = 1.5
Crowd.FOLLOW = 25
Crowd.OVERLAP = 22
Crowd.APART = 28
Crowd.GHOST_AFTER = 0.5
Crowd.GHOST_MIN = 0.6
Crowd.GHOST_GROUP = COLLISION_GROUP_NPC_SCRIPTED
Crowd.UNSTACK_AFTER = 1.0
Crowd.UNSTACK_GAP = 2.0

local function prof_begin(name)
	if Prof then
		Prof.Begin(name)
	end
end

local function prof_end()
	if Prof then
		Prof.End()
	end
end

local bodyList, bodyPool, lastScanTime = {}, {}, -1
local bodyHash = RSPATIAL.Hash(128)
local queryBuf = {}

local function clear_query(n)
	for i = 1, n do
		queryBuf[i] = nil
	end
end

local bodyCount = 0

Crowd.WISH_MIN = 60
Crowd.WISH_SPEED = 150

local function player_wish(ply)
	local f = (ply:KeyDown(IN_FORWARD) and 1 or 0) - (ply:KeyDown(IN_BACK) and 1 or 0)
	local s = (ply:KeyDown(IN_MOVERIGHT) and 1 or 0) - (ply:KeyDown(IN_MOVELEFT) and 1 or 0)
	if f == 0 and s == 0 then return nil end

	local yaw = math.rad(ply:EyeAngles().y)
	local fx, fy = math.cos(yaw), math.sin(yaw)
	local x, y = fx * f + fy * s, fy * f - fx * s
	local len = math.sqrt(x * x + y * y)
	return x / len, y / len
end

local function add_body(ent, isTif)
	bodyCount = bodyCount + 1
	local body = bodyPool[bodyCount]

	if not body then
		body = { vel = Vector() }
		bodyPool[bodyCount] = body
	end

	local vel = (ent.loco and ent.loco:GetVelocity()) or ent:GetVelocity()
	local pos = ent:GetPos()
	body.idx = bodyCount
	body.e = ent
	body.pos = pos
	body.vel.x, body.vel.y, body.vel.z = vel.x, vel.y, 0

	if ent:IsPlayer() and vel:Length2DSqr() < Crowd.WISH_MIN * Crowd.WISH_MIN then
		local wx, wy = player_wish(ent)
		if wx then
			body.vel.x, body.vel.y = wx * Crowd.WISH_SPEED, wy * Crowd.WISH_SPEED
		end
	end
	body.tif = isTif
	bodyList[bodyCount] = body
	bodyHash:Insert(body, pos.x, pos.y, pos.z)
end

function Crowd.Stalled(w, pos, want, now)
	local moved = (pos - w.pos):Length2D()
	local expect = want * (now - w.t)
	w.t, w.pos = now, pos
	return want >= 30 and moved < math.max(6, expect * 0.25)
end

function Crowd.Bodies(now)
	if now - lastScanTime < 0.1 then return bodyList end

	lastScanTime = now
	bodyHash:Clear()
	bodyCount = 0

	local soldiers = TIF.Soldiers
	if soldiers then
		for i = 1, #soldiers do
			local soldier = soldiers[i]
			if IsValid(soldier) and not soldier.tifDead and not soldier.tifVeh and not soldier.tifRVB then
				add_body(soldier, true)
			end
		end
	end

	for civ in pairs(TIF.Civ.Set()) do
		if IsValid(civ) and not civ.gone and not civ.dead then
			add_body(civ, true)
		end
	end

	local players = player.GetAll()
	for i = 1, #players do
		local ply = players[i]
		if ply:Alive() and ply:GetMoveType() ~= MOVETYPE_NOCLIP then
			add_body(ply, false)
		end
	end

	local npcs = TIF.NPCs
	if npcs then
		for i = 1, #npcs do
			local npc = npcs[i]
			if IsValid(npc) and npc:Health() > 0 then
				add_body(npc, false)
			end
		end
	end

	for i = #bodyList, bodyCount + 1, -1 do
		bodyList[i] = nil
	end

	return bodyList
end

function Crowd.Invalidate()
	lastScanTime = -1
end

local SIDE_MIN, SIDE_MAX = Vector(-12, -12, 8), Vector(12, 12, 56)
local sideOut = {}
local sideHull = { mins = SIDE_MIN, maxs = SIDE_MAX, mask = MASK_NPCSOLID, output = sideOut }
local function side_clear_frac(ent, from, to)
	sideHull.start, sideHull.endpos, sideHull.filter = from, to, ent
	return util.TraceHull(sideHull).Fraction
end

function Crowd.SidePoint(ent, forward, dist, preferredSign)
	local origin = ent:GetPos()
	local right = Vector(forward.y, -forward.x, 0)
	local firstSign = preferredSign or (math.random() < 0.5 and 1 or -1)
	local bestPos, bestFrac

	for attempt = 1, 2 do
		local sign = attempt == 1 and firstSign or -firstSign
		local target = origin + right * (sign * dist) + forward * 10
		local frac = side_clear_frac(ent, origin, target)
		if frac > 0.9 then return target end

		if not bestFrac or frac > bestFrac then
			bestPos, bestFrac = origin + (target - origin) * frac, frac
		end
	end

	return (bestFrac and bestFrac > 0.4) and bestPos or nil
end

Crowd.CHOKE_HALF = 46
Crowd.CHOKE_LOOK = { 40, 80, 120 }
Crowd.CHOKE_NEAR = 90
Crowd.CHOKE_INSIDE = 30
Crowd.CHOKE_QUERY = 260
Crowd.YIELD_MAX = 2.5
Crowd.YIELD_REST = 2

local CHOKE_UP = Vector(0, 0, 36)
local chokeA, chokeB, chokeC = Vector(), Vector(), Vector()

local function wall_at(center, rx, ry, sign, ent)
	chokeB:SetUnpacked(center.x + rx * Crowd.CHOKE_HALF * sign, center.y + ry * Crowd.CHOKE_HALF * sign, center.z)
	return TIF.TraceWorld(center, chokeB, ent, MASK_NPCSOLID_BRUSHONLY).Hit
end

local function choke_ahead(ent, origin, forward)
	local rx, ry = forward.y, -forward.x
	for i = 1, #Crowd.CHOKE_LOOK do
		local d = Crowd.CHOKE_LOOK[i]
		chokeA:SetUnpacked(origin.x + forward.x * d, origin.y + forward.y * d, origin.z + CHOKE_UP.z)
		if wall_at(chokeA, rx, ry, 1, ent) and wall_at(chokeA, rx, ry, -1, ent) then
			chokeC:SetUnpacked(chokeA.x, chokeA.y, origin.z)
			return chokeC, d
		end
	end
end

local function goes_first(body, ent, point, myDist)
	if not body.tif or body.e == ent or body.e.tifCQB then return false end

	local dx, dy = point.x - body.pos.x, point.y - body.pos.y
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist > Crowd.CHOKE_NEAR or math.abs(body.pos.z - point.z) > 60 then return false end
	if dist < Crowd.CHOKE_INSIDE then return true end
	if body.vel.x * dx + body.vel.y * dy < 10 then return false end
	if math.abs(dist - myDist) < 8 then return body.e:EntIndex() < ent:EntIndex() end

	return dist < myDist
end

Crowd.PLAYER_NEAR = 130
Crowd.BACK_OFF = 80
Crowd.BACK_SIDE = 44
Crowd.BACK_T = 1.5

local function player_wants(body, ent, point)
	local ply = body.e
	if body.tif or not ply:IsPlayer() or TIF.Relation(ent, ply) == TIF.REL_HOSTILE then return false end

	local dx, dy = point.x - body.pos.x, point.y - body.pos.y
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist > Crowd.PLAYER_NEAR or math.abs(body.pos.z - point.z) > 60 then return false end

	return dist < Crowd.CHOKE_INSIDE or body.vel.x * dx + body.vel.y * dy > 10
end

local function back_off(ent, origin, forward, body, now)
	local m = ent.tifMove
	if not m or m.detour then return end

	local rx, ry = forward.y, -forward.x
	local lateral = (body.pos.x - origin.x) * rx + (body.pos.y - origin.y) * ry
	local sign = lateral >= 0 and -1 or 1
	local raw = Vector(origin.x - forward.x * Crowd.BACK_OFF + rx * Crowd.BACK_SIDE * sign,
		origin.y - forward.y * Crowd.BACK_OFF + ry * Crowd.BACK_SIDE * sign, origin.z)
	local pos = TIF.Move.Snap(raw)
	if not pos or math.abs(pos.z - origin.z) > 40 then return end
	if TIF.TraceWorld(origin + CHOKE_UP, pos + CHOKE_UP, ent, MASK_NPCSOLID_BRUSHONLY).Hit then return end

	m.detour = { pos = pos, untilT = now + Crowd.BACK_T }
end

local function yield_to_player(ent, origin, forward, point, hitCount, now)
	for i = 1, hitCount do
		local body = queryBuf[i]
		if player_wants(body, ent, point) then
			back_off(ent, origin, forward, body, now)
			return true
		end
	end

	return false
end

local function must_yield(ent, state, origin, forward, hitCount, now)
	if hitCount < 2 or ent.tifCQB then return false end

	local point, dist = choke_ahead(ent, origin, forward)
	if not point then return false end
	if yield_to_player(ent, origin, forward, point, hitCount, now) then return true end
	if dist <= Crowd.CHOKE_INSIDE or now < (state.noYieldUntil or 0) then return false end

	for i = 1, hitCount do
		if goes_first(queryBuf[i], ent, point, dist) then
			state.yieldT0 = state.yieldT0 or now
			if now - state.yieldT0 > Crowd.YIELD_MAX then
				state.yieldT0, state.noYieldUntil = nil, now + Crowd.YIELD_REST
				return false
			end

			return true
		end
	end

	state.yieldT0 = nil
	return false
end

function Crowd.Steer(ent, forward, wantSpeed, goal, now)
	if not cvCrowd:GetBool() or not forward then return wantSpeed, nil end

	local state = ent.tifCrowd
	if not state then
		state = {}
		ent.tifCrowd = state
	end

	if now >= (state.nextT or 0) then
		state.nextT = now + Crowd.SCAN_T
		prof_begin("crowd")
		state.cap, state.sgn = nil, nil
		local origin = ent:GetPos()
		local rightX, rightY = forward.y, -forward.x
		local goalDist = math.huge

		if goal then
			local gx, gy = goal.x - origin.x, goal.y - origin.y
			goalDist = math.sqrt(gx * gx + gy * gy)
		end

		local blocker, blockerAhead, blockerLat
		local scanRadius = Crowd.LOOK + 30
		local scanRadiusSqr = scanRadius * scanRadius
		Crowd.Bodies(now)
		local _, hitCount = bodyHash:Query(origin.x, origin.y, origin.z, Crowd.CHOKE_QUERY, queryBuf)

		for i = 1, hitCount do
			local body = queryBuf[i]
			if body.e ~= ent then
				local dx, dy = body.pos.x - origin.x, body.pos.y - origin.y
				if dx * dx + dy * dy < scanRadiusSqr and math.abs(body.pos.z - origin.z) < 60 then
					local ahead = dx * forward.x + dy * forward.y
					local lateral = dx * rightX + dy * rightY
					if ahead > 4 and ahead < Crowd.LOOK and math.abs(lateral) < Crowd.LANE and ahead < goalDist + 10
						and (not blockerAhead or ahead < blockerAhead) then
						blocker, blockerAhead, blockerLat = body, ahead, lateral
					end
				end
			end
		end

		state.hold = must_yield(ent, state, origin, forward, hitCount, now)
		clear_query(hitCount)

		if blocker then
			local alongSpeed = blocker.vel.x * forward.x + blocker.vel.y * forward.y
			if alongSpeed > Crowd.FOLLOW then
				if blockerAhead < 60 and alongSpeed < wantSpeed then
					state.cap = math.max(alongSpeed, 30)
				end
			else
				local sign = blockerLat > 6 and -1 or 1
				local sideSpot = Crowd.SidePoint(ent, forward, Crowd.SIDE, sign)

				if sideSpot then
					state.sgn = ((sideSpot.x - origin.x) * rightX + (sideSpot.y - origin.y) * rightY) >= 0 and 1 or -1
					state.fwd = Vector(forward)
				elseif blockerAhead < 40 then
					state.cap = math.min(wantSpeed, 30)
				end

				if alongSpeed < -Crowd.FOLLOW and blockerAhead < 40 then
					state.cap = math.min(state.cap or wantSpeed, wantSpeed * 0.6)
				end
			end
		end

		prof_end()
	end

	if state.hold then return 0, nil end

	local speed = state.cap and math.min(wantSpeed, state.cap) or wantSpeed
	if state.sgn then
		local dir = state.fwd or forward
		local steerTarget = ent:GetPos() + dir * 40 + Vector(dir.y, -dir.x, 0) * (state.sgn * Crowd.SIDE)
		return speed, steerTarget
	end

	return speed, nil
end

local function in_root_clip(ent)
	local act = ent.tifAct
	return act and (act.root or act.to) and not act.finished
end

local function can_ghost(ent)
	if ent.tifVeh or ent.tifRVB or ent.tifBoarding or ent.tifLeaving or ent.tifDead then
		return false
	end

	local group = ent:GetCollisionGroup()
	return group == COLLISION_GROUP_NPC or group == COLLISION_GROUP_NONE or group == Crowd.GHOST_GROUP
end

local function enable_ghost(ent, now)
	if ent.tifCrowdGhost then
		ent.tifCrowdGhost.t = now
		return
	end

	if not can_ghost(ent) then return end

	ent.tifCrowdGhost = { old = ent:GetCollisionGroup(), t = now }

	if ent.tifCrowdGhost.old ~= Crowd.GHOST_GROUP then
		ent:SetCollisionGroup(Crowd.GHOST_GROUP)
	end
end

local function disable_ghost(ent)
	local ghostData = ent.tifCrowdGhost
	ent.tifCrowdGhost = nil

	if ghostData and IsValid(ent) and ent:GetCollisionGroup() == Crowd.GHOST_GROUP and ghostData.old ~= Crowd.GHOST_GROUP then
		ent:SetCollisionGroup(ghostData.old)
	end
end

Crowd.Unghost = disable_ghost

function Crowd.GhostPair(entA, entB, secs, now)
	if not cvCrowd:GetBool() or not (IsValid(entA) and IsValid(entB)) then
		return false
	end

	if not (can_ghost(entA) and can_ghost(entB)) then return false end

	enable_ghost(entA, now)
	enable_ghost(entB, now)
	local holdUntil = now + secs - Crowd.GHOST_MIN

	if entA.tifCrowdGhost then
		entA.tifCrowdGhost.t = math.max(entA.tifCrowdGhost.t, holdUntil)
	end

	if entB.tifCrowdGhost then
		entB.tifCrowdGhost.t = math.max(entB.tifCrowdGhost.t, holdUntil)
	end

	return entA.tifCrowdGhost ~= nil and entB.tifCrowdGhost ~= nil
end

Crowd.WAY_DIST, Crowd.WAY_T, Crowd.WAY_SPEED, Crowd.WAY_AGAIN = 40, 1.2, 70, 4
Crowd.Way = Crowd.Way or {}

Crowd.WAY_AHEAD, Crowd.WAY_AHEAD_T, Crowd.WAY_AHEAD_SPEED, Crowd.WAY_URGENT_AGAIN = 120, 2.2, 120, 0.8
local WAY_UP = Vector(0, 0, 40)

local function ahead_point(blocker, forward)
	local from = blocker:GetPos()
	local pos = TIF.Move.Snap(from + forward * Crowd.WAY_AHEAD)
	if not pos or math.abs(pos.z - from.z) > 48 then return nil end
	if TIF.TraceWorld(from + WAY_UP, pos + WAY_UP, blocker, MASK_NPCSOLID_BRUSHONLY).Hit then return nil end

	return pos
end

function Crowd.MakeWay(blocker, mover, forward, now, urgent)
	if not cvCrowd:GetBool() or not (IsValid(blocker) and blocker.TIFSoldier and blocker.tifMove and blocker.loco and IsValid(mover)) then
		return false
	end

	if blocker.tifMove.goal or blocker.tifAct or blocker.tifCov or blocker.tifProne or blocker.tifVeh or blocker.tifRVB or blocker.tifShield
		or blocker.tifMelee or blocker.tifBipod or blocker.tifDowned or blocker.tifDead or (blocker.tifCQB and blocker.tifCQB.wait) then
			return false
		end

	if now < (blocker.tifWayNext or 0) then return false end

	local right = Vector(forward.y, -forward.x, 0)
	local lateral = (blocker:GetPos() - mover:GetPos()):Dot(right)
	local sidePos = Crowd.SidePoint(blocker, forward, Crowd.WAY_DIST, lateral >= 0 and 1 or -1)
	local aheadPos = not sidePos and urgent and ahead_point(blocker, forward)
	if not (sidePos or aheadPos) then return false end

	blocker.tifWayNext = now + (urgent and Crowd.WAY_URGENT_AGAIN or Crowd.WAY_AGAIN)
	Crowd.Way[blocker] = { pos = sidePos or aheadPos, untilT = now + (sidePos and Crowd.WAY_T or Crowd.WAY_AHEAD_T),
		speed = sidePos and Crowd.WAY_SPEED or Crowd.WAY_AHEAD_SPEED }
	return true
end

hook.Add("Tick", "tif_crowd_way", function()
	if next(Crowd.Way) == nil then return end

	local now = CurTime()
	for soldier, way in pairs(Crowd.Way) do
		if not IsValid(soldier) or soldier.tifDead or soldier.tifMove.goal or soldier.tifAct
			or now > way.untilT or soldier:GetPos():DistToSqr(way.pos) < 100 then
			Crowd.Way[soldier] = nil
		else
			soldier.loco:SetDesiredSpeed(way.speed or Crowd.WAY_SPEED)
			soldier.loco:Approach(way.pos, 1)
		end
	end
end)

local function is_idle_soldier(ent)
	if not (ent.TIFSoldier and not ent.tifDead) then return false end

	if not TIF.IsFree(ent) then return false end

	if ent.tifMove and ent.tifMove.goal then return false end

	return ent.loco and ent.loco:GetVelocity():Length2DSqr() < 225
end

Crowd.IdleSoldier = is_idle_soldier

local SHIFT_ALLOW = { tifAct = true }

local function can_shift(ent)
	if not (ent.TIFSoldier and not ent.tifDead) then return false end

	if not TIF.IsFree(ent, SHIFT_ALLOW) or in_root_clip(ent) then return false end

	if ent.tifMove and ent.tifMove.goal then return false end

	return ent.loco and ent.loco:GetVelocity():Length2DSqr() < 225
end

Crowd.CanShift = can_shift

local function is_unstacking(ent)
	return ent.tifMove and ent.tifMove.goal and ent.tifMove.tag == "unstack"
end

function Crowd.Unstack(ent, now)
	if now < (ent.tifNextUnstack or 0) then return false end

	ent.tifNextUnstack = now + Crowd.UNSTACK_GAP
	local move = TIF.Move
	if not (move and move.Spread and move.SetGoal) then return false end

	local origin = ent:GetPos()
	local spot = move.Spread(ent, origin)
	if not spot or spot:DistToSqr(origin) < 400 then return false end
	if not move.SetGoal(ent, spot, "walk", "unstack") then return false end

	if ent.tifPost and ent.tifPost:DistToSqr(origin) < 10000 then
		ent.tifPost = spot
	end

	return true
end

local tifBodies, nearEntities = {}, {}
local function pick_mover(a, b)
	local idleA, idleB = is_idle_soldier(a), is_idle_soldier(b)
	if idleA and idleB then return a:EntIndex() > b:EntIndex() and a or b end
	if idleA or idleB then return idleA and a or b end

	local shiftA, shiftB = can_shift(a), can_shift(b)
	if shiftA and shiftB then return a:EntIndex() > b:EntIndex() and a or b end

	return (shiftA and a) or (shiftB and b) or nil
end

function Crowd.Tick(now)
	local enabled = cvCrowd:GetBool()
	prof_begin("crowd")
	local bodies = Crowd.Bodies(now)
	local tifCount = 0

	for i = 1, #bodies do
		local body = bodies[i]
		if body.tif and IsValid(body.e) then
			tifCount = tifCount + 1
			tifBodies[tifCount] = body
		end
	end

	for i = #tifBodies, tifCount + 1, -1 do
		tifBodies[i] = nil
	end

	for k in pairs(nearEntities) do
		nearEntities[k] = nil
	end

	if enabled then
		local apart = Crowd.APART
		for i = 1, tifCount do
			local bodyA = tifBodies[i]
			local ap = bodyA.pos
			local overlaps = bodyA.e.tifCrowdOv
			local _, hitCount = bodyHash:QueryBox(ap.x - apart, ap.y - apart, ap.z - 60, ap.x + apart, ap.y + apart, ap.z + 60, queryBuf)
			local seenOv

			for j = 1, hitCount do
				local bodyB = queryBuf[j]
				if bodyB.tif and bodyB.idx > bodyA.idx then
					local dx = math.abs(ap.x - bodyB.pos.x)
					local dy = math.abs(ap.y - bodyB.pos.y)
					local dz = math.abs(ap.z - bodyB.pos.z)

					if dx < apart and dy < apart and dz < 60 then
						nearEntities[bodyA.e], nearEntities[bodyB.e] = true, true

						if dx < Crowd.OVERLAP and dy < Crowd.OVERLAP then
							if not overlaps then
								overlaps = {}
								bodyA.e.tifCrowdOv = overlaps
							end

							seenOv = seenOv or {}
							seenOv[bodyB.e] = true
							overlaps[bodyB.e] = overlaps[bodyB.e] or now

							if now - overlaps[bodyB.e] >= Crowd.GHOST_AFTER or in_root_clip(bodyA.e) or in_root_clip(bodyB.e) then
								enable_ghost(bodyA.e, now)
								enable_ghost(bodyB.e, now)
							end

							if now - overlaps[bodyB.e] >= Crowd.UNSTACK_AFTER and not is_unstacking(bodyA.e) and not is_unstacking(bodyB.e) then
								local mover = pick_mover(bodyA.e, bodyB.e)
								if mover then
									Crowd.Unstack(mover, now)
								end
							end
						elseif overlaps then
							overlaps[bodyB.e] = nil
						end
					elseif overlaps then
						overlaps[bodyB.e] = nil
					end
				end
			end

			clear_query(hitCount)

			if overlaps then
				for other in pairs(overlaps) do
					if not (seenOv and seenOv[other]) then
						overlaps[other] = nil
					end
				end
			end
		end
	end

	for i = 1, tifCount do
		local ent = tifBodies[i].e
		if not nearEntities[ent] then
			ent.tifCrowdOv = nil
		end

		local ghostData = ent.tifCrowdGhost
		if ghostData and (not enabled or (not nearEntities[ent] and now - ghostData.t >= Crowd.GHOST_MIN)) then
			disable_ghost(ent)
		end
	end

	prof_end()
end

Crowd.PLAYER_WAY_SPEED = 60
Crowd.PLAYER_WAY_LOOK = 150
Crowd.PLAYER_WAY_LANE = 30

local function clear_for_player(ply, now)
	local vel = ply:GetVelocity()
	vel.z = 0
	if vel:LengthSqr() < Crowd.PLAYER_WAY_SPEED * Crowd.PLAYER_WAY_SPEED then
		local wx, wy = player_wish(ply)
		if not wx then return end

		vel.x, vel.y = wx, wy
	end

	vel:Normalize()
	local origin = ply:GetPos()
	local _, hitCount = bodyHash:Query(origin.x, origin.y, origin.z, Crowd.PLAYER_WAY_LOOK + 20, queryBuf)

	for i = 1, hitCount do
		local body = queryBuf[i]
		local e = body.e
		if e.TIFSoldier and math.abs(body.pos.z - origin.z) < 60 then
			local dx, dy = body.pos.x - origin.x, body.pos.y - origin.y
			local ahead = dx * vel.x + dy * vel.y
			local lateral = math.abs(dx * vel.y - dy * vel.x)
			if ahead > 0 and ahead < Crowd.PLAYER_WAY_LOOK and lateral < Crowd.PLAYER_WAY_LANE
				and TIF.Relation(e, ply) ~= TIF.REL_HOSTILE then
				Crowd.MakeWay(e, ply, vel, now, true)
			end
		end
	end

	clear_query(hitCount)
end

function Crowd.PlayersThrough(now)
	if not cvCrowd:GetBool() then return end

	Crowd.Bodies(now)
	for _, ply in player.Iterator() do
		if ply:Alive() and ply:GetMoveType() ~= MOVETYPE_NOCLIP then
			clear_for_player(ply, now)
		end
	end
end

timer.Create("tif_crowd_players", 0.2, 0, function()
	if TIF.AIDisabled and TIF.AIDisabled() then return end

	local ok, err = pcall(Crowd.PlayersThrough, CurTime())
	if not ok then
		TIF.Error("crowd players: ", tostring(err))
	end
end)

timer.Create("tif_crowd_tick", 0.25, 0, function()
	if TIF.AIDisabled and TIF.AIDisabled() then return end

	local ok, err = pcall(Crowd.Tick, CurTime())
	if not ok and TIF.Error then
		TIF.Error("crowd: ", tostring(err))
	end
end)

cvars.AddChangeCallback("tif_crowd", function(_, _, new)
	if new ~= "0" then return end

	for _, ent in ipairs(ents.GetAll()) do
		if ent.tifCrowdGhost then
			disable_ghost(ent)
		end
	end
end, "tif_crowd")
