local TIF = TIF
TIF.Budget = TIF.Budget or {}
local Budget = TIF.Budget
TIF.Prof = TIF.Prof or {}
local Prof = TIF.Prof

TIF.Spatial = TIF.Spatial or {}
local Spatial = TIF.Spatial
local crowdBuf = {}
TIF.Cover = TIF.Cover or {}
local C = TIF.Cover

C.HUG = 20
C.WAIST = 30
C.CHEST = 44
C.HEAD = 60
C.EDGE_STEP = 36
C.EXCLUSION = 96
C.SPREAD = 280
C.SPREAD_WEIGHT = 1.4
C.SPREAD_MAX = 2.5
C.CACHE_TIME = 20
C.MAX_TRACES = 110
C.MAX_CANDIDATES = 16

C.MASK = bit.bor(CONTENTS_SOLID, CONTENTS_MOVEABLE, CONTENTS_WINDOW, CONTENTS_GRATE)

local RDS = rtxlib.ds
C.CACHE_MAX = 512
C.Cache = C.Cache or RDS.LRU(C.CACHE_MAX)
C.Reserved = C.Reserved or {}
C.Recent = C.Recent or RDS.Ring(160)
C.RecentRays = C.RecentRays or RDS.Ring(300)

local tr, hullOut = {}, {}
local trace = { output = tr, mask = C.MASK }
local hull = { output = hullOut, mask = C.MASK, mins = Vector(-13, -13, 4), maxs = Vector(13, 13, 46) }

local VEC_WAIST = Vector(0, 0, C.WAIST)
local VEC_CHEST = Vector(0, 0, C.CHEST)
local VEC_HEAD = Vector(0, 0, C.HEAD)
local VEC_24, VEC_34, VEC_40, VEC_56, VEC_60, VEC_62, VEC_64, VEC_120 =
	Vector(0, 0, 24), Vector(0, 0, 34), Vector(0, 0, 40), Vector(0, 0, 56),
	Vector(0, 0, 60), Vector(0, 0, 62), Vector(0, 0, 64), Vector(0, 0, 120)

local math_floor, math_abs, math_max, math_min = math.floor, math.abs, math.max, math.min

local function line(a, b)
	trace.start, trace.endpos = a, b
	util.TraceLine(trace)
	return tr
end

local function blocked_before(a, b, margin)
	local t = line(a, b)
	return t.Hit and (1 - t.Fraction) * a:Distance(b) > margin
end

local function reaches(a, b, margin)
	local t = line(a, b)
	return not t.Hit or (1 - t.Fraction) * a:Distance(b) < margin
end

local flat = TIF.Flat

local yaw_dir = TIF.YawDir

local function cell_key(p, threat)
	local yaw = (threat - p):Angle().y
	local d2 = p:DistToSqr(threat)
	local band = d2 < 360000 and 0 or (d2 < 2250000 and 1 or 2)
	return math_floor(p.x / 40) .. ":" .. math_floor(p.y / 40) .. ":" .. math_floor(p.z / 64) .. ":"
		.. math_floor(((yaw + 360) % 360) / 22.5) .. ":" .. band
end

local function record(pt)
	if not TIF.Dev then return end

	C.Recent:Push(pt)
end

local function spend(traces, n)
	traces.n = traces.n + n
	return Budget.Take("cover_trace", n)
end

