local TIF = TIF
local G = TIF.GOAP
local Move = TIF.Move
local SQ = TIF.Squad
local AW = TIF.AWARE
local Weapon = TIF.Weapon

local RDS = rtxlib.ds
local Unit = rtxlib.math.Unit
local math_max, math_min, math_rad, math_cos, math_sin = math.max, math.min, math.rad, math.cos, math.sin

G.KILLZONE_TTL = 35
G.KILLZONE_RADIUS = 220
G.KILLZONE_MAX = 16
G.ENTRENCH_TIME = 4.0
G.ENTRENCH_RADIUS = 160
G.AIM_AT_DOT = 0.94

local killzones = {}
local enemyMemory = setmetatable({}, { __mode = "k" })

local losOut = {}
local losTr = { mask = MASK_SOLID_BRUSHONLY, output = losOut }
local UP56 = Vector(0, 0, 56)

local function clear_los(a, b)
	losTr.start, losTr.endpos = a, b
	util.TraceLine(losTr)
	return not losOut.Hit
end

local UP40 = Vector(0, 0, 40)

function G.CanSuppress(npc, targetPos, seenAt, now)
	if not (IsValid(npc) and targetPos) then return false end

	local c = npc.tifPrimaryC
	if c and c.visible then return true end
	if seenAt and (now - seenAt) > 3.5 then return false end

	local start = npc:GetPos() + UP56
	local goal = targetPos + UP40
	losTr.start, losTr.endpos = start, goal
	util.TraceLine(losTr)
	if not losOut.Hit then return true end

	local hitPos = losOut.HitPos
	if hitPos then
		return hitPos:DistToSqr(start) > 180 * 180 and hitPos:DistToSqr(goal) < 150 * 150
	end

	return false
end

local function flat_dir(ax, ay, bx, by)
	local ux, uy, _, len = Unit(bx - ax, by - ay, 0)
	if len == 0 then return 1, 0, 0 end
	return ux, uy, len
end

function G.RecordKillzone(faction, pos, killerPos, now)
	if not faction or not pos then return end

	local ring = killzones[faction]
	if not ring then
		ring = RDS.Ring(G.KILLZONE_MAX)
		killzones[faction] = ring
	end

	ring:Push({
		pos = Vector(pos),
		killerPos = killerPos and Vector(killerPos) or nil,
		time = now or CurTime(),
		radius = G.KILLZONE_RADIUS,
	})
end

function G.KillzoneHeat(faction, pos, now)
	if not G.KillzonesEnabled() or not faction or not pos then return 0 end

	local ring = killzones[faction]
	if not ring then return 0 end

	now = now or CurTime()
	local ttl = G.KILLZONE_TTL
	local px, py, pz = pos.x, pos.y, pos.z
	local heat = 0

	for i = 1, ring:Count() do
		local kz = ring:At(i)
		local age = now - kz.time
		if age >= 0 and age < ttl then
			local dx, dy, dz = px - kz.pos.x, py - kz.pos.y, pz - kz.pos.z
			local r = kz.radius
			local d2 = dx * dx + dy * dy + dz * dz
			if d2 < r * r then
				local falloff = (1 - age / ttl) * (1 - math.sqrt(d2) / r)
				heat = heat + falloff
			end
		end
	end

	return heat
end

function G.InKillzone(faction, pos, now)
	local heat = G.KillzoneHeat(faction, pos, now)
	return heat >= 0.25, heat
end

function G.KillzonePenalty(faction, pos, now)
	local heat = G.KillzoneHeat(faction, pos, now)
	if heat <= 0 then return 0 end
	return -math_min(5.0, heat * 3.5)
end

function G.ClearKillzones()
	for _, ring in pairs(killzones) do
		ring:Clear()
	end
end

hook.Add("TIF_SoldierKilled", "tif_goap_killzones", function(victim, attacker)
	if not G.KillzonesEnabled() or not IsValid(victim) then return end

	local fac = TIF.FactionOf and TIF.FactionOf(victim)
	if not fac then return end

	local killerPos = IsValid(attacker) and attacker:GetPos() or nil
	G.RecordKillzone(fac, victim:GetPos(), killerPos, CurTime())
end)

