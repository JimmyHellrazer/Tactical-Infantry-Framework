local TIF = TIF
TIF.GOAP = TIF.GOAP or {}
local G = TIF.GOAP
TIF.Move = TIF.Move or {}
local Move = TIF.Move
TIF.Weapon = TIF.Weapon or {}
local Weapon = TIF.Weapon
TIF.Anim = TIF.Anim or {}
local A = TIF.Anim

local RGOAP = rtxlib.goap
local Unit = rtxlib.math.Unit
local math_max, math_min = math.max, math.min

local UP40 = Vector(0, 0, 40)
local UP56 = Vector(0, 0, 56)

local function aim_point(npc, c, now)
	local e = c.ent
	local headOnly = false

	if IsValid(e) then
		local covered, _, _, partial = G.TargetCover(e, npc:GetPos(), now)
		headOnly = covered or partial
	end

	return TIF.Weapon.AimPoint(npc, c, now, headOnly)
end

local short_of = TIF.ShortOf

local function evasive_point(npc, threatPos, faction, now)
	local pos = npc:GetPos()
	local ux, uy = Unit(threatPos.x - pos.x, threatPos.y - pos.y, 0)
	if ux == 0 and uy == 0 then ux = 1 end

	local best, bestScore
	local dirs = {
		{ -uy, ux },
		{ uy, -ux },
		{ -ux * 0.7 - uy * 0.7, -uy * 0.7 + ux * 0.7 },
		{ -ux * 0.7 + uy * 0.7, -uy * 0.7 - ux * 0.7 },
		{ -ux, -uy },
	}

	for i = 1, #dirs do
		local d = dirs[i]
		local raw = Vector(pos.x + d[1] * 210, pos.y + d[2] * 210, pos.z)
		local cand = Move.Snap and Move.Snap(raw) or raw
		if cand and cand:DistToSqr(pos) > 80 * 80 then
			local s = G.KillzonePenalty(faction, cand, now) + math.random() * 0.25
			if not bestScore or s > bestScore then
				best, bestScore = cand, s
			end
		end
	end

	return best
end

G.SHIFT_EVERY = { 3.5, 6.5 }
G.SHIFT_SPAN = { 120, 240 }
G.CLEAR_SPAN = { 70, 110 }
G.SHIFT_MIN_DIST = 250
G.SHIFT_MAX_SUPP = 0.5
G.CLOSE_RELOAD = 650

local laneTr = { mask = MASK_SOLID_BRUSHONLY }
local function open_lane(a, b)
	laneTr.start, laneTr.endpos = a, b
	return not util.TraceLine(laneTr).Hit
end

G.MATE_SPACE = 300
local mateBuf = {}

local function nearest_mate(npc, pos)
	local near, n = TIF.Spatial.Near(pos, G.MATE_SPACE, mateBuf, TIF.Spatial.SOLDIER)
	local fac = npc:GetTIFFaction()
	local best, bestD

	for i = 1, n do
		local o = near[i]
		if o ~= npc and o:GetTIFFaction() == fac then
			local d = o:GetPos():DistToSqr(pos)
			if not bestD or d < bestD then
				best, bestD = o, d
			end
		end
	end

	return best
end

local function lateral_spot(npc, threatPos, avoid, span)
	local pos = npc:GetPos()
	local ux, uy = Unit(threatPos.x - pos.x, threatPos.y - pos.y, 0)
	if ux == 0 and uy == 0 then return nil end

	local sx, sy = -uy, ux
	local first = math.random() < 0.5 and -1 or 1
	if not IsValid(avoid) then
		avoid = nearest_mate(npc, pos)
	end
	if IsValid(avoid) then
		local ap = avoid:GetPos()
		first = ((ap.x - pos.x) * sx + (ap.y - pos.y) * sy) > 0 and -1 or 1
	end

	local eye = threatPos + UP40
	for _, side in ipairs({ first, -first }) do
		local d = math.Rand(span[1], span[2])
		local raw = Vector(pos.x + sx * side * d, pos.y + sy * side * d, pos.z)
		local p = Move.Snap and Move.Snap(raw) or raw

		if p and p:DistToSqr(pos) > (span[1] * 0.6) ^ 2 and open_lane(pos + UP40, p + UP40) and open_lane(p + UP56, eye) then
			return p
		end
	end

	return nil
end

local function keep_moving_fire(npc, ctx, now, voluntary)
	local ad = ctx.actionData
	local m = npc.tifMove

	if ad.shiftGoal and (npc:GetPos():DistToSqr(ad.shiftGoal) < 40 * 40 or not (m and m.goal) or m.tag ~= "shift") then
		ad.shiftGoal = nil
	end
	if ad.shiftGoal then return true end

	local blocked = (npc.tifFFBlockedAt or 0) > now - 0.6
	ad.nextShift = ad.nextShift or now + math.Rand(2, 4)

	local w = ctx.world
	local wants = blocked
	if not wants and voluntary and now >= ad.nextShift then
		ad.nextShift = now + math.Rand(G.SHIFT_EVERY[1], G.SHIFT_EVERY[2]) * TIF.Style.Get("shift")
		wants = ctx.c.visible and w._supp < G.SHIFT_MAX_SUPP and w._dist > G.SHIFT_MIN_DIST and not npc.tifBipod
			and not npc.tifProne and math.random() < 0.35 + w._aggression * 0.4
	end
	if not wants then return false end

	local p = lateral_spot(npc, ctx.c.pos, blocked and npc.tifFFBlocker or nil, blocked and G.CLEAR_SPAN or G.SHIFT_SPAN)
	if p and Move.SetGoal(npc, p, "tactical", "shift") then
		ad.shiftGoal = p
		npc.tifStance = A.STANCE_STAND
		return true
	end

	return false
end

local function cover_valid(npc, c, faction, now)
	local cov = npc.tifCov
	if not cov then return false end
	if cov.phase == "exit" then return false end
	if (npc.tifSupp or 0) > 0.4 and G.InKillzone(faction, cov.origin or npc:GetPos(), now) then return false end

	if cov.pt and c and TIF.Cover and TIF.Cover.StillGood then
		if now >= (cov.goapCheckAt or 0) then
			cov.goapCheckAt = now + 1.0
			cov.goapOk = TIF.Cover.StillGood(cov.pt, c.pos)
		end
		if cov.goapOk == false then return false end
	end

	return true
end

local function action_cooled(npc, name, now)
	local cd = npc.tifGoap and npc.tifGoap.cooldowns
	return cd and (cd[name] or 0) > now
end

G.GUNNER_PRONE = 900
G.GUNNER_UP = 600

function G.Gunner(npc)
	local w = npc.tifWep
	return w ~= nil and TIF.Rig.WeaponKind(w.class) == "lmg"
end

function G.GunnerProne(npc, c, dist, now)
	if not G.Gunner(npc) then return false end

	local p = npc.tifProne
	if p then
		if p.reason == "gunner" and dist < G.GUNNER_UP then
			TIF.ProneB.GetUp(npc)
		end

		return false
	end

	if not c.visible or dist < G.GUNNER_PRONE or (npc.tifSupp or 0) > 0.5 or now < (npc.tifNextGunnerProne or 0) then return false end

	npc.tifNextGunnerProne = now + 10
	return TIF.ProneB.GoDown(npc, "gunner")