local function evaluate(p, threat, threatEye, traces)
	local pt = { probe = p, time = CurTime() }
	local dir = flat(threat - p)

	if not spend(traces, 1) then
		pt.reject = "budget"
		return pt
	end

	local pWaist = p + VEC_WAIST
	local w = line(pWaist, pWaist + dir * 90)
	local wallOk = w.Hit and not w.HitSky and math_abs(w.HitNormal.z) <= 0.55

	if not wallOk then
		if not spend(traces, 1) then
			pt.reject = "budget"
			return pt
		end

		local pChest = p + VEC_CHEST
		w = line(pChest, pChest + dir * 90)
		wallOk = w.Hit and not w.HitSky and math_abs(w.HitNormal.z) <= 0.55
	end

	if not wallOk then
		pt.reject = "no wall"
		return pt
	end

	local n = flat(w.HitNormal)
	if n:Dot(-dir) < 0.35 then
		pt.reject = "wall angled away"
		return pt
	end

	pt.normal = n
	pt.ny = n:Angle().y
	pt.material = IsValid(w.Entity) and (w.Entity.IsGlideVehicle and "vehicle" or "prop") or "world"
	pt.ent = IsValid(w.Entity) and w.Entity or nil

	local origin = w.HitPos + n * C.HUG
	if not spend(traces, 1) then
		pt.reject = "budget"
		return pt
	end

	local g = line(origin + VEC_24, origin - VEC_64)
	if not g.Hit then
		pt.reject = "no ground"
		return pt
	end

	origin = Vector(g.HitPos)
	pt.pos = origin

	if not IsValid(navmesh.GetNearestNavArea(origin, false, 72, false, true)) then
		pt.reject = "off navmesh"
		return pt
	end

	if not spend(traces, 1) then
		pt.reject = "budget"
		return pt
	end

	hull.start, hull.endpos = origin, origin
	local h = util.TraceHull(hull)

	if h.Hit or h.StartSolid then
		pt.reject = "no room"
		return pt
	end

	if not spend(traces, 1) then
		pt.reject = "budget"
		return pt
	end

	local oHead = origin + VEC_HEAD
	local wallBack = n * (C.HUG + 24)
	local head = line(oHead, oHead - wallBack)
	pt.high = head.Hit

	if not pt.high then
		if not spend(traces, 1) then
			pt.reject = "budget"
			return pt
		end

		local oChest = origin + VEC_CHEST
		pt.mid = line(oChest, oChest - wallBack).Hit
	end

	local tL, tR = yaw_dir(pt.ny - 90), yaw_dir(pt.ny + 90)
	local probeZ = pt.high and VEC_HEAD or VEC_WAIST

	if not spend(traces, 2) then
		pt.reject = "budget"
		return pt
	end

	local sL = origin + tL * C.EDGE_STEP + probeZ
	pt.edgeL = not line(sL, sL - wallBack).Hit
	local sR = origin + tR * C.EDGE_STEP + probeZ
	pt.edgeR = not line(sR, sR - wallBack).Hit

	if not spend(traces, 1) then
		pt.reject = "budget"
		return pt
	end

	pt.protected = blocked_before(threatEye, origin + (pt.high and VEC_56 or VEC_34), 6)

	if not pt.protected then
		pt.reject = "exposed"
		return pt
	end

	if not spend(traces, 1) then
		pt.reject = "budget"
		return pt
	end

	local target = threat + VEC_40
	if not pt.high then
		pt.canShoot = reaches(origin + VEC_62, target, 40)
		pt.shootFrom = "over"
	else
		local side = tL:Dot(dir) >= tR:Dot(dir) and "l" or "r"
		local edge = side == "l" and pt.edgeL or pt.edgeR

		if not edge then
			side = side == "l" and "r" or "l"
			edge = side == "l" and pt.edgeL or pt.edgeR
		end

		if edge then
			local t = side == "l" and tL or tR
			pt.canShoot = reaches(origin + t * 40 + VEC_60, target, 40)
			pt.shootFrom = side
		else
			pt.canShoot = false
		end
	end

	return pt
end

local COVER_CLASSES = { prop_physics = true, prop_physics_multiplayer = true, prop_dynamic = true, prop_dynamic_override = true }

function C.IsCoverEntity(ent)
	if not IsValid(ent) then return false end
	if ent.IsGlideVehicle or ent.tifCover then return true end
	if not COVER_CLASSES[ent:GetClass()] then return false end

	local mins, maxs = ent:OBBMins(), ent:OBBMaxs()
	local h = maxs.z - mins.z
	local w = math.max(maxs.x - mins.x, maxs.y - mins.y)
	return h >= 28 and w >= 20
end

local function crowd_penalty(npc, pos)
	local spread, pen, stacked = C.SPREAD, 0, false
	local near, n = Spatial.Near(pos, spread, crowdBuf, Spatial.SOLDIER)

	for i = 1, n do
		local other = near[i]
		if other ~= npc then
			local d = other:GetPos():Distance(pos)
			if d < spread then
				pen = pen + (1 - d / spread)
				stacked = stacked or d < 80
			end
		end
	end

	for _, r in pairs(C.Reserved) do
		if r.npc ~= npc and IsValid(r.npc) then
			local d = r.pos:Distance(pos)
			if d < spread then
				pen = pen + (1 - d / spread)
			end
		end
	end

	return math.min(C.SPREAD_MAX, pen * C.SPREAD_WEIGHT) + (stacked and 2 or 0)
