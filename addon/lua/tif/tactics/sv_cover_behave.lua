local TIF = TIF
TIF.Action = TIF.Action or {}
local Act = TIF.Action
TIF.Cover = TIF.Cover or {}
local Cover = TIF.Cover

TIF.CoverBehave = TIF.CoverBehave or {}
local CB = TIF.CoverBehave

local function yaw_dir(yaw)
	local r = math.rad(yaw)
	return Vector(math.cos(r), math.sin(r), 0)
end

local function pick_side(pt, threat)
	local dir = threat - pt.pos
	dir.z = 0
	dir:Normalize()
	local l = yaw_dir(pt.ny - 90):Dot(dir) >= yaw_dir(pt.ny + 90):Dot(dir)
	local side = l and "l" or "r"

	if pt.high then
		if pt.shootFrom == "l" or pt.shootFrom == "r" then return pt.shootFrom end
		if side == "l" and not pt.edgeL and pt.edgeR then return "r" end
		if side == "r" and not pt.edgeR and pt.edgeL then return "l" end
	end

	return side
end

local cvDebug
local function dlog(npc, ...)
	cvDebug = cvDebug or GetConVar("tif_debug")

	if cvDebug and cvDebug:GetBool() then
		TIF.Log("[cover] #", npc:EntIndex(), " ", table.concat({ ... }, ""))
	end
end

CB.Log = dlog

local function set_phase(npc, cov, phase, now)
	if cov.phase ~= phase then
		dlog(npc, cov.phase or "-", " -> ", phase, cov.high and " (high " or " (low ", cov.side or "?", ")")
	end

	cov.phase, cov.t0 = phase, now
	npc.tifAction = "cover: " .. phase
end

local function caim(npc, on)
	if npc:GetNW2Bool("tif_caim", false) ~= on then
		npc:SetNW2Bool("tif_caim", on)
	end
end

function CB.In(npc)
	return npc.tifCov ~= nil
end

function CB.Leave(npc, reason)
	local cov = npc.tifCov
	if not cov then return end

	dlog(npc, "left cover (", tostring(reason), ") in phase ", tostring(cov.phase))

	local settled = { idle = true, look = true, twitch = true }
	if cov.origin and settled[cov.phase] then
		npc.tifLastCov = { origin = cov.origin, ny = cov.ny, t = cov.t, hy = cov.hy, time = CurTime() }
	end

	if (reason == "exposed" or reason == "flanked") and cov.pt and cov.pt.key then
		Cover.Cache:Remove(cov.pt.key)
	end

	Act.Clear(npc)
	Cover.Release(npc)
	caim(npc, false)
	npc.tifCov = nil
	npc.tifBlind = false

	npc.tifAimAt, npc.tifAimFree, npc.tifMuzzle = nil, nil, nil

	if npc:GetNW2Float("tif_aim_yaw", 0) ~= 0 then
		npc:SetNW2Float("tif_aim_yaw", 0)
	end

	npc.tifHitboxPose = nil
	npc.tifCoverLeftAt = CurTime()
	npc.tifCoverLeaveReason = reason
end

function CB.Exit(npc, reason)
	if not npc.tifCov then return false end

	return CB.MW.Exit(npc, reason)
end

local function want_cover(npc, now)
	local arch = npc.tifArch
	local supp = npc.tifSupp or 0

	if now > (npc.tifCoverRollAt or 0) then
		npc.tifCoverRollAt = now + math.Rand(5, 9)
		npc.tifCoverRoll = math.random()
		dlog(npc, string.format("wants cover: %s (roll %.2f vs %.2f)", tostring(npc.tifCoverRoll < arch.coverUse + supp * 0.5),
			npc.tifCoverRoll, arch.coverUse + supp * 0.5))
	end

	return (npc.tifCoverRoll or 1) < arch.coverUse + supp * 0.5
end

CB.SetPhase, CB.Caim, CB.PickSide, CB.WantCover = set_phase, caim, pick_side, want_cover