-- A squadmate going down tells the squad where the enemy is and that he is covering that approach.
G.CASUALTY_WINDOW = 14
G.CASUALTY_NEAR = 900

hook.Add("TIF_SoldierKilled", "tif_goap_casualty", function(victim, attacker)
	if not G.SquadEnabled() or not IsValid(victim) then return end

	local sq = victim.tifDiedInSquad or victim.tifSquad
	if not sq then return end

	sq.goapCasualty = {
		time = CurTime(),
		pos = victim:GetPos(),
		killerPos = IsValid(attacker) and attacker:GetPos() or nil,
	}
end)

hook.Add("PostCleanupMap", "tif_goap_cleanup", function()
	G.ClearKillzones()
end)

local function is_enemy_reloading(ent)
	if not IsValid(ent) then return false end

	if ent.TIFSoldier then
		return Weapon and Weapon.Reloading and Weapon.Reloading(ent) or false
	end

	if ent.IsPlayer and ent:IsPlayer() and ent.GetActiveWeapon then
		local wep = ent:GetActiveWeapon()
		if IsValid(wep) then
			if wep.GetMaxClip1 and wep:GetMaxClip1() > 0 and wep.Clip1 and wep:Clip1() <= 0 then
				return true
			end

			if wep.GetActivity and wep:GetActivity() == ACT_VM_RELOAD then
				return true
			end
		end
	end

	return false
end

local function is_enemy_aiming_at(ent, npc)
	if not (IsValid(ent) and IsValid(npc)) then return false end

	local ePos = ent.EyePos and ent:EyePos() or (ent:GetPos() + UP56)
	local nPos = npc:GetPos() + UP56
	local ux, uy, uz, dist = Unit(nPos.x - ePos.x, nPos.y - ePos.y, nPos.z - ePos.z)
	if dist < 1 or dist > 1800 then return false end

	local fwd
	if ent.GetAimVector then
		fwd = ent:GetAimVector()
	elseif ent.EyeAngles then
		fwd = ent:EyeAngles():Forward()
	else
		fwd = ent:GetForward()
	end

	return fwd.x * ux + fwd.y * uy + fwd.z * uz >= G.AIM_AT_DOT
end

-- Enemy-in-cover detection from the baked cover octree (no traces).
-- A baked spot sits HUG units off a wall with normal pointing away from it; if the enemy stands at such a
-- spot and the viewer is on the wall side (normal faces away from viewer), the wall is between them.
G.TCOVER_RADIUS = 64
G.TCOVER_CACHE = 0.4
G.TCOVER_MIN_DIST = 120
G.ENTRENCH_COVER_TIME = 1.5

local tcoverCache = setmetatable({}, { __mode = "k" })
local tcoverScratch = {}

local function nearby_cover_spots(ent, now)
	local e = tcoverCache[ent]
	if e and now < e.t then return e.spots end

	e = e or { spots = {} }
	e.t = now + G.TCOVER_CACHE
	tcoverCache[ent] = e

	local spots = e.spots
	for i = #spots, 1, -1 do spots[i] = nil end

	local CM = TIF.CoverMap
	if not (CM and CM.Tree and CM.Query) then return spots end

	for i = #tcoverScratch, 1, -1 do tcoverScratch[i] = nil end
	local pos = ent:GetPos()
	local found = CM.Query(pos, G.TCOVER_RADIUS, tcoverScratch)
	local n = 0

	for i = 1, #found do
		local s = found[i]
		local dz = pos.z - s.pos.z
		-- Same floor, and on the open (normal) side of the wall rather than behind it
		if dz > -40 and dz < 40 and (pos.x - s.pos.x) * s.normal.x + (pos.y - s.pos.y) * s.normal.y > -24 then
			n = n + 1
			spots[n] = s
		end
	end

	return spots
end

