local TIF = TIF
TIF.Move = TIF.Move or {}
local Move = TIF.Move
TIF.Squad = TIF.Squad or {}
local SQ = TIF.Squad

TIF.Follow = TIF.Follow or {}
local F = TIF.Follow

F.UPDATE = 0.15
F.SPACING = 95
F.REGROUP_SPACING = 60
F.FILE_SPACING = 80
F.FILE_STAGGER = 26
F.REPLANT_DIST = 70
F.REPLANT_YAW = 30
F.HEADING_SPEED = 45
F.HEADING_BLEND = 0.4
F.HEADING_MAX_OFF_VIEW = 100
F.MOVING_SPEED = 60
F.LEAD_TIME = 0.5
F.ARRIVE = 45
F.ARRIVE_MOVING = 30
F.START = 90
F.CATCHUP = 220
F.FAR = 520
F.SLOT_MAX_DZ = 72
F.SLOT_MAX_SNAP = 80
F.WATCH_SIDE = 55
F.PERSONAL = 55
F.PERSONAL_STILL = 28
F.SIDESTEP = 75
F.IDLE_AFTER = 8
F.REGROUP_TIMEOUT = 8
F.REGROUP_NEAR = 120
F.PULL_DIST = 1100
F.PULL_RELEASE = 500
F.PULL_CLOSE_FIGHT = 450
F.SEARCH_PULL_DIST = 500
F.SEARCH_PULL_TIME = 6
F.TELEPORT_DIST = 2200
F.TELEPORT_STUCK_DIST = 700
F.TELEPORT_STUCK_TIME = 8
F.TELEPORT_BACK = { 260, 340, 420 }
F.TELEPORT_EVERY = 5
F.TELEPORT_MAX_DZ = 200
F.SIGHT_RANGE = 4000
F.SIGHT_DOT = 0.25

local cvTeleport = CreateConVar("tif_follow_teleport", "1", FCVAR_ARCHIVE,
	"Followers left far behind or stuck rejoin their leader where no player can see it")

local UP8, UP40, UP60 = Vector(0, 0, 8), Vector(0, 0, 40), Vector(0, 0, 60)
local slotHull = { mins = Vector(-10, -10, 10), maxs = Vector(10, 10, 56), mask = MASK_NPCSOLID_BRUSHONLY }
local bodyHull = { mins = Vector(-13, -13, 4), maxs = Vector(13, 13, 70), mask = MASK_NPCSOLID }
local sightLine = { mask = MASK_SOLID_BRUSHONLY }

local function leader_ok(L)
	if not IsValid(L) then return false end
	if L:IsPlayer() then return L:Alive() end

	return L.TIFSoldier == true and not L.tifDead
end

local function leader_pos(L)
	if L:IsPlayer() and L:InVehicle() then
		local veh = L:GetVehicle()
		if IsValid(veh) then return veh:GetPos() end
	end

	return L:GetPos()
end

local function leader_vel(L)
	if L:IsPlayer() and L:InVehicle() then
		local veh = L:GetVehicle()
		if IsValid(veh) then return veh:GetVelocity() end
	end

	return L:GetVelocity()
end

function F.Active(sq)
	if not sq then return false end

	local kind = sq.order.kind
	return (kind == "follow" or kind == "regroup") and IsValid(sq.leader)
end

function F.Follows(npc)
	local sq = npc.tifSquad
	return F.Active(sq) and sq.leader ~= npc
end