end

local function too_close_to_reserved(pos, npc)
	for _, r in pairs(C.Reserved) do
		if r.npc ~= npc and IsValid(r.npc) and r.pos:DistToSqr(pos) < C.EXCLUSION * C.EXCLUSION then
			return true
		end
	end

	return false
end

function C.Available(pt, npc)
	local r = pt.key and C.Reserved[pt.key]
	if r and r.npc ~= npc and IsValid(r.npc) then return false end

	return not too_close_to_reserved(pt.pos, npc)
end

local function score(pt, npc, threat)
	local arch = npc.tifArch
	local s = pt.canShoot and 3 or 0.3

	local d = pt.pos:Distance(threat)
	local lo, hi = arch.prefRange[1], arch.prefRange[2]
	local off = d < lo and lo - d or (d > hi and d - hi or 0)
	s = s - off / 400

	local travel = npc:GetPos():Distance(pt.pos)
	s = s - travel / 350

	if pt.high and pt.canShoot then
		s = s + 0.4
	end

	if pt.material == "vehicle" then
		s = s - 0.3
	end

	if pt.ent and pt.ent.tifCover then
		s = s + 1.5
	end

	if pt.source == "ain_hint" then
		s = s + 0.6
	elseif pt.source == "ain" then
		s = s + 0.2
	end

	local to = flat(pt.pos - npc:GetPos())
	if travel > 120 and to:Dot(flat(threat - npc:GetPos())) > 0.6 then
		s = s - (1 - arch.aggression) * 1.2
	end

	s = s - crowd_penalty(npc, pt.pos)

	if TIF.GOAP and TIF.GOAP.KillzonesEnabled() then
		local kzPen = TIF.GOAP.KillzonePenalty(TIF.FactionOf(npc), pt.pos, CurTime())
		if kzPen < 0 then
			s = s + kzPen
		end
	end

	return s
end

local octreeScratch = {}

local function evaluate_baked(spot, threat, threatEye, traces)
	local pt = {
		pos = spot.pos,
		normal = spot.normal,
		ny = spot.ny,
		high = spot.high,
		mid = spot.mid,
		edgeL = spot.edgeL,
		edgeR = spot.edgeR,
		material = spot.material,
		ent = spot.ent,
		source = spot.source,
		key = spot.key,
		time = CurTime(),
		threat = Vector(threat),
	}

	if not spend(traces, 1) then
		pt.reject = "budget"
		return pt
	end

	pt.protected = blocked_before(threatEye, pt.pos + (pt.high and VEC_56 or VEC_34), 6)
	if not pt.protected then
		pt.reject = "exposed"
		return pt
	end

	if not spend(traces, 1) then
		pt.reject = "budget"
		return pt
	end

	local dir = flat(threat - pt.pos)
	local target = threat + VEC_40
	if not pt.high then
		pt.canShoot = reaches(pt.pos + VEC_62, target, 40)
		pt.shootFrom = "over"
	else
		local tL, tR = yaw_dir(pt.ny - 90), yaw_dir(pt.ny + 90)
		local side = tL:Dot(dir) >= tR:Dot(dir) and "l" or "r"
		local edge = side == "l" and pt.edgeL or pt.edgeR

		if not edge then
			side = side == "l" and "r" or "l"
			edge = side == "l" and pt.edgeL or pt.edgeR
		end

		if edge then
			local t = side == "l" and tL or tR
			pt.canShoot = reaches(pt.pos + t * 40 + VEC_60, target, 40)
			pt.shootFrom = side
		else
			pt.canShoot = false
		end
	end

	return pt
end

local function is_avoided(avoid, pos)
		for i = 1, #avoid do
			if avoid[i]:DistToSqr(pos) < 64 * 64 then return true end
		end
		return false
end

C.RANK_MAX = 14
local rankPool, rankOut = {}, {}