-- Returns covered, high, spot, partial for ent as seen from viewerPos.
--   covered: a wall blocks the viewer (high wall, or low wall while ent is crouched/prone)
--   partial: low wall while ent is standing (legs hidden, head/chest exposed)
function G.TargetCover(ent, viewerPos, now, crouched)
	if not (IsValid(ent) and viewerPos) then return false, false, nil, false end

	local spots = nearby_cover_spots(ent, now or CurTime())
	if #spots == 0 then return false, false, nil, false end

	local pos = ent:GetPos()
	local dx, dy, len = flat_dir(pos.x, pos.y, viewerPos.x, viewerPos.y)
	if len < G.TCOVER_MIN_DIST then return false, false, nil, false end

	if crouched == nil then
		crouched = (ent.Crouching and ent:Crouching()) or (ent.IsProne and ent:IsProne())
			or (ent.GetTIFStance and ent:GetTIFStance() == 1) or false
	end

	local low
	for i = 1, #spots do
		local s = spots[i]
		-- Matches TIF.Cover.StillGood: protected while the threat is >= ~75deg off the open side
		if s.normal.x * dx + s.normal.y * dy <= -0.25 then
			if s.high then return true, true, s, false end
			low = low or s
		end
	end

	if low then
		if crouched then return true, false, low, false end
		return false, false, low, true
	end

	return false, false, nil, false
end

function G.ReadEnemy(ent, npc, c, now)
	local info = {
		inCover = false,
		coverHigh = false,
		partialCover = false,
		entrenched = false,
		reloading = false,
		lowHP = false,
		vulnerable = false,
		aimingAtMe = false,
		dwell = 0,
	}
	if not G.PlayerReadEnabled() or not IsValid(ent) then return info end

	local pos = c and c.pos or ent:GetPos()
	local mem = enemyMemory[ent]
	if not mem then
		mem = { anchor = Vector(pos), since = now, lastSeen = now }
		enemyMemory[ent] = mem
	elseif mem.anchor:DistToSqr(pos) > G.ENTRENCH_RADIUS * G.ENTRENCH_RADIUS then
		mem.anchor = Vector(pos)
		mem.since = now
	end

	if c and c.visible then
		mem.lastSeen = now
	end

	local dwell = now - mem.since
	info.dwell = dwell

	local hidden = c and not c.visible and (now - math_max(c.seenAt or 0, c.heardAt or 0)) < 12
	local crouched = ent.Crouching and ent:Crouching() or (ent.GetTIFStance and ent:GetTIFStance() == 1) or false

	-- Real cover from the octree (relative to this soldier) beats the dwell-time guess
	local covered, coverHigh, _, partial = false, false, nil, false
	if IsValid(npc) then
		covered, coverHigh, _, partial = G.TargetCover(ent, npc:GetPos(), now, crouched)
	end
	info.inCover, info.coverHigh, info.partialCover = covered, coverHigh, partial

	-- A target we can plainly see with no wall in the way is just standing there: shoot it,
	-- don't treat it as dug in (that sent squads into grenade/flank routines against an open target).
	local exposedInOpen = c and c.visible and not covered and not partial
	info.entrenched = not exposedInOpen and ((covered and dwell >= G.ENTRENCH_COVER_TIME)
		or (partial and dwell >= G.ENTRENCH_COVER_TIME * 2)
		or (dwell >= G.ENTRENCH_TIME and (hidden or crouched or dwell >= G.ENTRENCH_TIME * 1.75)))

	info.reloading = is_enemy_reloading(ent)
	local hp, maxHp = ent:Health(), ent.GetMaxHealth and ent:GetMaxHealth() or 100
	info.lowHP = maxHp > 0 and hp > 0 and (hp / maxHp) < 0.45
	info.vulnerable = info.reloading or info.lowHP

	if c and c.visible then
		info.aimingAtMe = is_enemy_aiming_at(ent, npc)
	end

	return info
end

local FLANK_ANGLES = { 60, -60, 90, -90, 115, -115 }
local FLANK_DISTS = { 420, 620 }
local RETREAT_ANGLES = { 0, 35, -35, 70, -70, 105, -105 }

