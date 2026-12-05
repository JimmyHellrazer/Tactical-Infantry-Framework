local TIF = TIF
TIF.GOAP = TIF.GOAP or {}
local G = TIF.GOAP
TIF.Move = TIF.Move or {}
local Move = TIF.Move
TIF.Squad = TIF.Squad or {}
local SQ = TIF.Squad
local AW = TIF.AWARE
TIF.Weapon = TIF.Weapon or {}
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

G.CASUALTY_WINDOW = 14
G.CASUALTY_NEAR = 900
G.FUNNEL_WINDOW = 30
G.FUNNEL_DEATHS = 2
G.FUNNEL_NEAR = 500
G.FUNNEL_HOLD = 25
G.FLUSH_MAX = 1100

hook.Add("TIF_SoldierKilled", "tif_goap_casualty", function(victim, attacker)
	if not G.SquadEnabled() or not IsValid(victim) then return end

	local sq = victim.tifDiedInSquad or victim.tifSquad
	if not sq then return end

	local now = CurTime()
	local killerPos = IsValid(attacker) and attacker:GetPos() or nil
	sq.goapCasualty = { time = now, pos = victim:GetPos(), killerPos = killerPos }

	local deaths = sq.goapDeaths or {}
	for i = #deaths, 1, -1 do
		if now - deaths[i].time > G.FUNNEL_WINDOW then
			table.remove(deaths, i)
		end
	end

	deaths[#deaths + 1] = { time = now, killerPos = killerPos }
	sq.goapDeaths = deaths
end)

function G.Funnel(sq, threat, now)
	local n, near2 = 0, G.FUNNEL_NEAR * G.FUNNEL_NEAR
	for _, d in ipairs(sq.goapDeaths or {}) do
		if now - d.time < G.FUNNEL_WINDOW and (not d.killerPos or d.killerPos:DistToSqr(threat) < near2) then
			n = n + 1
		end
	end

	return n >= G.FUNNEL_DEATHS
end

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

G.AIM_AT_RANGE = 1800

local function is_enemy_aiming_at(ent, npc)
	if not (IsValid(ent) and IsValid(npc)) then return false end

	local ePos = ent.EyePos and ent:EyePos() or (ent:GetPos() + UP56)
	local nPos = npc:GetPos() + UP56
	local ux, uy, uz, dist = Unit(nPos.x - ePos.x, nPos.y - ePos.y, nPos.z - ePos.z)
	if dist < 1 or dist > G.AIM_AT_RANGE then return false end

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
		if dz > -40 and dz < 40 and (pos.x - s.pos.x) * s.normal.x + (pos.y - s.pos.y) * s.normal.y > -24 then
			n = n + 1
			spots[n] = s
		end
	end

	return spots
end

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

local RANGED_CAPS = bit.bor(CAP_WEAPON_RANGE_ATTACK1, CAP_WEAPON_RANGE_ATTACK2, CAP_INNATE_RANGE_ATTACK1, CAP_INNATE_RANGE_ATTACK2)
G.MELEE_RECHECK = 5

function G.MeleeOnly(ent, now)
	if not IsValid(ent) or ent:IsPlayer() or ent.TIFSoldier then return false end
	if ent.tifMeleeAt and now < ent.tifMeleeAt then return ent.tifMeleeOnly end

	local armed = ent.GetActiveWeapon and IsValid(ent:GetActiveWeapon())
	local melee = false
	if ent:IsNPC() then
		melee = not armed and bit.band(ent:CapabilitiesGet(), RANGED_CAPS) == 0
	elseif ent:IsNextBot() then
		melee = not armed
	end

	ent.tifMeleeOnly, ent.tifMeleeAt = melee, now + G.MELEE_RECHECK
	return melee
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
		melee = G.MeleeOnly(ent, now),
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

	local covered, coverHigh, _, partial = false, false, nil, false
	if IsValid(npc) then
		covered, coverHigh, _, partial = G.TargetCover(ent, npc:GetPos(), now, crouched)
	end
	info.inCover, info.coverHigh, info.partialCover = covered, coverHigh, partial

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

G.APPROACH_R = 650
G.APPROACH_MIN = 140
G.APPROACH_HOLD = 4
G.APPROACH_MAX_AREAS = 40

local function approach_candidates(target)
	local out = {}
	for i, area in ipairs(navmesh.Find(target, G.APPROACH_R, 120, 120)) do
		if i > G.APPROACH_MAX_AREAS then break end

		out[#out + 1] = area:GetClosestPointOnArea(target)
		out[#out + 1] = area:GetCenter()
	end

	return out
end

function G.ApproachPoint(npc, target, now)
	local a = npc.tifApproach
	if a and now < a.untilT and a.target:DistToSqr(target) < 120 * 120 and not Move.Taken(npc, a.pos) then
		return a.pos
	end

	local me, eye = npc:GetPos(), target + UP40
	local best, bestScore

	for _, p in ipairs(approach_candidates(target)) do
		local d = p:Distance(target)
		if d >= G.APPROACH_MIN and not Move.Taken(npc, p) and not G.Recalls(npc, "approach", p, 150, now)
			and clear_los(p + UP56, eye) then
			local score = me:Distance(p) + d * 0.5
			if not bestScore or score < bestScore then
				best, bestScore = p, score
			end
		end
	end

	npc.tifApproach = best and { pos = best, target = Vector(target), untilT = now + G.APPROACH_HOLD } or nil
	return best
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

function G.FindFlankPoint(from, threat, threatEnt, faction, now, memory)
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

			if cand and cand:DistToSqr(threat) > 240 * 240 and cand:DistToSqr(from) > 180 * 180
				and not G.Recalls(memory, "flank", cand, 250, now) then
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

local centroid = TIF.Centroid

local function squad_threat(sq, now)
	local best, bestT, bestEnt
	for ent, k in pairs(sq.knowledge or {}) do
		if TIF.IsLiveCombatant(ent) and (not bestT or k.time > bestT) then
			best, bestT, bestEnt = k, k.time, ent
		end
	end
	return best, bestEnt
end

G.DIRECTIVE_HOLD = 4.0
local STICKY_ORDERS = { suppress = true, push = true }

local function set_directive(board, npc, order, goal, reason)
	local now = CurTime()
	local prev = board.directives[npc]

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

local function pick_grenadier(active, threat, now, maxSupp)
	local GRN = TIF.GrenadeMW
	local lo, hi = GRN.SafeMin(), math_min(G.FLUSH_MAX, GRN.MAX)
	local best, bestD

	for i = 1, #active do
		local m = active[i]
		local d = m:GetPos():Distance(threat)
		if d >= lo and d <= hi and (m.tifSupp or 0) < maxSupp and GRN.Ready(m, now) and (not bestD or d < bestD) then
			best, bestD = m, d
		end
	end

	return best
end

local function clear_room(s)
	local sq, active, threat, now = s.sq, s.active, s.threat, s.now
	if #active < 2 or not (TIF.CQB and TIF.Building and TIF.Building.Indoor(threat)) then return false end
	if not TIF.CQB.Start(sq, threat, true) then return false end

	s.board.tactic = nil
	sq.tactic = { kind = "clear", started = now }
	SQ.Log(sq, "goap: enemy is holding a room, clearing it")
	TIF.Say(active[1], "advance", 0.9)
	return true
end

local function start_flush(s, grenadier, untilT)
	local sq, board, now = s.sq, s.board, s.now
	board.tactic, board.flusher, board.flusherGrenades = "flush", grenadier, grenadier.tifGrenades or 0
	board.started, board.untilT, board.lastFlush = now, now + untilT, now + 16
	sq.tactic = { kind = "flush", started = now }
	TIF.Exchange(grenadier, "cover_me", TIF.Squad.Buddy(grenadier), "suppressing", 0.9)
end

local function push_with_overwatch(board, active, threat, k, now, why)
		local overwatchGiven = false
		for i = 1, #active do
			local m = active[i]
			if not overwatchGiven and ALWAYS_BASE[m.tifArchId] and #active >= 3 and G.CanSuppress(m, threat, k.time, now) then
				overwatchGiven = true
				set_directive(board, m, "suppress", nil, "cover push")
			else
				set_directive(board, m, "push", threat, why)
			end
		end
end

local function plan_search(s)
	TIF.Search.PlanSquad(s.sq, s.members, s.now)
end

local function consider_withdraw(s)
	local sq, board, members, active, threat, from, playerLed, avgSupp, inKZ, now = s.sq, s.board, s.members, s.active, s.threat, s.from, s.playerLed, s.avgSupp, s.inKZ, s.now

	if not playerLed and not sq.static and now > board.lastWithdraw then
		local lostHalf = sq.peakSize >= 3 and #members <= sq.peakSize * 0.5
		local moraleLow = TIF.Morale and TIF.Morale.Enabled() and TIF.Morale.SquadAverage(sq) < 0.32
		local flushing = now < (board.funnelUntil or 0) or G.Funnel(sq, threat, now)
		local beaten = (lostHalf and avgSupp > 0.55) or (inKZ >= math.ceil(#active * 0.5) and avgSupp > 0.65)
		if (beaten and not flushing) or moraleLow then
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
end

local function run_withdraw(s)
	local board, active, now = s.board, s.active, s.now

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
			return true
		end

		board.tactic = nil
	end
end

local function run_hold(s)
	local sq, board, active, orderKind, playerLed = s.sq, s.board, s.active, s.orderKind, s.playerLed

	if sq.static or orderKind == "hold" or playerLed then
		sq.tactic = { kind = "hold" }
		board.tactic = "hold"
		for i = 1, #active do
			set_directive(board, active[i], "none", nil, "hold")
		end
		return true
	end
end

local function casualty_push(s)
	local sq, board, active, now = s.sq, s.board, s.active, s.now
	board.tactic, board.untilT, board.lastPush = "push", now + 8, now + 11
	sq.tactic = { kind = "push", started = now }
	TIF.Say(active[1], "advance", 0.95)
end

local function casualty_response(s)
	local sq, board, active, threat, cas, now = s.sq, s.board, s.active, s.threat, s.cas, s.now
	if not cas or cas.stage then return false end

	local near = cas.pos:DistToSqr(threat) < G.CASUALTY_NEAR * G.CASUALTY_NEAR
		or (cas.killerPos and cas.killerPos:DistToSqr(threat) < 500 * 500)

	if not near then
		cas.stage = "done"
		return false
	end

	cas.funnel = G.Funnel(sq, threat, now)
	if cas.funnel then
		board.funnelUntil = now + G.FUNNEL_HOLD
		SQ.Log(sq, "goap: lost men to the same position, flushing it")
	end

	local grenadier = pick_grenadier(active, threat, now, cas.funnel and 1.01 or 0.8)
	if grenadier then
		cas.stage = "flush"
		start_flush(s, grenadier, 4.5)
		board.holdForFlush = true
		return false
	end

	if clear_room(s) then
		cas.stage = "clear"
		return true
	end

	if cas.funnel then
		cas.stage = "flank"
		board.lastFlank = 0
		return false
	end

	cas.stage = "push"
	casualty_push(s)
	return false
end

local function consider_push(s)
	local sq, board, active, dist, enemyInfo, avgSupp, now = s.sq, s.board, s.active, s.dist, s.enemyInfo, s.avgSupp, s.now

	if enemyInfo.vulnerable and dist < 950 and avgSupp < 0.5 and now > board.lastPush then
		board.tactic = "push"
		board.untilT = now + 6
		board.lastPush = now + 11
		sq.tactic = { kind = "push", started = now }
		TIF.Say(active[1], "advance", 0.8)
	end
end

local function run_push(s)
	local board, active, k, threat, now = s.board, s.active, s.k, s.threat, s.now

	if board.tactic == "push" and now < (board.untilT or 0) then
		push_with_overwatch(board, active, threat, k, now, "exploit opening")
		return true
	end
end

local function consider_flush(s)
	local sq, board, active, threat, dist, enemyInfo, now = s.sq, s.board, s.active, s.threat, s.dist, s.enemyInfo, s.now

	if enemyInfo.entrenched and dist >= 220 and dist <= G.FLUSH_MAX and now > board.lastFlush then
		local grenadier = pick_grenadier(active, threat, now, 0.7)

		if grenadier then
			start_flush(s, grenadier, 3.5)
		end
	end
end

local function run_flush(s)
	local sq, board, active, k, threat, cas, now = s.sq, s.board, s.active, s.k, s.threat, s.cas, s.now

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
					set_directive(board, m, "none", nil, "wait for grenade")
				else
					set_directive(board, m, "push", threat, "press flush")
				end
			end
			return true
		end

		board.tactic = nil
		board.holdForFlush = nil

		if cas and cas.stage == "flush" then
			if clear_room(s) then
				cas.stage = "clear"
				return true
			end

			if cas.funnel then
				cas.stage = "flank"
				board.lastFlank = 0
				return false
			end

			cas.stage = "push"
			casualty_push(s)

			for i = 1, #active do
				set_directive(board, active[i], "push", threat, "follow the grenade")
			end
			return true
		end
	end
end

G.GETCOVER_TIME = 6
G.GETCOVER_COOLDOWN = 10
G.ADVANCE_MIN = 500
G.ADVANCE_TIME = 9
G.ADVANCE_COOLDOWN = 12

local function in_cover(m)
	local c = m.tifCov
	return c ~= nil and c.phase ~= "move"
end

local function needs_cover(m)
	return (m.tifSupp or 0) > 0.25 or (m.tifPrimaryC and m.tifPrimaryC.visible)
end

local function consider_get_cover(s)
	local sq, board, active, k, threat, now = s.sq, s.board, s.active, s.k, s.threat, s.now
	if board.tactic or now <= (board.lastGetCover or 0) or #active < 2 then return end

	local exposed, suppressor = {}, nil
	for i = 1, #active do
		local m = active[i]
		if in_cover(m) then
			if not suppressor and G.CanSuppress(m, threat, k.time, now) then
				suppressor = m
			end
		elseif needs_cover(m) then
			exposed[#exposed + 1] = m
		end
	end

	if not suppressor or #exposed == 0 then return end

	board.tactic, board.suppressor, board.coverers = "get_cover", suppressor, exposed
	board.untilT, board.lastGetCover = now + G.GETCOVER_TIME, now + G.GETCOVER_COOLDOWN
	sq.tactic = { kind = "get_cover", started = now }
	TIF.Exchange(exposed[1], "cover_me", suppressor, "suppressing", 0.8)
end

local function run_get_cover(s)
	local board, active, now = s.board, s.active, s.now
	if board.tactic ~= "get_cover" or now >= board.untilT or not IsValid(board.suppressor) then return false end

	local moving = {}
	for _, m in ipairs(board.coverers) do
		if IsValid(m) and not m.tifDead and not in_cover(m) then
			moving[m] = true
		end
	end

	if not next(moving) then
		board.tactic = nil
		return false
	end

	for i = 1, #active do
		local m = active[i]
		if m == board.suppressor then
			set_directive(board, m, "suppress", nil, "cover the move")
		elseif moving[m] then
			set_directive(board, m, "cover", nil, "get to cover")
		else
			set_directive(board, m, "none", nil, "hold cover")
		end
	end

	return true
end

local function by_far(threat)
	return function(a, b)
		return a:GetPos():DistToSqr(threat) > b:GetPos():DistToSqr(threat)
	end
end

local function consider_advance(s)
	local sq, board, active, k, threat, dist, avgSupp, now = s.sq, s.board, s.active, s.k, s.threat, s.dist, s.avgSupp, s.now
	if board.tactic or now <= (board.lastAdvance or 0) or dist < G.ADVANCE_MIN or avgSupp > 0.5 then return end

	local covered = {}
	for i = 1, #active do
		if in_cover(active[i]) then
			covered[#covered + 1] = active[i]
		end
	end

	if #covered < 2 then return end

	table.sort(covered, by_far(threat))
	local suppressor = table.remove(covered)
	if not G.CanSuppress(suppressor, threat, k.time, now) then return end

	local movers = {}
	for i = 1, math.ceil(#covered / 2) do
		movers[i] = covered[i]
		covered[i].tifAdvanceDone = nil
	end

	board.tactic, board.suppressor, board.movers = "advance", suppressor, movers
	board.untilT, board.lastAdvance = now + G.ADVANCE_TIME, now + G.ADVANCE_COOLDOWN
	sq.tactic = { kind = "advance_cover", started = now }
	TIF.Exchange(suppressor, "advance", movers[1], "moving", 0.8)
end

local function run_advance(s)
	local board, active, threat, now = s.board, s.active, s.threat, s.now
	if board.tactic ~= "advance" or now >= board.untilT or not IsValid(board.suppressor) then return false end

	local going = {}
	for _, m in ipairs(board.movers) do
		if IsValid(m) and not m.tifDead and not m.tifAdvanceDone then
			going[m] = true
		end
	end

	if not next(going) then
		board.tactic = nil
		return false
	end

	for i = 1, #active do
		local m = active[i]
		if m == board.suppressor then
			set_directive(board, m, "suppress", nil, "cover the advance")
		elseif going[m] then
			set_directive(board, m, "advance", threat, "advance to cover")
		else
			set_directive(board, m, "none", nil, "hold cover")
		end
	end

	return true
end

local function consider_flank(s)
	local sq, board, active, threatEnt, threat, from, dist, enemyInfo, now = s.sq, s.board, s.active, s.threatEnt, s.threat, s.from, s.dist, s.enemyInfo, s.now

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

		for i = 1, #base do
			local w = base[i].tifWep
			if (not w or w.ammo > 0) and (base[i].tifSupp or 0) < 0.85 then
				baseCount = baseCount + 1
			end
		end

		if baseCount > 0 and #flankers > 0 then
			local flankPos = G.FindFlankPoint(from, threat, threatEnt, sq.faction, now, board)
			if flankPos then
				board.tactic = "flank"
				board.flankPos = flankPos
				board.base = base
				board.flankers = flankers
				board.started = now
				board.untilT = now + 8
				board.lastFlank = now + 15
				sq.tactic = { kind = "flank", goal = flankPos, started = now }
				TIF.Exchange(base[1], "suppressing", flankers[1], "moving", 0.85)
			end
		end
	end
end

local function run_flank(s)
	local board, active, k, threat, now = s.board, s.active, s.k, s.threat, s.now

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
		if flankStalled then
			G.Remember(board, "flank", board.flankPos, 30, now)
		end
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
			return true
		end

		board.tactic = nil
	end
end

local function break_stalemate(s)
	local sq, board, active, k, threat, dist, enemyInfo, avgSupp, now = s.sq, s.board, s.active, s.k, s.threat, s.dist, s.enemyInfo, s.avgSupp, s.now

	local lostTime = now - (k.time or 0)
	if dist < 900 and (enemyInfo.entrenched or lostTime >= 3.0) and avgSupp < 0.55 and now > board.lastPush then
		board.tactic = "push"
		board.untilT = now + 6
		board.lastPush = now + 11
		sq.tactic = { kind = "push", started = now }
		TIF.Say(active[1], "advance", 0.8)

		push_with_overwatch(board, active, threat, k, now, "break stalemate")
		return true
	end
end

local function run_bound(s)
	local sq, board, active, k, threat, from, dist, orderKind, now = s.sq, s.board, s.active, s.k, s.threat, s.from, s.dist, s.orderKind, s.now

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
		return true
	end
end

local function run_engage(s)
	local sq, board, active, now = s.sq, s.board, s.active, s.now

	sq.tactic = { kind = "engage", started = now }
	board.tactic = "engage"
	for i = 1, #active do
		set_directive(board, active[i], "none", nil, "engage")
	end
end

local STAGES = {
	{ consider_get_cover, run_get_cover },
	{ consider_push, run_push, "push" },
	{ consider_flush, run_flush, "flush" },
	{ consider_flank, run_flank, "flank" },
	{ consider_advance, run_advance, "advance" },
}

local function tactic_allowed(s, name)
	if not name then return true end
	local who = IsValid(s.sq.leader) and s.sq.leader or s.active[1]
	return TIF.Difficulty.Roll(s.board, name, TIF.Difficulty.Get(who, "tactics") * TIF.Style.Tactic(name), s.now)
end

local function run_tactics(s)
	for i = 1, #STAGES do
		local stage = STAGES[i]
		if tactic_allowed(s, stage[3]) then
			stage[1](s)
			if stage[2](s) then return true end
		end
	end

	return (tactic_allowed(s, "stalemate") and break_stalemate(s)) or run_bound(s)
end

function G.PlanSquad(sq, now)
	local members = SQ.Members(sq)
	local board = sq.goap
	if not board then
		board = { directives = {}, lastFlank = 0, lastWithdraw = 0, lastFlush = 0, lastPush = 0 }
		sq.goap = board
	end

	local s = { sq = sq, board = board, members = members, now = now }
	plan_search(s)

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

	s.active, s.k, s.threatEnt, s.threat, s.from, s.dist = active, k, threatEnt, threat, from, dist
	s.orderKind, s.playerLed, s.enemyInfo, s.avgSupp, s.inKZ = orderKind, playerLed, enemyInfo, avgSupp, inKZ

	if tactic_allowed(s, "withdraw") then consider_withdraw(s) end
	if run_withdraw(s) or run_hold(s) then return end

	if enemyInfo.melee then
		board.tactic, sq.tactic = nil, nil
		return run_engage(s)
	end

	local cas = sq.goapCasualty
	if cas and now - cas.time > G.CASUALTY_WINDOW then
		sq.goapCasualty, cas = nil, nil
	end
	s.cas = cas
	if casualty_response(s) then return end

	if run_tactics(s) then return end

	run_engage(s)
end