local function rank_insert(n, spot, pre)
	if n >= C.RANK_MAX and pre <= rankOut[n].pre then return n end

	local slot
	if n < C.RANK_MAX then
		n = n + 1
		slot = rankPool[n] or {}
		rankPool[n] = slot
	else
		slot = rankOut[n]
	end

	slot.spot, slot.pre = spot, pre
	local i = math_min(n, C.RANK_MAX)
	while i > 1 and rankOut[i - 1].pre < pre do
		rankOut[i] = rankOut[i - 1]
		i = i - 1
	end

	rankOut[i] = slot
	return n
end

local function rank_baked(npc, threat, center, radius, npcPos, maxTravel2, avoid, closer2)
	local CM = TIF.CoverMap
	local found, count = CM.Query(center, radius, octreeScratch)
	local n, total = 0, 0
	local arch = npc.tifArch
	local lo, hi = arch.prefRange[1], arch.prefRange[2]

	for i = 1, count do
		local spot = found[i]
		found[i] = nil

		if spot and spot.pos:DistToSqr(threat) > 120 * 120
			and (not maxTravel2 or npcPos:DistToSqr(spot.pos) <= maxTravel2)
			and (not closer2 or spot.pos:DistToSqr(threat) <= closer2)
			and not is_avoided(avoid, spot.pos)
			and not too_close_to_reserved(spot.pos, npc) then
			local dir = flat(threat - spot.pos)
			local dot = spot.normal:Dot(-dir)
			if dot >= 0.35 then
				local d = spot.pos:Distance(threat)
				local off = d < lo and (lo - d) or (d > hi and (d - hi) or 0)
				local travel = npcPos:Distance(spot.pos)
				local pre = dot * 1.5 - off / 400 - travel / 350
					+ ((not spot.high or spot.edgeL or spot.edgeR) and 1.2 or 0)
					+ (spot.source == "ain_hint" and 0.6 or (spot.source == "ain" and 0.2 or 0))
				total = total + 1
				n = rank_insert(n, spot, pre)
			end
		end
	end

	for i = #rankOut, n + 1, -1 do
		rankOut[i] = nil
	end

	return rankOut, total
end