function G.FindRetreatPoint(from, threat, dist, faction, now)
	local ux, uy, curDist = flat_dir(threat.x, threat.y, from.x, from.y)
	local baseYaw = curDist > 1 and math.deg(math.atan2(uy, ux)) or 0
	local snapFn = Move and Move.Snap
	local bestPos, bestScore
	local startEye = from + UP56

	for _, step in ipairs({ dist or 500, (dist or 500) * 0.6 }) do
		for i = 1, #RETREAT_ANGLES do
			local ang = math_rad(baseYaw + RETREAT_ANGLES[i])
			local raw = Vector(from.x + math_cos(ang) * step, from.y + math_sin(ang) * step, from.z)
			local cand = snapFn and snapFn(raw) or raw

			if cand and cand:DistToSqr(from) > 90 * 90 then
				local gain = cand:Distance(threat) - curDist
				if gain > 30 then
					local open = clear_los(startEye, cand + UP56)
					local s = gain - (open and 0 or 200) - math.abs(RETREAT_ANGLES[i]) * 0.8
						+ G.KillzonePenalty(faction, cand, now) * 60
					if not bestScore or s > bestScore then
						bestPos, bestScore = cand, s
					end
				end
			end
		end

		if bestPos then return bestPos end
	end

	return nil
end

function G.FindFlankPoint(from, threat, threatEnt, faction, now)
	local dx, dy, dist = flat_dir(threat.x, threat.y, from.x, from.y)
	if dist < 120 then return nil end

	local baseYaw = math.deg(math.atan2(dy, dx))
	local threatEye = threat + UP56
	local threatFwd
	if IsValid(threatEnt) then
		threatFwd = threatEnt.GetAimVector and threatEnt:GetAimVector() or threatEnt:GetForward()
	end

	local bestPos, bestScore
	local snapFn = Move and Move.Snap

	for ai = 1, #FLANK_ANGLES do
		local ang = math_rad(baseYaw + FLANK_ANGLES[ai])
		local cx, cy = math_cos(ang), math_sin(ang)

		for di = 1, #FLANK_DISTS do
			local r = FLANK_DISTS[di]
			local raw = Vector(threat.x + cx * r, threat.y + cy * r, threat.z)
			local cand = snapFn and snapFn(raw) or raw

			if cand and cand:DistToSqr(threat) > 240 * 240 and cand:DistToSqr(from) > 180 * 180 then
				local s = 0
				local travel = from:Distance(cand)
				s = s - travel / 450

				local mid = Vector((from.x + cand.x) * 0.5, (from.y + cand.y) * 0.5, (from.z + cand.z) * 0.5 + 48)
				if not clear_los(mid, threatEye) then
					s = s + 3.5
				else
					s = s - 2.5
				end

				if clear_los(cand + UP56, threatEye) then
					s = s + 2.5
				else
					s = s - 0.5
				end

				if threatFwd then
					local fx, fy = flat_dir(threat.x, threat.y, cand.x, cand.y)
					local dot = fx * threatFwd.x + fy * threatFwd.y
					s = s + (1 - dot) * 1.2
				end

				-- Octree: a flank point only helps if the enemy's wall doesn't also cover that angle
				if IsValid(threatEnt) then
					local covered, _, _, partial = G.TargetCover(threatEnt, cand, now)
					if covered then
						s = s - 3.0
					elseif not partial then
						s = s + 1.5
					end
				end

				s = s + G.KillzonePenalty(faction, cand, now)

				if not bestScore or s > bestScore then
					bestPos, bestScore = cand, s
				end
			end
		end
	end

	if bestScore and bestScore > -1.5 then
		return bestPos, bestScore
	end

	return nil
end

local ALWAYS_BASE = { support = true, marksman = true, leader = true }
local ALWAYS_FLANK = { assault = true, breacher = true }