local function find_cover(npc, threat, now, opts)
	local I = TIF.Indoor
	local avoid = {}

	for _, b in ipairs(npc.tifBadCover or {}) do
		if now - b.time < 30 then
			avoid[#avoid + 1] = b.pos
		end
	end

	opts = opts or (I and I.CoverOpts(npc)) or { radius = 650, maxTravel = 900 }
	opts.avoid = avoid

	if not opts.noManeuver and npc.tifRole == "maneuver" and npc.tifCoverCenter then
		opts.center, opts.radius, opts.maxTravel = npc.tifCoverCenter, 380, (I and I.Is(npc)) and I.COVER_MANEUVER_TRAVEL or 1600
	end

	local leashC, leashR = TIF.Squad.Leash(npc)
	if leashC and npc:GetPos():DistToSqr(leashC) > (leashR * 0.6) ^ 2 then
		opts.center = leashC
	end

	local pt, stats = Cover.Find(npc, threat, opts)
	if pt and leashC and pt.pos:DistToSqr(leashC) > leashR * leashR then
		pt = nil
		stats.outsideLeash = (stats.outsideLeash or 0) + 1
	end

	return pt, stats
end

local function acceptable(npc, pt)
	return pt ~= nil and (pt.score or -99) >= -2.5 and not (npc.tifPress and not pt.canShoot)
end

CB.PROSPECT_EVERY = 2.0
CB.PROSPECT_FRESH = 3.5

function CB.Prospect(npc, threat, now)
	local pr = npc.tifCoverProspect
	if pr and now < pr.next then return pr end
	if npc.tifCov then return pr end

	if not TIF.Budget.Take("cover_search", 1) then return pr end

	local pt, stats = find_cover(npc, threat, now, { radius = 750, maxTravel = 1000, noManeuver = true })
	if not acceptable(npc, pt) then pt = nil end

	local from = npc:GetPos()
	pr = {
		at = now, next = now + CB.PROSPECT_EVERY * math.Rand(0.9, 1.3),
		pt = pt, stats = stats, threat = Vector(threat), from = from,
		dist = pt and from:Distance(pt.pos) or nil,
	}
	npc.tifCoverProspect = pr
	return pr
end

local function usable_prospect(npc, threat, now, opts)
	local pr = npc.tifCoverProspect
	if not (pr and pr.pt) or now - pr.at > CB.PROSPECT_FRESH then return nil end
	if pr.threat:DistToSqr(threat) > 250 * 250 or pr.from:DistToSqr(npc:GetPos()) > 250 * 250 then return nil end
	if opts and opts.requireShoot and not pr.pt.canShoot then return nil end
	if Cover.Available and not Cover.Available(pr.pt, npc) then return nil end

	return pr
end

function CB.Seek(npc, threat, now, opts)
	local I = TIF.Indoor
	local pt, stats
	local pr = usable_prospect(npc, threat, now, opts)

	if pr then
		pt, stats = pr.pt, pr.stats or {}
		npc.tifCoverProspect = nil
		npc.tifNextCoverSearch = now + (I and I.SearchDelay(npc) or math.Rand(2.5, 4))
	else
		if now < (npc.tifNextCoverSearch or 0) then return false end
		if not TIF.Budget.Take("cover_search", 1) then return false end

		npc.tifNextCoverSearch = now + (I and I.SearchDelay(npc) or math.Rand(2.5, 4))
		pt, stats = find_cover(npc, threat, now, opts)
	end

	npc.tifCoverStats = stats
	npc.tifCoverSearchFailed = not acceptable(npc, pt)
	local parts = {}

	for k, v in SortedPairs(stats or {}) do
		parts[#parts + 1] = k .. "=" .. tostring(v)
	end

	dlog(npc, pr and "prospect: " or "search: ", table.concat(parts, " "), pt and string.format(" -> best %.1f %s %s", pt.score or -99,
		pt.high and "high" or "low", pt.canShoot and "shoot" or "hide") or " -> nothing")
	if npc.tifCoverSearchFailed then return false end

	Cover.Reserve(pt, npc)
	npc.tifCov = { pt = pt, origin = pt.pos, ny = pt.ny, high = pt.high, side = pick_side(pt, threat), canShoot = pt.canShoot }

	CB.MW.Prepare(npc, npc.tifCov)

	set_phase(npc, npc.tifCov, "move", now)
	TIF.Say(npc, (npc.tifSupp or 0) > 0.4 and "cover_me" or "moving", 0.35)
	return true
end

CB.PRESS_UNSEEN = 6
CB.PRESS_COOLDOWN = 10

function CB.Update(npc, c, now)
	local cov = npc.tifCov

	if not cov then
		if not c or not want_cover(npc, now) then return false end
		if not CB.Seek(npc, c.pos, now) then return false end

		cov = npc.tifCov
	end

	if npc.tifPress and not cov.goap and c and not c.visible and now - (c.seenAt or -99) > CB.PRESS_UNSEEN
		and cov.phase ~= "exit" and cov.phase ~= "move" then
		npc.tifNextCoverSearch = now + CB.PRESS_COOLDOWN
		npc.tifAction = "pressing"

		if CB.Exit(npc, "pressing") then return true end

		CB.Leave(npc, "pressing")
		return false
	end

	return CB.MW.Update(npc, c, now)
end