local function search_baked(npc, threat, threatEye, ranked, total, traces, stats, opts)
	local best, bestScore, tested, bakedUsable = nil, nil, 0, 0
	stats.baked = total

	local limit = math_min(#ranked, 14)
	for i = 1, limit do
		if traces.n >= C.MAX_TRACES then break end
		tested = tested + 1
		local pt = evaluate_baked(ranked[i].spot, threat, threatEye, traces)
		record(pt)

		local why = pt.reject or "usable"
		stats[why] = (stats[why] or 0) + 1

		if not pt.reject and (not opts.requireShoot or pt.canShoot) then
			bakedUsable = bakedUsable + 1
			local s = score(pt, npc, threat)
			pt.score = s
			if not bestScore or s > bestScore then
				best, bestScore = pt, s
			end
		elseif not pt.reject and opts.requireShoot and not pt.canShoot then
			stats.no_shoot = (stats.no_shoot or 0) + 1
		end
	end

	return best, bestScore, tested, bakedUsable
end

local function wall_probes(threat, center, radius, traces, now, seen)
	local probes = {}
	local function add_probe(p, z)
		p.z = z
		local k = math.floor(p.x / 32) .. ":" .. math.floor(p.y / 32)

		if not seen[k] then
			seen[k] = true
			probes[#probes + 1] = p
		end
	end

	local function fan(origin, yawCenter, spread, count, len)
		local low, high = origin + Vector(0, 0, C.WAIST), origin + Vector(0, 0, C.CHEST)

		len = math.min(len, math.max(80, origin:Distance(threat) - 40))

		for i = 0, count - 1 do
			if traces.n >= C.MAX_TRACES * 0.45 then return end

			local yaw = yawCenter + (count == 1 and 0 or (i / (count - 1) - 0.5) * spread)
			local dir = Vector(math.cos(math.rad(yaw)), math.sin(math.rad(yaw)), 0)

			local start = (i % 2 == 0) and low or high
			traces.n = traces.n + 1
			if not Budget.Take("cover_trace", 1) then return end

			local h = line(start, start + dir * len)
			local hit = Vector(h.HitPos)
			local face = flat(h.HitNormal)
			local toThreatHere = flat(threat - hit)
			local solid = h.Hit and not h.StartSolid and not h.HitSky and math_abs(h.HitNormal.z) < 0.55 and h.Fraction > 0.02
			local ok = solid and face:Dot(toThreatHere) <= 0.1

			if TIF.Dev then
				C.RecentRays:Push({ a = Vector(start), b = hit, kind = ok and 1 or (solid and 2 or 0), time = now })
			end

			if ok then
				add_probe(hit - toThreatHere * (C.HUG - 4), origin.z)
			end
		end
	end

	local toThreat = (threat - center):Angle().y

	fan(center, toThreat, 200, 18, radius)
	local fwd, side = yaw_dir(toThreat), yaw_dir(toThreat + 90)

	for _, off in ipairs({ side * radius * 0.45, -side * radius * 0.45, fwd * radius * 0.35 }) do
		local o = center + off
		local g = spend(traces, 1) and line(o + Vector(0, 0, 40), o - Vector(0, 0, 120))

		if g and g.Hit and not g.StartSolid then
			fan(Vector(g.HitPos), toThreat, 110, 6, radius * 0.6)
		end
	end

	table.sort(probes, function(a, b) return a:DistToSqr(center) < b:DistToSqr(center) end)

	return probes
end

local function prop_probes(threat, threatEye, center, radius, npcPos, maxTravel2, traces, seen)
	local toT = flat(threat - center)
	local propProbes = {}

	if spend(traces, 1) then
		local from = npcPos + VEC_40
		local lf = line(from, threatEye)
		local d = lf.Hit and not lf.StartSolid and lf.Fraction * from:Distance(threatEye) or 0

		if d > 90 and (not maxTravel2 or d * d <= maxTravel2) and lf.HitPos:DistToSqr(threat) > 140 * 140 then
			local p = lf.HitPos - flat(threatEye - from) * (C.HUG - 4)
			p.z = npcPos.z
			local k = math.floor(p.x / 32) .. ":" .. math.floor(p.y / 32)

			if not seen[k] then
				seen[k] = true
				propProbes[1] = p
			end
		end
	end

	for _, ent in ipairs(ents.FindInSphere(center, radius)) do
		if C.IsCoverEntity(ent) then
			local c = ent:WorldSpaceCenter()

			if flat(c - center):Dot(toT) > -0.3 and c:DistToSqr(threat) > 120 * 120 then
				local mins, maxs = ent:OBBMins(), ent:OBBMaxs()
				local half = math.max(maxs.x - mins.x, maxs.y - mins.y) * 0.5
				local p = c - flat(threat - c) * math.min(half + C.HUG - 4, 120)
				p.z = center.z
				local k = math.floor(p.x / 32) .. ":" .. math.floor(p.y / 32)

				if not seen[k] then
					seen[k] = true
					propProbes[#propProbes + 1] = p
				end
			end
		end
	end

	table.sort(propProbes, function(a, b) return a:DistToSqr(center) < b:DistToSqr(center) end)

	return propProbes
end

local function test_probes(npc, threat, threatEye, probes, traces, stats, opts, q)
	local best, bestScore, tested = q.best, q.bestScore, q.tested
	local npcPos, maxTravel2, avoid, now = q.npcPos, q.maxTravel2, q.avoid, q.now

	for _, p in ipairs(probes) do
		if tested >= C.MAX_CANDIDATES or traces.n >= C.MAX_TRACES then break end

		tested = tested + 1
		local key = cell_key(p, threat)
		local cached = C.Cache:Get(key)
		local pt

		local fresh = cached and now - cached.time < C.CACHE_TIME and cached.threat
			and cached.threat:DistToSqr(threat) < math.max(100, 0.04 * p:Distance(threat)) ^ 2

		if fresh then
			pt = cached
			Prof.Count("cover_cache_hits", 1)
		else
			pt = evaluate(p, threat, threatEye, traces)
			pt.key = key
			pt.threat = Vector(threat)

			if pt.reject ~= "budget" then
				C.Cache:Set(key, pt)
			end

			record(pt)
		end

		local why = pt.reject or "usable"
		stats[why] = (stats[why] or 0) + 1

		if not pt.reject then
			if opts.requireShoot and not pt.canShoot then
				pt.lastReject = "no_shoot"
				stats.no_shoot = (stats.no_shoot or 0) + 1
			elseif q.closer2 and pt.pos:DistToSqr(threat) > q.closer2 then
				pt.lastReject = "not closer"
				stats.not_closer = (stats.not_closer or 0) + 1
			elseif is_avoided(avoid, pt.pos) then
				pt.lastReject = "unreachable"
				stats.unreachable = (stats.unreachable or 0) + 1
			elseif too_close_to_reserved(pt.pos, npc) then
				pt.lastReject = "taken"
			elseif maxTravel2 and npcPos:DistToSqr(pt.pos) > maxTravel2 then
				pt.lastReject = "too far"
			else
				local s = score(pt, npc, threat)
				pt.score = s

				if not bestScore or s > bestScore then
					best, bestScore = pt, s
				end
			end
		end
	end

	return best, bestScore, tested
end

function C.Find(npc, threat, opts)
	opts = opts or {}
	Prof.Begin("cover")
	local now = CurTime()
	local center = opts.center or npc:GetPos()
	local radius = opts.radius or 700
	local threatEye = threat + Vector(0, 0, 60)
	local traces = { n = 0 }
	local stats = {}

	local best, bestScore
	local tested = 0
	local npcPos = npc:GetPos()
	local maxTravel2 = opts.maxTravel and (opts.maxTravel * opts.maxTravel) or nil
	local closer2 = opts.closerThan and (opts.closerThan * opts.closerThan) or nil
	local avoid = opts.avoid or {}

	local bakedUsable = 0
	local CM = TIF.CoverMap
	if CM and CM.Enabled and CM.Enabled() and CM.Query then
		local ranked, total = rank_baked(npc, threat, center, radius, npcPos, maxTravel2, avoid, closer2)
		best, bestScore, tested, bakedUsable = search_baked(npc, threat, threatEye, ranked, total, traces, stats, opts)
	end

	local seen = {}
	local probes, propProbes = {}, {}
	if not best or not best.canShoot or bakedUsable < 3 then
		probes = wall_probes(threat, center, radius, traces, now, seen)
		propProbes = prop_probes(threat, threatEye, center, radius, npcPos, maxTravel2, traces, seen)
	end

	stats.props = #propProbes

	for _, p in ipairs(probes) do
		propProbes[#propProbes + 1] = p
	end

	probes = propProbes

	local q = { best = best, bestScore = bestScore, tested = tested, npcPos = npcPos, maxTravel2 = maxTravel2, avoid = avoid, now = now,
		closer2 = closer2 }
	best, bestScore, tested = test_probes(npc, threat, threatEye, probes, traces, stats, opts, q)

	Prof.Count("cover_searches", 1)
	Prof.Count("cover_traces", traces.n)
	Prof.End()

	if best then
		best.chosenBy, best.chosenAt = npc, now
	end

	stats.obstacles, stats.tested, stats.traces = #probes, tested, traces.n
	C.LastStats = stats
	return best, stats
end

function C.StillGood(pt, threat)
	if not Budget.Take("trace", 1) then return true end

	if not blocked_before(threat + VEC_60, pt.pos + (pt.high and VEC_56 or VEC_34), 6) then
		return false, "exposed"
	end

	local dir = flat(threat - pt.pos)
	if pt.normal:Dot(-dir) < 0.25 then return false, "flanked" end

	return true
end

function C.Reserve(pt, npc)
	C.Release(npc)
	C.Reserved[pt.key] = { npc = npc, pos = pt.pos }
	npc.tifCoverKey = pt.key
end

function C.Release(npc)
	local k = npc.tifCoverKey
	if k and C.Reserved[k] and C.Reserved[k].npc == npc then
		C.Reserved[k] = nil
	end

	npc.tifCoverKey = nil
end

timer.Create("tif_cover_gc", 5, 0, function()
	for k, r in pairs(C.Reserved) do
		if not IsValid(r.npc) or r.npc.tifDead then
			C.Reserved[k] = nil
		end
	end
end)

hook.Add("PostCleanupMap", "tif_cover_reset", function()
	C.Cache:Clear()
	C.Reserved = {}
end)