local function centroid(members)
	local c = Vector()
	for i = 1, #members do
		c:Add(members[i]:GetPos())
	end
	return c / math_max(1, #members)
end

local function squad_threat(sq, now)
	local best, bestT, bestEnt
	for ent, k in pairs(sq.knowledge or {}) do
		if TIF.IsLiveCombatant(ent) and (not bestT or k.time > bestT) then
			best, bestT, bestEnt = k, k.time, ent
		end
	end
	return best, bestEnt
end

G.DIRECTIVE_HOLD = 2.0
local STICKY_ORDERS = { suppress = true, push = true }

local function set_directive(board, npc, order, goal, reason)
	local now = CurTime()
	local prev = board.directives[npc]

	-- Within the same tactic, don't flip a soldier between suppress/push every think
	-- (CanSuppress flickers with visibility); each flip forces a replan and a direction change.
	if prev and prev.order ~= order and prev.tactic == board.tactic and STICKY_ORDERS[prev.order] and STICKY_ORDERS[order]
		and now - (prev.since or 0) < G.DIRECTIVE_HOLD then
		return
	end

	local since = (prev and prev.order == order) and prev.since or now
	board.directives[npc] = { order = order, goal = goal, reason = reason, tactic = board.tactic, since = since }

	local role = (order == "flank" or order == "push" or order == "fallback") and "maneuver" or (order == "suppress" and "base" or nil)
	npc.tifRole = role
	npc.tifCoverCenter = goal

	if npc.SetNW2String then
		local r = role or ""
		if npc:GetNW2String("tif_role", "") ~= r then
			npc:SetNW2String("tif_role", r)
		end
	end

	if npc.SetNW2Vector then
		local g = goal or vector_origin
		if npc:GetNW2Vector("tif_mgoal", vector_origin):DistToSqr(g) > 16 then
			npc:SetNW2Vector("tif_mgoal", g)
		end
	end
end

function G.DirectiveOf(npc)
	local sq = npc.tifSquad
	local board = sq and sq.goap
	return board and board.directives and board.directives[npc] or nil
end

function G.PlanSquad(sq, now)
	local members = SQ.Members(sq)
	local board = sq.goap
	if not board then
		board = { directives = {}, lastFlank = 0, lastWithdraw = 0, lastFlush = 0, lastPush = 0 }
		sq.goap = board
	end

	local searching, fresh = {}, nil
	for i = 1, #members do
		local m = members[i]
		if m.tifAware == AW.SEARCHING and m.tifSearch then
			searching[#searching + 1] = m
			if not m.tifSearch.assigned then
				fresh = m.tifSearch
			end
		end
	end

	if fresh and TIF.Search then
		TIF.Search.Plan(sq, searching, fresh.pos, fresh.dir, now)
	end

	if sq.cqb or (TIF.Mounted and TIF.Mounted.Busy(sq)) then return end

	local active = {}
	for i = 1, #members do
		local m = members[i]
		if m.tifAware == AW.ENGAGED or m.tifAware == AW.ALERTED then
			active[#active + 1] = m
		end
	end

	local k, threatEnt = squad_threat(sq, now)
	if #active == 0 or not k then
		for i = 1, #members do
			set_directive(board, members[i], "none", nil, nil)
		end
		sq.tactic = nil
		board.tactic = nil
		return
	end

	sq.lastContact = now
	sq.peakSize = math_max(sq.peakSize or 0, #members)

	local threat = k.pos
	local from = centroid(active)
	local dist = from:Distance(threat)
	local orderKind = sq.order and sq.order.kind or "free"
	local playerLed = IsValid(sq.leader) and sq.leader:IsPlayer()
	local enemyInfo = G.ReadEnemy(threatEnt, active[1], { pos = threat, visible = (now - (k.time or 0)) < 1.5, seenAt = k.time or 0, heardAt = k.time or 0 }, now)

	board.threatEnt = threatEnt
	board.threatPos = threat
	board.enemyInfo = enemyInfo

	local avgSupp, inKZ = 0, 0
	for i = 1, #active do
		avgSupp = avgSupp + (active[i].tifSupp or 0)
		if G.InKillzone(sq.faction, active[i]:GetPos(), now) then
			inKZ = inKZ + 1
		end
	end
	avgSupp = avgSupp / #active

	-- 1. Tactical withdraw when badly attrited, pinned in killzone, or morale crumbling
	if not playerLed and not sq.static and now > board.lastWithdraw then
		local lostHalf = sq.peakSize >= 3 and #members <= sq.peakSize * 0.5
		local moraleLow = TIF.Morale and TIF.Morale.Enabled() and TIF.Morale.SquadAverage(sq) < 0.32
		if (lostHalf and avgSupp > 0.55) or (inKZ >= math.ceil(#active * 0.5) and avgSupp > 0.65) or moraleLow then
			local rally = G.FindRetreatPoint(from, threat, 650, sq.faction, now)
			if not rally then
				local ux, uy = flat_dir(threat.x, threat.y, from.x, from.y)
				local rawBack = Vector(from.x + ux * 650, from.y + uy * 650, from.z)
				rally = Move.Snap and (Move.Snap(rawBack) or Move.Snap(Vector(from.x + ux * 380, from.y + uy * 380, from.z))) or rawBack
			end

			if rally then
				board.tactic = "withdraw"
				board.rally = rally
				board.untilT = now + 12
				board.lastWithdraw = now + 45
				sq.tactic = { kind = "withdraw", goal = rally, started = now }
				TIF.Say(active[1], "retreat", 0.9)
			end
		end
	end

	if board.tactic == "withdraw" and now < (board.untilT or 0) and board.rally then
		local arrived = 0
		for i = 1, #active do
			if active[i]:GetPos():DistToSqr(board.rally) < 220 * 220 then
				arrived = arrived + 1
			end
		end

		if arrived < math.ceil(#active * 0.6) then
			for i = 1, #active do
				if i == 1 and #active >= 2 and (active[i].tifSupp or 0) < 0.7 then
					set_directive(board, active[i], "suppress", nil, "rear guard")
				else
					set_directive(board, active[i], "fallback", board.rally, "withdraw")
				end
			end
			return
		end

		board.tactic = nil
	end

	-- Static guard / explicit hold / player-led: let individual GOAP optimize cover & suppression locally
	if sq.static or orderKind == "hold" or playerLed then
		sq.tactic = { kind = "hold" }
		board.tactic = "hold"
		for i = 1, #active do
			set_directive(board, active[i], "none", nil, "hold")
		end
		return
	end

	-- 1b. Answer a casualty: someone just died going in, so the enemy's position is known and he is watching
	-- that approach. Grenade first if anyone can throw, then everyone goes in together; no cooldowns apply.
	local cas = sq.goapCasualty
	if cas and now - cas.time > G.CASUALTY_WINDOW then
		sq.goapCasualty, cas = nil, nil
	end

	if cas and not cas.stage then
		local near = cas.pos:DistToSqr(threat) < G.CASUALTY_NEAR * G.CASUALTY_NEAR
			or (cas.killerPos and cas.killerPos:DistToSqr(threat) < 500 * 500)

		if not near then
			cas.stage = "done"
		else
			local GRN = TIF.GrenadeMW
			local grenadier

			for i = 1, #active do
				local m = active[i]
				local d = m:GetPos():Distance(threat)
				local ready
				if GRN and GRN.Ready then ready = GRN.Ready(m, now) else ready = (m.tifGrenades or 0) > 0 end
				if ready and d >= (GRN and GRN.SafeMin and GRN.SafeMin() or 220) and d <= 850 and (m.tifSupp or 0) < 0.8 then
					grenadier = m
					break
				end
			end

			if grenadier then
				cas.stage = "flush"
				board.tactic, board.flusher, board.flusherGrenades = "flush", grenadier, grenadier.tifGrenades or 0
				board.started, board.untilT, board.lastFlush = now, now + 4.5, now + 16
				board.holdForFlush = true
				sq.tactic = { kind = "flush", started = now }
				TIF.Say(grenadier, "grenade", 0.95)
			else
				cas.stage = "push"
				board.tactic, board.untilT, board.lastPush = "push", now + 8, now + 11
				sq.tactic = { kind = "push", started = now }
				TIF.Say(active[1], "advance", 0.95)
			end
		end
	end

	-- 2. Exploit vulnerability: enemy reloading or low HP within push range
	if enemyInfo.vulnerable and dist < 950 and avgSupp < 0.5 and now > board.lastPush then
		board.tactic = "push"
		board.untilT = now + 6
		board.lastPush = now + 11
		sq.tactic = { kind = "push", started = now }
		TIF.Say(active[1], "advance", 0.8)
	end

	if board.tactic == "push" and now < (board.untilT or 0) then
		local overwatchGiven = false
		for i = 1, #active do
			local m = active[i]
			if not overwatchGiven and ALWAYS_BASE[m.tifArchId] and #active >= 3 and G.CanSuppress(m, threat, k.time, now) then
				overwatchGiven = true
				set_directive(board, m, "suppress", nil, "cover push")
			else
				set_directive(board, m, "push", threat, "exploit opening")
			end
		end
		return
	end

	-- 3. Flush entrenched enemy with grenade + pinning fire
	if enemyInfo.entrenched and dist >= 220 and dist <= 900 and now > board.lastFlush then
		local grenadier
		for i = 1, #active do
			local m = active[i]
			local d = m:GetPos():Distance(threat)
			local GRN = TIF.GrenadeMW
			local ready
			if GRN and GRN.Ready then ready = GRN.Ready(m, now) else ready = (m.tifGrenades or 0) > 0 end
			if ready and d >= (GRN and GRN.SafeMin and GRN.SafeMin() or 220) and d <= 850 and (m.tifSupp or 0) < 0.7 then
				grenadier = m
				break
			end
		end

		if grenadier then
			board.tactic = "flush"
			board.flusher = grenadier
			board.flusherGrenades = grenadier.tifGrenades or 0
			board.started = now
			board.untilT = now + 3.5
			board.lastFlush = now + 16
			sq.tactic = { kind = "flush", started = now }
			TIF.Say(grenadier, "grenade", 0.85)
		end
	end

	if board.tactic == "flush" and now < (board.untilT or 0) and IsValid(board.flusher) and not board.flusher.tifDead then
		local thrown = (board.flusher.tifGrenades or 0) < (board.flusherGrenades or 0)
		local fcov = board.flusher.tifCov
		local throwing = board.flusher.tifThrow or (fcov and fcov.phase == "grenade")
		local stalled = (now - (board.started or now)) > 3.2 and not throwing
		if not thrown and not stalled then
			local suppCount = 0
			for i = 1, #active do
				local m = active[i]
				if m == board.flusher then
					set_directive(board, m, "flush", threat, "grenade flush")
				elseif suppCount < 2 and G.CanSuppress(m, threat, k.time, now) then
					suppCount = suppCount + 1
					set_directive(board, m, "suppress", nil, "pin for flush")
				elseif board.holdForFlush then
					-- Wait for the bang instead of walking into the same doorway
					set_directive(board, m, "none", nil, "wait for grenade")
				else
					set_directive(board, m, "push", threat, "press flush")
				end
			end
			return
		end

		board.tactic = nil
		board.holdForFlush = nil

		-- Casualty response, part two: follow the grenade in, all together
		if cas and cas.stage == "flush" then
			cas.stage = "push"
			board.tactic, board.untilT, board.lastPush = "push", now + 8, now + 11
			sq.tactic = { kind = "push", started = now }
			TIF.Say(active[1], "advance", 0.95)

			for i = 1, #active do
				set_directive(board, active[i], "push", threat, "follow the grenade")
			end
			return
		end
	end

	-- 4. Suppress-and-Flank handshake (requires >=2 fighters, entrenched or mid-long range, valid concealed flank point)
	if #active >= 2 and dist > 380 and (enemyInfo.entrenched or enemyInfo.dwell >= 3.0) and now > board.lastFlank then
		local baseCount, flankers = 0, {}
		local base = {}

		for i = 1, #active do
			local m = active[i]
			if ALWAYS_BASE[m.tifArchId] then
				base[#base + 1] = m
			elseif ALWAYS_FLANK[m.tifArchId] then
				flankers[#flankers + 1] = m
			elseif #base <= #flankers then
				base[#base + 1] = m
			else
				flankers[#flankers + 1] = m
			end
		end

		if #base == 0 then
			base[1] = table.remove(flankers, 1)
		elseif #flankers == 0 then
			flankers[1] = table.remove(base, #base)
		end

		-- Verify base-of-fire actually has fighters ready to pin (ammo + not totally suppressed)
		for i = 1, #base do
			local w = base[i].tifWep
			if (not w or w.ammo > 0) and (base[i].tifSupp or 0) < 0.85 then
				baseCount = baseCount + 1
			end
		end

		if baseCount > 0 and #flankers > 0 then
			local flankPos = G.FindFlankPoint(from, threat, threatEnt, sq.faction, now)
			if flankPos then
				board.tactic = "flank"
				board.flankPos = flankPos
				board.base = base
				board.flankers = flankers
				board.started = now
				board.untilT = now + 8
				board.lastFlank = now + 15
				sq.tactic = { kind = "flank", goal = flankPos, started = now }
				TIF.Say(base[1], "suppressing", 0.7)
				TIF.Say(flankers[1], "moving", 0.85)
			end
		end
	end

	if board.tactic == "flank" and now < (board.untilT or 0) and board.flankPos then
		local arrived, aliveFlankers, activeFlankers = 0, 0, 0
		local isFlanker = {}
		for i = 1, #(board.flankers or {}) do
			local m = board.flankers[i]
			if IsValid(m) and not m.tifDead then
				isFlanker[m] = true
				aliveFlankers = aliveFlankers + 1
				if m:GetPos():DistToSqr(board.flankPos) < 220 * 220 then
					arrived = arrived + 1
				end
				local act = m.tifGoap and m.tifGoap.action
				if not act or act.name == "FlankManeuver" or (Move.Moving and Move.Moving(m)) then
					activeFlankers = activeFlankers + 1
				end
			end
		end

		local flankStalled = (now - (board.started or now)) > 2.5 and activeFlankers == 0
		if aliveFlankers > 0 and arrived < math.ceil(aliveFlankers * 0.5) and not flankStalled then
			for i = 1, #active do
				local m = active[i]
				if isFlanker[m] then
					set_directive(board, m, "flank", board.flankPos, "concealed flank")
				elseif G.CanSuppress(m, threat, k.time, now) then
					set_directive(board, m, "suppress", nil, "base of fire")
				else
					set_directive(board, m, "push", threat, "close angle")
				end
			end
			return
		end

		board.tactic = nil
	end

	-- 4b. Break indoor / close-quarters stalemate: if enemy hides around a corner and we aren't flanking/flushing, push up!
	local lostTime = now - (k.time or 0)
	if dist < 900 and (enemyInfo.entrenched or lostTime >= 3.0) and avgSupp < 0.55 and now > board.lastPush then
		board.tactic = "push"
		board.untilT = now + 6
		board.lastPush = now + 11
		sq.tactic = { kind = "push", started = now }
		TIF.Say(active[1], "advance", 0.8)

		local overwatchGiven = false
		for i = 1, #active do
			local m = active[i]
			if not overwatchGiven and ALWAYS_BASE[m.tifArchId] and #active >= 3 and G.CanSuppress(m, threat, k.time, now) then
				overwatchGiven = true
				set_directive(board, m, "suppress", nil, "cover push")
			else
				set_directive(board, m, "push", threat, "break stalemate")
			end
		end
		return
	end

	-- 5. Default coordinated engage / bounding advance
	local obj = orderKind == "advance" and sq.order.pos or nil
	if obj and from:DistToSqr(obj) < 350 * 350 then
		obj = nil
	end

	if #active >= 2 and (dist > 850 or obj) then
		local step = math_min(420, dist * 0.4)
		local ux, uy = flat_dir(from.x, from.y, (obj or threat).x, (obj or threat).y)
		local midGoal = Move.Snap and Move.Snap(Vector(from.x + ux * step, from.y + uy * step, from.z)) or (obj or threat)
		sq.tactic = { kind = "bound", goal = midGoal, started = now }
		board.tactic = "bound"

		local flip = (math.floor(now / 5) % 2) == 0
		for i = 1, #active do
			local m = active[i]
			local mover = (i % 2 == 0) == flip
			if mover or not G.CanSuppress(m, threat, k.time, now) then
				set_directive(board, m, "push", midGoal, "bounding")
			else
				set_directive(board, m, "suppress", nil, "overwatch")
			end
		end
		return
	end

	sq.tactic = { kind = "engage", started = now }
	board.tactic = "engage"
	for i = 1, #active do
		set_directive(board, active[i], "none", nil, "engage")
	end
end