end

function G.Note(npc, text)
	if npc.tifGoap then npc.tifGoap.note = text end
end

function G.MarkActionFailed(npc, name, secs, now)
	local st = npc.tifGoap
	if not st then return end
	st.lastFailed = name
	st.cooldowns[name] = (now or CurTime()) + (secs or 3)
end

G.MEMORY_MAX = 8

function G.Remember(holder, kind, pos, secs, now)
	holder.tifMemory = holder.tifMemory or {}
	local list = holder.tifMemory[kind] or {}
	holder.tifMemory[kind] = list
	list[#list + 1] = { pos = Vector(pos), untilT = now + secs }

	if #list > G.MEMORY_MAX then
		table.remove(list, 1)
	end
end

function G.Recalls(holder, kind, pos, radius, now)
	local list = holder and holder.tifMemory and holder.tifMemory[kind]
	if not list then return false end

	local r2 = radius * radius
	for i = #list, 1, -1 do
		local e = list[i]
		if now >= e.untilT then
			table.remove(list, i)
		elseif e.pos:DistToSqr(pos) < r2 then
			return true
		end
	end

	return false
end

local function forget_approach(npc, now)
	local a = npc.tifApproach
	if a then
		G.Remember(npc, "approach", a.pos, 20, now)
		npc.tifApproach = nil
	end
end

G.FIGHT_DIST = 300
G.PINNED_SUPP = 0.65
G.PUSH_FREE_DIST = 250
G.PUSH_RUN_COST = 200
G.COVER_NEAR = 150
G.COVER_RUN_CALM = 400
G.COVER_RUN_DANGER = 350
G.PUSH_FIRE_RANGE = 800
G.COVER_SPRINT_DIST = 260
G.UNDER_FIRE_HOLD = 3.0
G.AIMED_AT_HOLD = 1.2
G.POST_EVADE_CALM = 4.0

function G.BuildWorld(npc, c, now)
	local pos = npc:GetPos()
	local fac = TIF.FactionOf and TIF.FactionOf(npc) or nil
	local w = npc.tifWep
	local arch = npc.tifArch or {}
	local supp = npc.tifSupp or 0
	local hurtRecently = (now - (npc.tifHurtAt or -99)) < 2.5
	local dist = c and pos:Distance(c.pos) or 9999
	local lost = c and (now - math_max(c.seenAt or 0, c.heardAt or 0)) or 99

	local inCover = TIF.CoverBehave and TIF.CoverBehave.In(npc) or false
	local covSettled = inCover and npc.tifCov and npc.tifCov.phase ~= "move" and npc.tifCov.phase ~= "exit"
	local covOk = covSettled and cover_valid(npc, c, fac, now) or false
	local inKZ, kzHeat = G.InKillzone(fac, pos, now)

	local enemyInfo = (c and G.ReadEnemy(c.ent, npc, c, now)) or {
		entrenched = false, reloading = false, lowHP = false, vulnerable = false, aimingAtMe = false, dwell = 0,
	}

	local dir = G.DirectiveOf(npc)
	local squadOrder = dir and dir.order or "none"
	local ammo = w and w.ammo or 30
	local clip = w and math_max(1, w.clip or 30) or 30
	local reloading = Weapon and Weapon.Reloading and Weapon.Reloading(npc) or false
	local GRN = TIF.GrenadeMW
	local grenadeReady
	if GRN and GRN.Ready then
		grenadeReady = GRN.Ready(npc, now)
	else
		grenadeReady = (npc.tifGrenades or 0) > 0
	end
	local grenadeMin = GRN and GRN.SafeMin and GRN.SafeMin() or 200
	local hasGrenade = grenadeReady and GRN ~= nil and dist >= grenadeMin and dist <= 900

	local coordinated, mateReloading = false, false
	local sq = npc.tifSquad
	if sq and sq.members then
		local alive = 0
		for i = 1, #sq.members do
			local m = sq.members[i]
			if IsValid(m) and not m.tifDead then
				alive = alive + 1
				if m ~= npc and Weapon and Weapon.Reloading and Weapon.Reloading(m) and m:GetPos():DistToSqr(pos) < 700 * 700 then
					mateReloading = true
				end
			end
		end
		coordinated = alive >= 2 and G.SquadEnabled()
	end
	local coverAvail = not (npc.tifCoverSearchFailed and now < (npc.tifNextCoverSearch or 0))

	local coverDist
	local CBh = TIF.CoverBehave
	if c and not inCover and CBh and CBh.Prospect then
		local pr = CBh.Prospect(npc, c.pos, now)
		if pr and now - pr.at < CBh.PROSPECT_FRESH then
			coverAvail = pr.pt ~= nil
			coverDist = pr.pt and pos:Distance(pr.pt.pos) or nil
		end
	end
	local flanked = false
	if squadOrder == "flank" and dir and dir.goal and pos:DistToSqr(dir.goal) < 200 * 200 then
		flanked = true
	end

	local gs = npc.tifGoap or {}
	if supp > 0.45 or hurtRecently then gs.underFireAt = now end
	if enemyInfo.aimingAtMe then gs.aimedAtT = now end
	local underFire = now - (gs.underFireAt or -99) < G.UNDER_FIRE_HOLD
	local aimedAt = now - (gs.aimedAtT or -99) < G.AIMED_AT_HOLD and not covOk
	local recentDanger = now - (gs.lastEvadeAt or -99) < G.POST_EVADE_CALM

	local reachable = not (c and Move and Move.Reachable and not Move.Reachable(npc, c.pos, now))

	local hasFireLane = c ~= nil and (c.visible == true or (G.CanSuppress and G.CanSuppress(npc, c.pos, c.seenAt, now)) or false)
	local suppressFatigued = npc.tifGoap and (now - (npc.tifGoap.lastSuppressEnd or -99)) < 4.5 or false

	return {
		hasTarget = c ~= nil,
		targetVisible = c ~= nil and c.visible == true,
		hasFireLane = hasFireLane,
		targetInCover = enemyInfo.entrenched or squadOrder == "flush",
		targetFlanked = flanked,
		targetSuppressed = false,
		targetVulnerable = enemyInfo.vulnerable,
		targetMelee = enemyInfo.melee == true,
		targetClose = dist < 190 and (c ~= nil and c.visible == true),
		targetEliminated = false,
		targetPressed = false,

		atCover = covSettled,
		coverValid = covOk,
		coverAvailable = coverAvail,
		exposed = not covOk,
		underFire = underFire,
		inKillzone = inKZ,
		aimedAt = aimedAt,
		atSafePosition = false,

		hasAmmo = ammo > 0 and not reloading,
		ammoLow = (ammo / clip) < 0.25,
		hasGrenade = hasGrenade,
		squadOrder = squadOrder,

		_dist = dist,
		_lost = lost,
		_supp = supp,
		_kzHeat = kzHeat,
		_faction = fac,
		_enemyInfo = enemyInfo,
		_directive = dir,
		_aggression = arch.aggression or 0.5,
		_coverUse = arch.coverUse or 0.7,
		_hpFrac = (npc:GetMaxHealth() > 0) and (npc:Health() / npc:GetMaxHealth()) or 1,
		_suppressFatigued = suppressFatigued,
		_recentDanger = recentDanger,
		_coverDist = coverDist,
		_reachable = reachable,
		_tgt = c and IsValid(c.ent) and ((c.ent.IsPlayer and c.ent:IsPlayer()) and "ply" or tostring(c.ent.EntIndex and c.ent:EntIndex() or "?")) or "-",
		_src = c and (c.visible and "seen" or tostring(c.source or "?")) or "-",
		_squadCoordinated = coordinated,
		_mateReloading = mateReloading,
	}
end

local function leave_cover_if_in(npc, reason)
	if TIF.CoverBehave and TIF.CoverBehave.In(npc) then
		TIF.CoverBehave.Leave(npc, reason)
	end
end

local function cover_failed(npc, ctx, now, name)
	local at = ctx.actionData.coverAt
	if at then
		npc.tifBadCover = npc.tifBadCover or {}
		npc.tifBadCover[#npc.tifBadCover + 1] = { pos = at, time = now }
	end

	G.Note(npc, "cover left: " .. tostring(npc.tifCoverLeaveReason))
	G.MarkActionFailed(npc, name, 3.0, now)
	return "fail"
end

local function cover_tick(npc, ctx, now, name)
	if not TIF.CoverBehave.In(npc) then return cover_failed(npc, ctx, now, name) end

	ctx.actionData.coverAt = npc.tifCov.phase == "move" and npc.tifCov.origin or nil

	local cov = npc.tifCov
	if not ctx.world.hasAmmo then
		npc.tifFire.want = false
	end

	TIF.CoverBehave.Update(npc, ctx.c, now)
	if not TIF.CoverBehave.In(npc) then return cover_failed(npc, ctx, now, name) end

	if npc.tifCov and npc.tifCov.phase ~= "move" and npc.tifCov.phase ~= "enter" then
		return "done"
	end

	local c = ctx.c
	local m = npc.tifMove
	if npc.tifCov.phase == "move" and c.visible and ctx.world.hasAmmo and not ctx.world.underFire
		and m and m.goal and npc:GetPos():DistToSqr(npc.tifCov.origin) > G.COVER_SPRINT_DIST * G.COVER_SPRINT_DIST then
		Move.SetGoal(npc, npc.tifCov.origin, "tactical", "cover")
		local aim = aim_point(npc, c, now)
		npc.tifFace, npc.tifFire.aimPos, npc.tifFire.target, npc.tifFire.want = aim, aim, c.ent, true
	end

	return "running"
end

local Actions = {}

local function action(def)
	local check, name = def.check, def.name
	def.check = function(npc, w)
		local without = npc.tifArch and npc.tifArch.goapWithout
		if without and without[name] then return false end

		return not check or check(npc, w)
	end

	Actions[#Actions + 1] = RGOAP.Action(def)
end

action({
	name = "TakeCover",
	pre = {},
	eff = { atCover = true, coverValid = true, exposed = false, inKillzone = false, aimedAt = false },
	check = function(npc, w)
		return not w.atCover and w.coverAvailable and not action_cooled(npc, "TakeCover", CurTime())
	end,
	cost = function(npc, w)
		local c = 2.4 - w._coverUse * 1.1
		local danger = w.underFire or w.aimedAt or w.inKillzone
		if danger then
			c = c * 0.6
		elseif w.targetVisible and w._dist < 320 and w._hpFrac > 0.75 then
			c = c + 2.5
		end
		c = math_max(0.5, c)

		if w._coverDist then
			c = c + math_max(0, w._coverDist - G.COVER_NEAR) / (danger and G.COVER_RUN_DANGER or G.COVER_RUN_CALM)
		end
		return c
	end,
	enter = function(npc, ctx, now)
		if not TIF.CoverBehave.In(npc) then
			npc.tifNextCoverSearch = 0
			local opts = {
				radius = 750,
				maxTravel = 1000,
				requireShoot = ctx.goal and ctx.goal.name == "EliminateTarget" or false,
				noManeuver = true,
			}
			if not TIF.CoverBehave.Seek(npc, ctx.c.pos, now, opts) then
				G.Note(npc, "no cover found")
				G.MarkActionFailed(npc, "TakeCover", 4.0, now)
				if ctx.world.underFire then
					TIF.Say(npc, "negative", 0.5)
				end

				return false
			end
		end
		if npc.tifCov then npc.tifCov.goap = true end
		return true
	end,
	tick = function(npc, ctx, now)
		return cover_tick(npc, ctx, now, "TakeCover")
	end,
})

G.ADVANCE_STEP = 350
G.ADVANCE_GAIN = 200

action({
	name = "AdvanceCover",
	pre = {},
	eff = { advancedCover = true, atCover = true },
	check = function(npc, w)
		return w.squadOrder == "advance" and not action_cooled(npc, "AdvanceCover", CurTime())
	end,
	cost = 1.0,
	enter = function(npc, ctx, now)
		local threat, pos = ctx.c.pos, npc:GetPos()
		local ux, uy = rtxlib.math.Unit(threat.x - pos.x, threat.y - pos.y, 0)
		local center = Vector(pos.x + ux * G.ADVANCE_STEP, pos.y + uy * G.ADVANCE_STEP, pos.z)

		leave_cover_if_in(npc, "goap advance")
		npc.tifNextCoverSearch = 0
		local opts = { radius = 600, maxTravel = 900, center = center, noManeuver = true,
			closerThan = pos:Distance(threat) - G.ADVANCE_GAIN }

		if not TIF.CoverBehave.Seek(npc, threat, now, opts) then
			npc.tifAdvanceDone = true
			G.Note(npc, "no cover closer to the enemy")
			G.MarkActionFailed(npc, "AdvanceCover", 6.0, now)
			TIF.Say(npc, "negative", 0.6)
			return false
		end

		npc.tifCov.goap = true
		return true
	end,
	tick = function(npc, ctx, now)
		local r = cover_tick(npc, ctx, now, "AdvanceCover")
		if r ~= "running" then
			npc.tifAdvanceDone = true
		end

		return r
	end,
})

action({
	name = "RelocateCover",
	pre = { atCover = true },
	eff = { coverValid = true, exposed = false, inKillzone = false, aimedAt = false, atSafePosition = true },
	check = function(npc, w)
		return not w.coverValid and w.coverAvailable and not action_cooled(npc, "RelocateCover", CurTime())
	end,
	cost = 2.2,
	enter = function(npc, ctx, now)
		leave_cover_if_in(npc, "goap relocate")
		npc.tifNextCoverSearch = 0
		if not TIF.CoverBehave.Seek(npc, ctx.c.pos, now, { radius = 850, maxTravel = 1100, noManeuver = true }) then
			G.MarkActionFailed(npc, "RelocateCover", 4.0, now)
			return false
		end
		if npc.tifCov then npc.tifCov.goap = true end
		TIF.Say(npc, "cover_me", 0.5)
		return true
	end,
	tick = function(npc, ctx, now)
		if not TIF.CoverBehave.In(npc) then
			return "fail"
		end
		TIF.CoverBehave.Update(npc, ctx.c, now)
		if not TIF.CoverBehave.In(npc) then return "fail" end
		if npc.tifCov and npc.tifCov.phase ~= "move" and npc.tifCov.phase ~= "enter" then
			return "done"
		end
		return "running"
	end,
})

G.MELEE_KEEP = 380
G.DODGE_DIST = { 120, 190 }
G.DODGE_TIME = 1.1
G.DODGE_REST = { 3, 5 }
G.DODGE_RANGE = 1000

local dodgeOut = {}
local dodgeTr = { mins = Vector(-14, -14, 8), maxs = Vector(14, 14, 60), mask = MASK_NPCSOLID, output = dodgeOut }

local function can_dodge(npc, w, now)
	if w._dist > G.DODGE_RANGE * TIF.Difficulty.Get(npc, "dodgeRange") then return false end
	return TIF.Difficulty.Chance(npc, npc, "dodge", now, 4)
end

local function dodge_point(npc, threat)
	local pos = npc:GetPos()
	local ux, uy = rtxlib.math.Unit(threat.x - pos.x, threat.y - pos.y, 0)
	local first = math.random() < 0.5 and 1 or -1
	local dist = math.Rand(G.DODGE_DIST[1], G.DODGE_DIST[2])

	for _, side in ipairs({ first, -first }) do
		local p = Vector(pos.x - uy * side * dist, pos.y + ux * side * dist, pos.z)
		dodgeTr.start, dodgeTr.endpos, dodgeTr.filter = pos, p, npc
		util.TraceHull(dodgeTr)

		local snap = not dodgeOut.Hit and Move.Snap(p)
		if snap and math.abs(snap.z - pos.z) < 40 then return snap end
	end
end

action({
	name = "DodgeShuffle",
	pre = {},
	eff = { aimedAt = false },
	check = function(npc, w)
		local now = CurTime()
		return w.aimedAt and not w.atCover and not action_cooled(npc, "DodgeShuffle", now) and can_dodge(npc, w, now)
	end,
	cost = 1.5,
	enter = function(npc, ctx, now)
		local pt = dodge_point(npc, ctx.c.pos)
		if not pt or not Move.SetGoal(npc, pt, "run", "goap_dodge") then
			G.MarkActionFailed(npc, "DodgeShuffle", 2, now)
			return false
		end

		ctx.actionData.goal, ctx.actionData.untilT = pt, now + G.DODGE_TIME
		return true
	end,
	tick = function(npc, ctx, now)
		local c = ctx.c
		npc.tifMode, npc.tifStance = A.MODE_AIM, A.STANCE_STAND

		if c.visible then
			local aim = aim_point(npc, c, now)
			npc.tifFace, npc.tifFire.aimPos, npc.tifFire.target, npc.tifFire.want = aim, aim, c.ent, ctx.world.hasAmmo
		end

		local m = npc.tifMove
		local arrived = npc:GetPos():DistToSqr(ctx.actionData.goal) < 30 * 30 or (m.goal == nil and m.result ~= nil)
		if not arrived and now < ctx.actionData.untilT then return "running" end

		Move.Stop(npc)
		G.MarkActionFailed(npc, "DodgeShuffle", math.Rand(G.DODGE_REST[1], G.DODGE_REST[2]), now)
		return "done"
	end,
})

action({
	name = "BreakLOS",
	pre = { exposed = true },
	eff = { exposed = false, inKillzone = false, aimedAt = false },
	check = function(npc, w)
		return w._hpFrac < TIF.Style.Get("evadeHp") and not action_cooled(npc, "BreakLOS", CurTime())
	end,
	cost = 4.2,
	enter = function(npc, ctx, now)
		leave_cover_if_in(npc, "goap dodge")
		local pt = evasive_point(npc, ctx.c.pos, ctx.world._faction, now)
			or G.FindRetreatPoint(npc:GetPos(), ctx.c.pos, 260, ctx.world._faction, now)
		if not pt or not Move.SetGoal(npc, pt, "sprint", "goap_dodge") then
			G.MarkActionFailed(npc, "BreakLOS", 2.5, now)
			return false
		end
		ctx.actionData.goal = pt
		ctx.actionData.untilT = now + 2.5
		npc.tifFace, npc.tifFire.want, npc.tifCoverFire = nil, false, nil
		TIF.Say(npc, "cover_me", 0.35)
		return true
	end,
	tick = function(npc, ctx, now)
		local goal = ctx.actionData.goal
		local m = npc.tifMove
		npc.tifMode = A.MODE_AIM
		npc.tifStance = A.STANCE_STAND
		npc.tifFace, npc.tifFire.want, npc.tifCoverFire = nil, false, nil

		if not goal or npc:GetPos():DistToSqr(goal) < 60 * 60 or now >= ctx.actionData.untilT then
			Move.Stop(npc)
			return "done"
		end

		if m and m.goal == nil and m.result ~= nil then
			if m.result == "arrived" then return "done" end
			G.MarkActionFailed(npc, "BreakLOS", 2.5, now)
			return "fail"
		end

		if not Move.Moving(npc) and not Move.SetGoal(npc, goal, "sprint", "goap_dodge") then
			G.MarkActionFailed(npc, "BreakLOS", 2.5, now)
			return "fail"
		end
		return "running"
	end,
})

local function begin_reload(npc, name, now)
	npc.tifFire.want = false
	if not Weapon.Reloading(npc) then
		Weapon.StartReload(npc)
	end

	if Weapon.Reloading(npc) then return true end

	G.MarkActionFailed(npc, name, 2.0, now)
	return false
end

action({
	name = "ReloadInCover",
	pre = { atCover = true, coverValid = true },
	eff = { hasAmmo = true, ammoLow = false },
	cost = 1.0,
	enter = function(npc, ctx, now)
		return begin_reload(npc, "ReloadInCover", now)
	end,
	tick = function(npc, ctx, now)
		npc.tifFire.want = false
		if not TIF.CoverBehave.In(npc) then
			G.MarkActionFailed(npc, "ReloadInCover", 2.0, now)
			return "fail"
		end

		TIF.CoverBehave.Update(npc, ctx.c, now)
		if not Weapon.Reloading(npc) then
			local w = npc.tifWep
			if w and w.ammo > 0 then
				return "done"
			end
			Weapon.StartReload(npc)
		end
		return "running"
	end,
})

action({
	name = "ReloadExposed",
	pre = {},
	eff = { hasAmmo = true, ammoLow = false },
	cost = 8.5,
	enter = function(npc, ctx, now)
		if not begin_reload(npc, "ReloadExposed", now) then return false end
		if ctx.world._dist < G.CLOSE_RELOAD then
			Move.Stop(npc)
			return true
		end
		local back = G.FindRetreatPoint(npc:GetPos(), ctx.c.pos, 260, ctx.world._faction, now)
			or evasive_point(npc, ctx.c.pos, ctx.world._faction, now)
		if back and Move.SetGoal(npc, back, "sprint", "goap_reload") then
			ctx.actionData.goal = back
			npc.tifFace, npc.tifCoverFire = nil, nil
		end
		return true
	end,
	tick = function(npc, ctx, now)
		npc.tifFire.want = false
		npc.tifMode = A.MODE_AIM
		local moving = Move.Moving(npc)
		npc.tifStance = moving and A.STANCE_STAND or A.STANCE_CROUCH
		npc.tifFace = moving and nil or (ctx.c.pos + UP40)
		if not Weapon.Reloading(npc) then
			return "done"
		end
		return "running"
	end,
})

action({
	name = "ReloadConcealed",
	pre = {},
	eff = { hasAmmo = true, ammoLow = false },
	check = function(npc, w)
		return not w.targetVisible and not w.underFire and not w.atCover
	end,
	cost = 1.3,
	enter = function(npc, ctx, now)
		Move.Stop(npc)
		return begin_reload(npc, "ReloadConcealed", now)
	end,
	tick = function(npc, ctx, now)
		npc.tifFire.want = false
		npc.tifMode = A.MODE_AIM
		npc.tifStance = A.STANCE_CROUCH
		npc.tifFace = ctx.c.pos + UP40
		if not Weapon.Reloading(npc) then
			return "done"
		end
		return "running"
	end,
})

action({
	name = "PeekAttack",
	pre = { atCover = true, coverValid = true, hasAmmo = true },
	eff = { targetEliminated = true },
	check = function(npc, w)
		return not action_cooled(npc, "PeekAttack", CurTime())
	end,
	cost = function(npc, w)
		return 1.2 + (w.targetVisible and 0 or 0.8)
	end,
	tick = function(npc, ctx, now)
		if not TIF.CoverBehave.In(npc) then
			G.Note(npc, "cover left: " .. tostring(npc.tifCoverLeaveReason))
			G.MarkActionFailed(npc, "TakeCover", 3.5, now)
			return "fail"
		end
		if not ctx.world.hasAmmo then
			G.Note(npc, "empty")
			return "fail"
		end
		if not ctx.world.coverValid then
			G.Note(npc, "cover no longer protects")
			leave_cover_if_in(npc, "goap cover compromised")
			G.MarkActionFailed(npc, "TakeCover", 3.5, now)
			return "fail"
		end
		local holdFor = ctx.world._squadCoordinated and 9.0 or 3.5
		if not ctx.c.visible and ctx.world._lost > holdFor and not ctx.world.underFire and ctx.world.squadOrder ~= "suppress" then
			G.Note(npc, "lost contact")
			G.MarkActionFailed(npc, "PeekAttack", 4.0, now)
			return "fail"
		end

		TIF.CoverBehave.Update(npc, ctx.c, now)
		return "running"
	end,
})

action({
	name = "SuppressFromCover",
	pre = { atCover = true, coverValid = true, hasAmmo = true, hasFireLane = true },
	eff = { targetSuppressed = true },
	check = function(npc, w)
		return not w._suppressFatigued and not action_cooled(npc, "SuppressFromCover", CurTime())
	end,
	cost = 1.1,
	enter = function(npc, ctx, now)
		TIF.Say(npc, "suppressing", 0.45)
		ctx.actionData.untilT = now + 2.5
		return true
	end,
	tick = function(npc, ctx, now)
		if not TIF.CoverBehave.In(npc) or not ctx.world.hasAmmo or not ctx.world.coverValid then
			return "fail"
		end
		if not ctx.world.hasFireLane then
			G.MarkActionFailed(npc, "SuppressFromCover", 3.5, now)
			return "fail"
		end
		TIF.CoverBehave.Update(npc, ctx.c, now)
		if now >= ctx.actionData.untilT then
			if npc.tifGoap then npc.tifGoap.lastSuppressEnd = now end
			G.MarkActionFailed(npc, "SuppressFromCover", 4.0, now)
			return "done"
		end
		return "running"
	end,
})

action({
	name = "SuppressOpen",
	pre = { hasAmmo = true, hasFireLane = true },
	eff = { targetSuppressed = true },
	check = function(npc, w)
		return not w._suppressFatigued and not action_cooled(npc, "SuppressOpen", CurTime())
	end,
	cost = function(npc, w)
		return w.exposed and 3.6 or 1.8
	end,
	enter = function(npc, ctx, now)
		if not ctx.world.hasFireLane then
			G.MarkActionFailed(npc, "SuppressOpen", 4.0, now)
			return false
		end
		TIF.Say(npc, "suppressing", 0.45)
		ctx.actionData.untilT = now + 2.2
		Move.Stop(npc)
		return true
	end,
	tick = function(npc, ctx, now)
		if not ctx.world.hasAmmo then return "fail" end
		if not ctx.world.hasFireLane then
			npc.tifFire.want = false
			G.MarkActionFailed(npc, "SuppressOpen", 4.0, now)
			return "fail"
		end

		local c = ctx.c
		local aim = c.visible and aim_point(npc, c, now) or (c.pos + UP40)
		npc.tifMode = A.MODE_AIM
		npc.tifStance = keep_moving_fire(npc, ctx, now, false) and A.STANCE_STAND or A.STANCE_CROUCH
		npc.tifFace = aim
		npc.tifFire.aimPos = aim
		npc.tifFire.target = c.ent
		npc.tifFire.want = true

		if now >= ctx.actionData.untilT then
			npc.tifFire.want = false
			if npc.tifGoap then npc.tifGoap.lastSuppressEnd = now end
			G.MarkActionFailed(npc, "SuppressOpen", 4.5, now)
			return "done"
		end
		return "running"
	end,
})

action({
	name = "ThrowGrenadeFlush",
	pre = { hasGrenade = true, targetInCover = true },
	eff = { targetInCover = false, targetSuppressed = true },
	check = function(npc, w)
		return TIF.GrenadeMW ~= nil and not action_cooled(npc, "ThrowGrenadeFlush", CurTime())
	end,
	cost = 1.4,
	enter = function(npc, ctx, now)
		local GRN = TIF.GrenadeMW
		if not GRN then return false end

		local ad = ctx.actionData
		ad.count = npc.tifGrenades or 0
		ad.untilT = now + 3.0
		npc.tifGrenadeAsk = now + 3.0

		if TIF.CoverBehave.In(npc) then
			ad.mode = "cover"
			return true
		end

		if not GRN.OpenThrow then
			npc.tifGrenadeAsk = nil
			G.MarkActionFailed(npc, "ThrowGrenadeFlush", 6.0, now)
			return false
		end

		Move.Stop(npc)
		npc.tifFire.want = false
		ad.mode = "open"
		ad.retryUntil = now + 1.5
		local ok, why = GRN.OpenThrow(npc, ctx.c, now, math_max(ctx.world._lost, 3))
		ad.opened, ad.why = ok or false, why
		return true
	end,
	tick = function(npc, ctx, now)
		local GRN = TIF.GrenadeMW
		local ad = ctx.actionData
		if not GRN then return "fail" end

		local thrown = (npc.tifGrenades or 0) < (ad.count or 0)
		local ready = not GRN.Ready or GRN.Ready(npc, now)

		if ad.mode == "cover" then
			if not TIF.CoverBehave.In(npc) then
				return thrown and "done" or "fail"
			end

			TIF.CoverBehave.Update(npc, ctx.c, now)
			local cov = npc.tifCov
			if cov and cov.phase == "grenade" then return "running" end

			if thrown then
				G.MarkActionFailed(npc, "ThrowGrenadeFlush", 12.0, now)
				return "done"
			end

			if now >= ad.untilT or not ready then
				G.Note(npc, "cover throw: " .. tostring(npc.tifGrenadeWhy or (ready and "timed out" or "cooldown")))
				G.MarkActionFailed(npc, "ThrowGrenadeFlush", 6.0, now)
				return "fail"
			end

			return "running"
		end

		if npc.tifThrow and GRN.OpenThink(npc, now) then
			return "running"
		end

		if ad.opened or thrown then
			G.MarkActionFailed(npc, "ThrowGrenadeFlush", 12.0, now)
			return "done"
		end

		if now < (ad.retryUntil or 0) and ready then
			Move.Stop(npc)
			npc.tifFire.want = false
			local ok, why = GRN.OpenThrow(npc, ctx.c, now, math_max(ctx.world._lost, 3))
			ad.opened, ad.why = ok or false, why or ad.why
			return "running"
		end

		G.Note(npc, tostring(ad.why or (ready and "timed out" or "cooldown")))
		G.MarkActionFailed(npc, "ThrowGrenadeFlush", 6.0, now)
		return "fail"
	end,
	exit = function(npc)
		npc.tifGrenadeAsk = nil
	end,
})

action({
	name = "FlankManeuver",
	pre = { hasAmmo = true },
	eff = { targetFlanked = true, targetInCover = false, targetVisible = true, hasFireLane = true },
	check = function(npc, w)
		local minD = w.squadOrder == "flank" and 260 or 340
		return w._dist > minD and not action_cooled(npc, "FlankManeuver", CurTime())
	end,
	cost = function(npc, w)
		local c = 3.2 - w._aggression * 1.2
		if w.squadOrder == "flank" then c = c * 0.5 end
		return math_max(0.8, c)
	end,
	enter = function(npc, ctx, now)
		leave_cover_if_in(npc, "goap flank")
		local dir = ctx.world._directive
		local dest = (dir and dir.order == "flank" and dir.goal)
			or G.FindFlankPoint(npc:GetPos(), ctx.c.pos, ctx.c.ent, ctx.world._faction, now)
		if not dest then
			G.Note(npc, "no flank point")
			G.MarkActionFailed(npc, "FlankManeuver", 5.0, now)
			return false
		end

		ctx.actionData.goal = dest
		ctx.actionData.untilT = now + 12.0
		TIF.Say(npc, "moving", 0.5)
		return true
	end,
	tick = function(npc, ctx, now)
		local goal = ctx.actionData.goal
		if not goal then return "fail" end

		local pos = npc:GetPos()
		if pos:DistToSqr(goal) < 120 * 120 then
			Move.Stop(npc)
			return "done"
		end

		if now >= ctx.actionData.untilT then
			G.Note(npc, "timed out")
			G.MarkActionFailed(npc, "FlankManeuver", 5.0, now)
			return "fail"
		end

		local sp = Move.CombatGait and Move.CombatGait(npc, goal) or "sprint"
		if not Move.SetGoal(npc, goal, sp, "maneuver") then
			G.Note(npc, "no route (" .. tostring(npc.tifMove and (npc.tifMove.rejected or npc.tifMove.result)) .. ")")
			forget_approach(npc, now)
			G.MarkActionFailed(npc, "FlankManeuver", 5.0, now)
			return "fail"
		end

		npc.tifMode = A.MODE_AIM
		npc.tifStance = A.STANCE_STAND
		if ctx.c.visible and sp ~= "sprint" then
			local aim = aim_point(npc, ctx.c, now)
			npc.tifFace, npc.tifFire.aimPos, npc.tifFire.want = aim, aim, true
		else
			npc.tifFace, npc.tifFire.want = nil, false
		end

		return "running"
	end,
})

action({
	name = "PushAttack",
	pre = { hasAmmo = true },
	eff = { targetEliminated = true, targetPressed = true, targetVisible = true },
	check = function(npc, w)
		return w._reachable ~= false and not action_cooled(npc, "PushAttack", CurTime())
			and not (TIF.Morale and TIF.Morale.Shaken(npc))
	end,
	cost = function(npc, w)
		local c = 3.0 - w._aggression * 1.4
		if w.targetVulnerable or w.squadOrder == "push" then
			c = c * 0.55
		else
			if w._squadCoordinated then
				c = c + 1.5
			end
			if w.targetVisible then
				c = c + math_max(0, w._dist - G.PUSH_FREE_DIST) / G.PUSH_RUN_COST
			end
		end
		return math_max(0.7, c)
	end,
	enter = function(npc, ctx, now)
		leave_cover_if_in(npc, "goap push")
		TIF.Say(npc, "advance", 0.45)
		ctx.actionData.untilT = now + 6.0
		return true
	end,
	tick = function(npc, ctx, now)
		if not ctx.world.hasAmmo then return "fail" end

		local c = ctx.c
		local dir = ctx.world._directive
		local arch = npc.tifArch or {}
		local prefMin = c.visible and math_max(160, (arch.prefRange and arch.prefRange[1]) or 200) or 85
		local pushGoal = dir and dir.order == "push" and dir.goal
		local rawGoal
		if c.visible then
			rawGoal = pushGoal or short_of(npc, c.pos, prefMin)
		else
			rawGoal = G.ApproachPoint(npc, pushGoal or c.pos, now) or pushGoal or c.pos
		end
		local dist = npc:GetPos():Distance(rawGoal)

		npc.tifMode = A.MODE_AIM
		npc.tifStance = A.STANCE_STAND

		if dist > 100 then
			local sp = dist > 220 and "sprint" or "tactical"
			if c.visible and ctx.world._dist < G.PUSH_FIRE_RANGE then
				sp = "tactical"
			end
			local okGoal = Move.SetGoal(npc, rawGoal, sp, "advance")
			if not okGoal and not c.visible and not pushGoal then
				okGoal = Move.SetGoal(npc, short_of(npc, c.pos, 85), sp, "advance")
			end
			if not okGoal then
				G.Note(npc, "no route (" .. tostring(npc.tifMove and (npc.tifMove.rejected or npc.tifMove.result)) .. ")")
				forget_approach(npc, now)
				G.MarkActionFailed(npc, "PushAttack", 3.0, now)
				return "fail"
			end
			if c.visible and sp ~= "sprint" then
				local aim = aim_point(npc, c, now)
				npc.tifFace, npc.tifFire.aimPos, npc.tifFire.want, npc.tifFire.target = aim, aim, true, c.ent
			else
				npc.tifFace, npc.tifFire.want = nil, false
			end
		else
			Move.Stop(npc)
			if c.visible then
				local aim = aim_point(npc, c, now)
				npc.tifFace, npc.tifFire.aimPos, npc.tifFire.want, npc.tifFire.target = aim, aim, true, c.ent
				if now >= ctx.actionData.untilT then
					return "done"
				end
			else
				npc.tifFace, npc.tifFire.want = c.pos + UP40, false
				return "done"
			end
		end

		return "running"
	end,
})

action({
	name = "ReacquireTarget",
	pre = { hasAmmo = true },
	eff = { targetVisible = true, hasFireLane = true },
	check = function(npc, w)
		return not w.targetVisible and w._reachable ~= false and not action_cooled(npc, "ReacquireTarget", CurTime())
	end,
	cost = function(npc, w)
		return w._recentDanger and 7.0 or 2.6
	end,
	enter = function(npc, ctx, now)
		leave_cover_if_in(npc, "goap reacquire")
		ctx.actionData.untilT = now + 6.0
		return true
	end,
	tick = function(npc, ctx, now)
		if ctx.c.visible then return "done" end
		if now >= ctx.actionData.untilT then
			G.Note(npc, "timed out")
			return "fail"
		end

		local goal = G.ApproachPoint(npc, ctx.c.pos, now) or ctx.c.pos
		if G.InKillzone(ctx.world._faction, goal, now) then
			local flank = G.FindFlankPoint(npc:GetPos(), ctx.c.pos, ctx.c.ent, ctx.world._faction, now)
			if flank then goal = flank end
		end

		local dist = npc:GetPos():Distance(goal)
		if dist < 95 then
			Move.Stop(npc)
			return "done"
		end

		local sp = dist > 200 and "sprint" or "tactical"
		npc.tifMode = A.MODE_AIM
		npc.tifStance = A.STANCE_STAND
		npc.tifFace = sp == "sprint" and nil or (ctx.c.pos + UP40)
		npc.tifFire.want = false

		if not Move.SetGoal(npc, goal, sp, "reacquire") and not Move.SetGoal(npc, short_of(npc, ctx.c.pos, 85), sp, "reacquire") then
			G.Note(npc, "no route (" .. tostring(npc.tifMove and (npc.tifMove.rejected or npc.tifMove.result)) .. ")")
			forget_approach(npc, now)
			G.MarkActionFailed(npc, "ReacquireTarget", 3.0, now)
			return "fail"
		end

		return "running"
	end,
})

action({
	name = "MeleeAssault",
	pre = { targetClose = true },
	eff = { targetEliminated = true },
	check = function(npc, w)
		return TIF.MeleeMW ~= nil and not action_cooled(npc, "MeleeAssault", CurTime())
	end,
	cost = 0.9,
	enter = function(npc, ctx, now)
		if TIF.MeleeMW and TIF.MeleeMW.Try(npc, ctx.c, now) then
			return true
		end
		G.MarkActionFailed(npc, "MeleeAssault", 3.0, now)
		return false
	end,
	tick = function(npc, ctx, now)
		if TIF.MeleeMW and TIF.MeleeMW.Busy(npc, now) then
			return "running"
		end
		return "done"
	end,
})

action({
	name = "OpenEngage",
	pre = { hasAmmo = true, targetVisible = true },
	eff = { targetEliminated = true },
	cost = function(npc, w)
		if w._dist < 320 and not w.underFire and not w.aimedAt then
			return 1.4
		end
		if not w.atCover and (not w.coverAvailable or action_cooled(npc, "TakeCover", CurTime())) then
			return 1.3
		end
		local c = 3.2 + w._coverUse * 1.1 - w._aggression * 1.0
		if w.underFire or w.aimedAt then c = c + 2.2 end
		return math_max(1.3, c)
	end,
	tick = function(npc, ctx, now)
		if not ctx.world.hasAmmo or not ctx.c.visible then return "fail" end

		local c = ctx.c
		local arch = npc.tifArch or {}
		local aim = aim_point(npc, c, now)
		local dist = ctx.world._dist

		npc.tifMode = A.MODE_AIM
		npc.tifFace = aim
		npc.tifFire.aimPos = aim
		npc.tifFire.target = c.ent
		npc.tifFire.want = true

		local prefLo = math_min(115, arch.prefRange and arch.prefRange[1] or 115)
		local prefHi = arch.prefRange and arch.prefRange[2] or 1200

		if dist < prefLo then
			local ad = ctx.actionData
			local m = npc.tifMove
			local pos = npc:GetPos()
			if ad.backGoal and (pos:DistToSqr(ad.backGoal) < 70 * 70 or (m and m.goal == nil and m.result ~= nil)) then
				ad.backGoal = nil
				if m and (m.result == "fail" or m.result == "stuck" or m.result == "timeout") then
					ad.backBlockedUntil = now + 2.5
				end
			end

			if not ad.backGoal and now >= (ad.backBlockedUntil or 0) then
				ad.backGoal = G.FindRetreatPoint(pos, c.pos, 320, ctx.world._faction, now)
				if not ad.backGoal then
					ad.backBlockedUntil = now + 2.5
				end
			end

			if ad.backGoal then
				npc.tifStance = A.STANCE_STAND
				if not Move.Moving(npc) and not Move.SetGoal(npc, ad.backGoal, "tactical", "back_off") then
					ad.backGoal = nil
					ad.backBlockedUntil = now + 2.5
					Move.Stop(npc)
				end
			else
				Move.Stop(npc)
				npc.tifStance = A.STANCE_STAND
			end
		elseif dist > prefHi then
			ctx.actionData.backGoal = nil
			local sp = Move.CombatGait and Move.CombatGait(npc, c.pos) or "sprint"
			Move.SetGoal(npc, short_of(npc, c.pos, prefHi * 0.8), sp, "advance")
			if sp == "sprint" then
				npc.tifFace, npc.tifFire.want = nil, false
			end
			npc.tifStance = A.STANCE_STAND
		else
			ctx.actionData.backGoal = nil
			if keep_moving_fire(npc, ctx, now, true) then
				return "running"
			end
			Move.Stop(npc)

			local BP = TIF.BipodMW
			if BP and not npc.tifBipod and arch.prefRange and dist >= arch.prefRange[1] and BP.Update(npc, c, now) then
				return "running"
			end

			if G.GunnerProne(npc, c, dist, now) then
				return "running"
			end

			local crouch = G.Gunner(npc) or (arch.crouchChance or 0.4) > 0.25
			npc.tifStance = (dist > 450 and crouch) and A.STANCE_CROUCH or A.STANCE_STAND
		end

		return "running"
	end,
})

action({
	name = "FallbackMove",
	pre = {},
	eff = { atSafePosition = true, exposed = false, inKillzone = false },
	check = function(npc, w)
		return not action_cooled(npc, "FallbackMove", CurTime())
	end,
	cost = function(npc, w)
		if w.squadOrder == "fallback" or w.targetMelee then return 2.0 end
		return w._hpFrac < 0.3 and 3.5 or 7.0
	end,
	enter = function(npc, ctx, now)
		leave_cover_if_in(npc, "goap fallback")
		local dir = ctx.world._directive
		local pos = npc:GetPos()
		local dest = dir and dir.order == "fallback" and dir.goal
		if dest and pos:DistToSqr(dest) < 140 * 140 then
			dest = nil
		end
		if not dest then
			dest = G.FindRetreatPoint(pos, ctx.c.pos, 500, ctx.world._faction, now)
		end
		if not dest or not Move.SetGoal(npc, dest, "sprint", "fallback") then
			G.MarkActionFailed(npc, "FallbackMove", 3.0, now)
			return false
		end

		ctx.actionData.goal = dest
		ctx.actionData.untilT = now + 7.0
		npc.tifFace, npc.tifFire.want, npc.tifCoverFire = nil, false, nil
		TIF.Say(npc, "retreat", 0.5)
		return true
	end,
	tick = function(npc, ctx, now)
		local goal = ctx.actionData.goal
		local m = npc.tifMove
		npc.tifMode = A.MODE_AIM
		npc.tifStance = A.STANCE_STAND
		npc.tifFire.want = false
		npc.tifFace = nil
		npc.tifCoverFire = nil

		if not goal or npc:GetPos():DistToSqr(goal) < 140 * 140 or now >= ctx.actionData.untilT then
			Move.Stop(npc)
			return "done"
		end

		if m and m.goal == nil and m.result ~= nil then
			if m.result == "arrived" then return "done" end
			G.MarkActionFailed(npc, "FallbackMove", 3.0, now)
			return "fail"
		end

		if not Move.Moving(npc) and not Move.SetGoal(npc, goal, "sprint", "fallback") then
			G.MarkActionFailed(npc, "FallbackMove", 3.0, now)
			return "fail"
		end

		return "running"
	end,
})

local Goals = {}

local function goal(def)
	local prio, name = def.priority, def.name
	if type(prio) == "function" then
		def.priority = function(npc, w)
			if TIF.Style.GoalOff(name) then return 0 end
			return prio(npc, w)
		end
	end
	Goals[#Goals + 1] = RGOAP.Goal(def)
end

goal({
	name = "EscapeDanger",
	desired = { exposed = false, inKillzone = false },
	priority = function(npc, w)
		local pinned = w._supp > G.PINNED_SUPP
		if w.inKillzone and (w.underFire or w.aimedAt) then
			if w.coverAvailable or w.atCover then return 96 end
			if pinned then return 90 end
		end
		local closeFight = w.targetVisible and w._dist < G.FIGHT_DIST and w.hasAmmo
		if closeFight then
			if w.atCover and not w.coverValid then return 86 end
			return 0
		end
		if w.exposed and w.aimedAt and w._hpFrac < TIF.Style.Get("evadeHp") and (w.underFire or w._hpFrac < 0.7) then
			if w.coverAvailable then return 92 end
			return pinned and 88 or 0
		end
		if w.exposed and pinned then return 88 end
		if w.atCover and not w.coverValid then return 86 end
		return 0
	end,
})

goal({
	name = "ReloadSafely",
	desired = { hasAmmo = true, ammoLow = false },
	priority = function(npc, w)
		if not w.hasAmmo then return 94 end
		if w.ammoLow and not w.targetVisible and not w._mateReloading then return 68 end
		return 0
	end,
})

goal({
	name = "Fallback",
	desired = { atSafePosition = true },
	priority = function(npc, w)
		if w.squadOrder == "fallback" then return 90 end
		if w.targetMelee and w._dist < G.MELEE_KEEP and not action_cooled(npc, "FallbackMove", CurTime()) then return 86 end
		if w._hpFrac < 0.18 and w.underFire and not w.atCover then return 84 end
		return 0
	end,
})

goal({
	name = "Dodge",
	desired = { aimedAt = false },
	priority = function(npc, w)
		if not (w.aimedAt and w.targetVisible and not w.atCover) then return 0 end
		local now = CurTime()
		if w._dist < G.FIGHT_DIST or action_cooled(npc, "DodgeShuffle", now) or not can_dodge(npc, w, now) then return 0 end
		return 80
	end,
})

goal({
	name = "FollowCoverOrder",
	desired = { atCover = true },
	priority = function(npc, w)
		return (w.squadOrder == "cover" and not w.atCover) and 75 or 0
	end,
})

goal({
	name = "AdvanceToCover",
	desired = { advancedCover = true },
	priority = function(npc, w)
		return (w.squadOrder == "advance" and not w.advancedCover and not w.targetMelee) and 74 or 0
	end,
})

goal({
	name = "FlushEnemy",
	desired = { targetInCover = false },
	priority = function(npc, w)
		if not w.targetInCover then return 0 end
		if w.squadOrder == "flush" then return 82 end
		if w.hasGrenade and w._dist <= 850 and not action_cooled(npc, "ThrowGrenadeFlush", CurTime()) then
			return 66
		end
		return 0
	end,
})

goal({
	name = "ExecuteFlank",
	desired = { targetFlanked = true },
	priority = function(npc, w)
		if w.targetFlanked or w.targetMelee then return 0 end
		if w.squadOrder == "flank" then return 78 end
		if TIF.Style.Get("selfFlank") and w.targetInCover and not w.hasGrenade and w._aggression >= 0.6 and w._dist > 350 then return 58 end
		return 0
	end,
})

goal({
	name = "ExploitPush",
	desired = { targetEliminated = true, targetPressed = true },
	priority = function(npc, w)
		if w._reachable == false or w.targetMelee then return 0 end
		if w.squadOrder == "push" then return 76 end
		if w._recentDanger then return 0 end
		if w.targetVulnerable and w._dist < 850 and not w.underFire then
			return 64 + w._aggression * 14
		end
		if w._squadCoordinated then return 0 end
		if not w.targetVisible and w._lost >= 2.5 and w._dist < 750 and not w.underFire and not w.inKillzone then
			return 60 + w._aggression * 10
		end
		if w.targetInCover and not w.hasGrenade and w._dist < 550 and not w.underFire and not w.inKillzone then
			return 60 + w._aggression * 10
		end
		return 0
	end,
})

goal({
	name = "SuppressEnemy",
	desired = { targetSuppressed = true },
	priority = function(npc, w)
		if w.squadOrder ~= "suppress" then return 0 end
		if w._suppressFatigued then return 0 end
		if not w.hasFireLane and w._lost > 2.5 then return 0 end
		return w.hasFireLane and 74 or 56
	end,
})

goal({
	name = "EliminateTarget",
	desired = { targetEliminated = true },
	priority = function(npc, w)
		return w.hasTarget and 52 or 0
	end,
})

G.Actions = Actions
G.Goals = Goals
G.Planner = RGOAP.Planner(G.Actions, 64)
