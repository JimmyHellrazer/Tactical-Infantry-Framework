local TIF = TIF

TIF.Search = TIF.Search or {}
local S = TIF.Search

S.RADIUS = 900
S.POINTS_EACH = 3
local WATCH_PREF = { marksman = 1, support = 2, leader = 3 }

local flat = TIF.Flat

local trace = { mask = MASK_SOLID_BRUSHONLY }
local function sees(a, b)
	trace.start, trace.endpos = a, b
	return not util.TraceLine(trace).Hit
end

local function watch_point(lkp, from)
	local back = flat(from - lkp)
	local best, bestD

	for _, a in ipairs(navmesh.Find(lkp, 750, 200, 200)) do
		local p = a:GetCenter()
		local d = p:Distance(lkp)
		if d > 350 and d < 750 and flat(p - lkp):Dot(back) > 0.2
			and sees(p + Vector(0, 0, 60), lkp + Vector(0, 0, 40)) then
			local score = from:DistToSqr(p)
			if not bestD or score < bestD then
				best, bestD = p, score
			end
		end
	end

	return best
end

function S.PlanSquad(sq, members, now)
	local searching, fresh = {}, nil
	for _, m in ipairs(members) do
		if m.tifAware == TIF.AWARE.SEARCHING and m.tifSearch then
			searching[#searching + 1] = m

			if not m.tifSearch.assigned then
				fresh = m.tifSearch
			end
		end
	end

	if fresh then
		S.Plan(sq, searching, fresh.pos, fresh.dir, now)
	end
end

local function try_clear(sq, searchers, lkp)
	if #searchers < 3 or sq.cqb or not TIF.Building.Indoor(lkp) or not TIF.CQB.Start(sq, lkp, true) then return false end

	for _, m in ipairs(searchers) do
		if m.tifSearch then
			m.tifSearch.assigned = true
		end
	end

	TIF.Squad.Log(sq, "search: enemy was indoors, clearing the building")
	return true
end

local function pick_watcher(searchers, lkp)
	if #searchers < 3 then return nil end

	local watcher, bestRank
	for _, m in ipairs(searchers) do
		local r = WATCH_PREF[m.tifArchId] or 9
		if not bestRank or r < bestRank then
			watcher, bestRank = m, r
		end
	end

	local watchAt = watch_point(lkp, TIF.Centroid(searchers))
	if not watchAt then return nil end

	return watcher, watchAt
end

local function split_pairs(searchers, watcher)
	local others = {}
	for _, m in ipairs(searchers) do
		if m ~= watcher then
			others[#others + 1] = m
		end
	end

	local movers, buddyOf = {}, {}
	for i = 1, #others, 2 do
		movers[#movers + 1] = others[i]
		if others[i + 1] then
			buddyOf[others[i + 1]] = others[i]
		end
	end

	return movers, buddyOf
end

local function pick_points(lkp, dir, want)
	local cands = {}
	for _, a in ipairs(navmesh.Find(lkp, S.RADIUS, 150, 150)) do
		local p = a:GetCenter()
		local d = p:Distance(lkp)

		if d > 160 then
			local score = math.random() * 0.6 + (d < 500 and 0.3 or 0)
			if dir then
				score = score + flat(p - lkp):Dot(dir) * 1.2
			end

			cands[#cands + 1] = { p = p, score = score }
		end
	end

	table.sort(cands, function(a, b) return a.score > b.score end)

	local picked = {}
	for _, c in ipairs(cands) do
		if #picked >= want then break end

		local ok = true
		for _, q in ipairs(picked) do
			if q:DistToSqr(c.p) < 220 * 220 then
				ok = false
				break
			end
		end

		if ok then
			picked[#picked + 1] = c.p
		end
	end

	return picked
end

local function search_state(m, lkp, dir, now, points, extra)
	local s = { start = (m.tifSearch and m.tifSearch.start) or now, pos = Vector(lkp), dir = dir, points = points, i = 1, assigned = true }
	for k, v in pairs(extra or {}) do
		s[k] = v
	end

	m.tifSearch = s
end

local function assign_points(movers, picked, lkp, dir, now)
	local lists = {}
	for i = 1, #movers do
		lists[i] = (i == 1) and { Vector(lkp) } or {}
	end

	for i, p in ipairs(picked) do
		local list = lists[(i - 1) % #movers + 1]
		list[#list + 1] = p
	end

	for i, m in ipairs(movers) do
		local mp = m:GetPos()
		table.sort(lists[i], function(a, b) return a:DistToSqr(mp) < b:DistToSqr(mp) end)
		search_state(m, lkp, dir, now, lists[i])
	end
end

function S.Plan(sq, searchers, lkp, dir, now)
	if #searchers == 0 or try_clear(sq, searchers, lkp) then return end

	local watcher, watchAt = pick_watcher(searchers, lkp)
	local movers, buddyOf = split_pairs(searchers, watcher)
	local picked = pick_points(lkp, dir, #movers * S.POINTS_EACH)
	assign_points(movers, picked, lkp, dir, now)

	for buddy, lead in pairs(buddyOf) do
		search_state(buddy, lkp, dir, now, {}, { follow = lead })
	end

	if watcher then
		search_state(watcher, lkp, dir, now, {}, { watch = watchAt })
	end

	TIF.Squad.Log(sq, "search: ", #movers, " searching ", #picked + 1, " points, ", table.Count(buddyOf), " covering a partner",
		watcher and ", 1 on overwatch" or "", " round ", tostring(lkp))
	TIF.Say(searchers[1], "moving", 0.4)
end