local function followers(sq)
	local out = {}
	local members, leader = sq.members, sq.leader

	for i = 1, #members do
		local m = members[i]
		if m ~= leader and IsValid(m) and not m.tifDead and not m.tifDowned and not m.tifVeh and not m.tifSurrendered then
			out[#out + 1] = m
		end
	end

	return out
end

local function dist2d(a, b)
	local dx, dy = a.x - b.x, a.y - b.y
	return math.sqrt(dx * dx + dy * dy)
end

local function update_heading(f, L, vel, speed)
	if speed < F.HEADING_SPEED then return end

	local yaw = math.deg(math.atan2(vel.y, vel.x))
	if L:IsPlayer() and math.abs(math.AngleDifference(yaw, L:EyeAngles().y)) > F.HEADING_MAX_OFF_VIEW then
		return
	end

	f.heading = math.NormalizeAngle(f.heading + math.AngleDifference(yaw, f.heading) * F.HEADING_BLEND)
end

local function valid_slot(want, anchor)
	local p = Move.Snap(want)
	if not p then return nil end
	if math.abs(p.z - anchor.z) > F.SLOT_MAX_DZ then return nil end
	if dist2d(p, want) > F.SLOT_MAX_SNAP then return nil end

	slotHull.start, slotHull.endpos = anchor + UP8, p + UP8
	if util.TraceHull(slotHull).Hit then return nil end

	return p
end

local function file_slot(sq, L, anchor, n, side, fx, fy)
	local q, dir = SQ.TrailPoint(sq, L, n * F.FILE_SPACING)

	if q then
		dir.z = 0
		local len = dir:Length()

		if len > 1 then
			local staggered = Move.Snap(q + Vector(-dir.y / len, dir.x / len, 0) * (F.FILE_STAGGER * side))
			if staggered and dist2d(staggered, q) < F.FILE_STAGGER * 2 then return staggered end
		end

		local p = Move.Snap(q)
		if p then return p end
	end

	return Move.Snap(anchor - Vector(fx, fy, 0) * (n * F.FILE_SPACING)) or anchor
end

local function plant(sq, f, L, now)
	local list = followers(sq)
	local anchor = f.lpos
	local r = math.rad(f.heading)
	local c, s = math.cos(r), math.sin(r)
	local spacing = sq.order.kind == "regroup" and F.REGROUP_SPACING or F.SPACING
	local slots = {}
	local filed = 0

	for i = 1, #list do
		local m = list[i]
		local off = SQ.SlotOffset(sq.formation, i, spacing)
		local side = i % 2 == 1 and 1 or -1
		local pos = valid_slot(anchor + Vector(off.x * c - off.y * s, off.x * s + off.y * c, 0), anchor)

		if not pos then
			filed = filed + 1
			pos = file_slot(sq, L, anchor, filed, side, c, s)
		end

		local watch = (i == #list and #list > 1) and f.heading + 180 or f.heading + side * F.WATCH_SIDE
		slots[m] = { pos = pos, yaw = watch, i = i }
	end

	f.slots, f.count = slots, #list
	f.anchor, f.plantYaw, f.plantAt = anchor, f.heading, now
	f.formation, f.kind = sq.formation, sq.order.kind
end

local function finish_regroup(sq, f, now)
	local o = sq.order
	if o.kind ~= "regroup" then return end

	local done = now - (o.time or now) > F.REGROUP_TIMEOUT
	if not done then
		done = true
		for m, slot in pairs(f.slots) do
			if IsValid(m) and m:GetPos():DistToSqr(slot.pos) > F.REGROUP_NEAR * F.REGROUP_NEAR then
				done = false
				break
			end
		end
	end

	if done then
		sq.order = { kind = "follow", time = now }
		SQ.Publish(sq)
	end
end

function F.Update(sq, now)
	local L = sq.leader
	local f = sq.follow

	if not f or f.leader ~= L then
		f = { leader = L, heading = L:IsPlayer() and L:EyeAngles().y or L:GetAngles().y, t = -1, slots = {}, count = 0, stillSince = now }
		sq.follow = f
	end

	if now - f.t < F.UPDATE then return f end

	f.t = now
	f.alive = leader_ok(L)
	if not f.alive then return f end

	local pos, vel = leader_pos(L), leader_vel(L)
	vel.z = 0
	local speed = vel:Length()
	f.lpos, f.vel, f.speed = pos, vel, speed

	if speed > F.MOVING_SPEED then
		f.stillSince = nil
	else
		f.stillSince = f.stillSince or now
	end

	SQ.TrailRecord(sq, L)
	update_heading(f, L, vel, speed)

	local list = followers(sq)
	local replant = not f.anchor or f.kind ~= sq.order.kind or f.formation ~= sq.formation or f.count ~= #list
		or f.anchor:DistToSqr(pos) > F.REPLANT_DIST * F.REPLANT_DIST
		or math.abs(math.AngleDifference(f.heading, f.plantYaw)) > F.REPLANT_YAW

	if not replant then
		for i = 1, #list do
			if not f.slots[list[i]] then
				replant = true
				break
			end
		end
	end

	if replant then
		plant(sq, f, L, now)
	end

	finish_regroup(sq, f, now)
	return f
end

local function speed_of(npc, gear)
	local sp = npc.tifSpeeds
	return sp and sp[gear] or ({ walk = 68, tactical = 90, run = 186, sprint = 278 })[gear]
end

local function gear_for(npc, leaderSpeed, d)
	local slow = npc.tifMode == TIF.Anim.MODE_AIM and "tactical" or "walk"
	local gears = { slow, "run", "sprint" }
	local pick = 3

	for i = 1, 3 do
		if speed_of(npc, gears[i]) >= leaderSpeed * 0.95 then
			pick = i
			break
		end
	end

	if d > F.FAR then
		pick = 3
	elseif d > F.CATCHUP then
		pick = math.min(3, pick + 1)
	end

	return gears[pick]
end

local function hidden_from(ply, pos)
	if not ply:Alive() then return true end

	local eye = ply:EyePos()
	local to = pos + UP40 - eye
	local dist = to:Length()
	if dist > F.SIGHT_RANGE then return true end
	if dist < 1 then return false end
	if ply:GetAimVector():Dot(to * (1 / dist)) < F.SIGHT_DOT then return true end

	sightLine.start, sightLine.endpos = eye, pos + UP40
	return util.TraceLine(sightLine).Hit
end

local function unseen(pos)
	for _, ply in player.Iterator() do
		if not hidden_from(ply, pos) then return false end
	end

	return true
end

local function try_teleport(npc, sq, f, slot, me, now)
	if not cvTeleport:GetBool() or now < (npc.tifNextFollowTp or 0) then return false end

	local dl = me:Distance(f.lpos)
	local stuck = npc.tifFollowFailAt and now - npc.tifFollowFailAt > F.TELEPORT_STUCK_TIME and dl > F.TELEPORT_STUCK_DIST
	if dl < F.TELEPORT_DIST and not stuck then return false end

	npc.tifNextFollowTp = now + F.TELEPORT_EVERY
	if npc.tifAct or npc.tifCov or npc.tifProne or not unseen(me) then return false end

	for _, back in ipairs(F.TELEPORT_BACK) do
		local q = SQ.TrailPoint(sq, sq.leader, back + slot.i * 30)
		local p = q and Move.Snap(q)

		if p and math.abs(p.z - f.lpos.z) < F.TELEPORT_MAX_DZ and unseen(p) then
			bodyHull.start, bodyHull.endpos, bodyHull.filter = p, p, npc

			if not util.TraceHull(bodyHull).Hit then
				Move.Stop(npc)
				npc:SetPos(p)
				npc.tifFollowFailAt = nil
				npc.tifAction = "rejoining leader"

				if TIF.Event then
					TIF.Event("follow", "soldier ", npc:EntIndex(), " rejoined its leader from ", math.floor(dl), " units away")
				end

				return true
			end
		end
	end

	return false
end

local function make_way(f, me)
	local tx, ty = me.x - f.lpos.x, me.y - f.lpos.y
	local dist = math.sqrt(tx * tx + ty * ty)
	if dist > F.PERSONAL then return nil end

	if f.speed > 30 then
		if dist > 1 and (f.vel.x * tx + f.vel.y * ty) / (f.speed * dist) < 0.3 then return nil end
	elseif dist > F.PERSONAL_STILL then
		return nil
	end

	local r = math.rad(f.heading)
	local lx, ly = -math.sin(r), math.cos(r)
	local sign = (tx * lx + ty * ly) >= 0 and 1 or -1
	return Move.Snap(me + Vector(lx, ly, 0) * (sign * F.SIDESTEP))
end

function F.Think(npc, now, opts)
	if not F.Follows(npc) then return false end

	local sq = npc.tifSquad
	local f = F.Update(sq, now)
	npc.tifFire.want = false

	if not f.alive then
		Move.Stop(npc)
		npc.tifFace = nil
		npc.tifAction = "waiting for leader"
		return true, true
	end

	local slot = f.slots[npc]
	if not slot then return false end

	local me = npc:GetPos()
	if try_teleport(npc, sq, f, slot, me, now) then return true, false end

	local leaderMoving = f.speed > F.MOVING_SPEED
	local target = slot.pos

	if leaderMoving then
		target = Move.Snap(slot.pos + f.vel * F.LEAD_TIME) or slot.pos
	end

	local d = dist2d(me, target)
	local arrive = leaderMoving and F.ARRIVE_MOVING or F.ARRIVE
	local go = d > F.START or (d > arrive and (leaderMoving or Move.Moving(npc)))
	local gear

	if not go then
		local aside = make_way(f, me)
		if aside then
			target, go, gear = aside, true, "run"
		end
	end

	if go then
		if npc.tifActivity and TIF.PassiveMW and TIF.PassiveMW.PutAway then
			TIF.PassiveMW.PutAway(npc, now, true)
		end

		gear = (opts and opts.hurry and "sprint") or gear or gear_for(npc, f.speed, d)
		npc.tifFace = opts and opts.face or nil
		npc.tifFormationLook = nil
		npc.tifAction = sq.order.kind == "regroup" and "regrouping" or "following"

		if Move.SetGoal(npc, target, gear, "formation") then
			npc.tifFollowFailAt = nil
		else
			npc.tifFollowFailAt = npc.tifFollowFailAt or now
			local q = SQ.TrailPoint(sq, sq.leader, slot.i * F.FILE_SPACING)
			local p = q and Move.Snap(q)

			if p then
				Move.SetGoal(npc, p, gear, "formation")
			end
		end

		return true, false
	end

	Move.Stop(npc)
	npc.tifFollowFailAt = nil
	npc.tifAction = "in formation"

	if opts and opts.face then
		npc.tifFace = opts.face
	else
		npc.tifFormationLook = npc.tifFormationLook or math.Rand(-25, 25)
		local r = math.rad(slot.yaw + npc.tifFormationLook)
		npc.tifFace = me + Vector(math.cos(r), math.sin(r), 0) * 300 + UP60
	end

	return true, f.stillSince ~= nil and now - f.stillSince > F.IDLE_AFTER
end

function F.Pull(npc, c, st, now)
	if not F.Follows(npc) then
		npc.tifFollowPull = nil
		return false
	end

	local L = npc.tifSquad.leader
	if not leader_ok(L) then return false end

	local AW = TIF.AWARE
	local me = npc:GetPos()
	local dl2 = me:DistToSqr(leader_pos(L))

	if st == AW.SEARCHING then
		local s = npc.tifSearch
		return dl2 > F.SEARCH_PULL_DIST * F.SEARCH_PULL_DIST or (s ~= nil and now - s.start > F.SEARCH_PULL_TIME)
	end

	if st ~= AW.ENGAGED and st ~= AW.ALERTED then
		npc.tifFollowPull = nil
		return false
	end

	if npc.tifFollowPull then
		if dl2 < F.PULL_RELEASE * F.PULL_RELEASE then
			npc.tifFollowPull = nil
			return false
		end

		return true
	end

	local closeFight = c and c.visible and me:DistToSqr(c.pos) < F.PULL_CLOSE_FIGHT * F.PULL_CLOSE_FIGHT
	if dl2 > F.PULL_DIST * F.PULL_DIST and not closeFight then
		npc.tifFollowPull = true
		return true
	end

	return false
end
