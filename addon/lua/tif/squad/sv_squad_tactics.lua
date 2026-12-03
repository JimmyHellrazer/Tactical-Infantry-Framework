

local TIF = TIF
local AW = TIF.AWARE
TIF.Squad = TIF.Squad or {}
local SQ = TIF.Squad
TIF.Move = TIF.Move or {}
local Move = TIF.Move

TIF.SquadTactics = TIF.SquadTactics or {}
local ST = TIF.SquadTactics

ST.BOUND_STEP = 450
ST.BOUND_TIMEOUT = 14
ST.BOUND_MIN = 3
ST.ARRIVE = 130
ST.FLANK_DIST = 650
ST.FLANK_STILL = 8
ST.FLANK_COOLDOWN = 25

ST.PUSH_ON_WAY = 0.35
ST.PUSH_QUIET = 5
ST.PUSH_ARRIVED = 350

local ALWAYS_BASE = { support = true, marksman = true, leader = true }
local ALWAYS_MANEUVER = { assault = true, breacher = true }

local function flat(v)
	local f = Vector(v.x, v.y, 0)
	f:Normalize()
	return f
end

local THREAT_STICK = 6
local function squad_threat(sq, now)
	local cur = sq.threatEnt and sq.knowledge[sq.threatEnt]
	if cur and TIF.IsLiveCombatant(sq.threatEnt) and now - cur.time < THREAT_STICK then
		return cur
	end

	local best, bestT, bestEnt
	for ent, k in pairs(sq.knowledge) do
		if TIF.IsLiveCombatant(ent) and (not bestT or k.time > bestT) then
			best, bestT, bestEnt = k, k.time, ent
		end
	end

	sq.threatEnt = bestEnt
	return best
end

local function engaged_count(members)
	local n = 0
	for _, m in ipairs(members) do
		if m.tifAware == AW.ENGAGED or m.tifAware == AW.ALERTED then
			n = n + 1
		end
	end

	return n
end

local function centroid(members)
	local c = Vector()
	for _, m in ipairs(members) do
		c:Add(m:GetPos())
	end

	return c / math.max(1, #members)
end

local function set_role(m, role, goal)
	m.tifRole = role
	m.tifCoverCenter = goal
	local r = role or ""

	if m:GetNW2String("tif_role", "") ~= r then
		m:SetNW2String("tif_role", r)
	end

	local g = goal or vector_origin
	if m:GetNW2Vector("tif_mgoal", vector_origin):DistToSqr(g) > 16 then
		m:SetNW2Vector("tif_mgoal", g)
	end
end

local function assign_groups(sq, members)
	local a, b = {}, {}
	local flip = false

	for _, m in ipairs(members) do
		local arch = m.tifArchId
		if ALWAYS_BASE[arch] then
			a[#a + 1] = m
		elseif ALWAYS_MANEUVER[arch] then
			b[#b + 1] = m
		else
			if flip then
				a[#a + 1] = m
			else
				b[#b + 1] = m
			end

			flip = not flip
		end
	end

	if (#a == 0 or #b == 0) and #members >= 2 then
		a, b = {}, {}

		for i, m in ipairs(members) do
			if i % 2 == 0 then
				a[#a + 1] = m
			else
				b[#b + 1] = m
			end
		end
	end

	sq.groupA, sq.groupB = a, b
end

local function clear_roles(sq, members)
	for _, m in ipairs(members) do
		set_role(m, nil, nil)
	end

	sq.tactic = nil
end

local function snap(p)
	return Move.Snap(p)
end

local function flank_point(sq, from, threat)
	local dir = flat(threat - from)
	local perp = Vector(-dir.y, dir.x, 0)
	local sides = { 1, -1 }

	if math.random() < 0.5 then
		sides = { -1, 1 }
	end

	for _, s in ipairs(sides) do
		local p = snap(threat - dir * ST.FLANK_DIST * 0.4 + perp * s * ST.FLANK_DIST)
		if p and p:DistToSqr(threat) > 300 * 300 then return p, s end
	end

	return nil
end

local function start_bound(sq, members, threat, now)
	assign_groups(sq, members)
	if #sq.groupA == 0 or #sq.groupB == 0 then return false end

	sq.tactic = { kind = "bound", moving = "B", started = now }
	return true
end

local function advance_goal(group, threat, obj)
	local c = centroid(group)
	if obj then
		local dT, dO = flat(threat - c), flat(obj - c)
		if dT:Dot(dO) < ST.PUSH_ON_WAY then
			local step = math.min(ST.BOUND_STEP, c:Distance(obj) * 0.5)
			return snap(c + dO * step) or c
		end
	end

	local d = c:Distance(threat)
	local step = math.min(ST.BOUND_STEP, d * 0.45)
	return snap(c + flat(threat - c) * step) or c
end

local function prune(list)
	if not list then return {} end

	local out = {}
	for _, m in ipairs(list) do
		if IsValid(m) and not m.tifDead and m.tifSquad then
			out[#out + 1] = m
		end
	end

	return out
end

local function all_base(members)
	for _, m in ipairs(members) do
		set_role(m, "base", nil)
	end
end

local function end_withdraw_hold(sq, now)
	if sq.withdrawHoldUntil and now > sq.withdrawHoldUntil then
		local prev = sq.preWithdrawOrder
		sq.withdrawHoldUntil, sq.preWithdrawOrder = nil, nil

		if sq.order.kind == "hold" and sq.order.time and sq.order.time < now - 29 then
			if prev then
				sq.order = prev
				prev.time, prev.i = now, nil
				SQ.Publish(sq)
			else
				SQ.SetOrder(sq, "free")
			end

			SQ.Log(sq, "hold after withdraw over: back to ", prev and prev.kind or "free")
		end
	end
end

local function search_plan(sq, members, now)
	local searching, fresh = {}, nil
	for _, m in ipairs(members) do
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
end

local function consider_withdraw(sq, members, threat, playerLed, now)
	local t0 = sq.tactic

	if not playerLed and (not t0 or t0.kind ~= "withdraw") and now > (sq.nextWithdraw or 0) then
		local enemies = 0
		for ent, kk in pairs(sq.knowledge) do
			if TIF.IsLiveCombatant(ent) and now - kk.time < 10 then
				enemies = enemies + 1
			end
		end

		local supp = 0
		for _, m in ipairs(members) do
			supp = supp + (m.tifSupp or 0)
		end

		supp = supp / #members

		local lost = sq.peakSize >= 3 and #members <= sq.peakSize * 0.5
		local beaten = lost and (enemies >= #members or #members <= sq.peakSize / 3)

		local pinned = supp > 0.8 and (#members < sq.peakSize or enemies > #members)

		local spent = TIF.Morale and TIF.Morale.Enabled() and TIF.Morale.SquadAverage(sq) < 0.3
		if beaten or pinned or spent then
			local from0 = centroid(members)
			local away = flat(from0 - threat)
			local goal = snap(from0 + away * 700) or snap(from0 + away * 400)

			if goal then
				sq.tactic = { kind = "withdraw", goal = goal, started = now }
				sq.nextWithdraw = now + 60
				SQ.Log(sq, "withdrawing: ", #members, "/", sq.peakSize, " left, ", enemies, " enemies, suppression ", string.format("%.2f", supp))
				TIF.Say(members[1], "retreat", 1)
			end
		end
	end
end

local function run_withdraw(sq, members, threat, now)
	if sq.tactic and sq.tactic.kind == "withdraw" then
		local w = sq.tactic
		local arrived = 0

		for _, m in ipairs(members) do
			if m:GetPos():DistToSqr(w.goal) < 220 * 220 then
				arrived = arrived + 1
			end
		end

		if arrived >= math.ceil(#members * 0.6) or now - w.started > 18 then
			sq.preWithdrawOrder = sq.preWithdrawOrder or sq.order
			sq.withdrawHoldUntil = now + 30
			SQ.SetOrder(sq, "hold", w.goal, (threat - w.goal):Angle().y)
			sq.tactic = { kind = "hold" }
			all_base(members)
		else
			for _, m in ipairs(members) do
				set_role(m, "maneuver", w.goal)
			end
		end

		return true
	end
end

local function consider_flank(sq, members, from, threat, dist, now)
	local t = sq.tactic

	if (not t or t.kind ~= "flank") and #members >= 4 and now - (sq.threatStill or now) > ST.FLANK_STILL
		and now > (sq.nextFlank or 0) and dist > 500 then
		assign_groups(sq, members)
		local p, side = flank_point(sq, from, threat)

		if p and #sq.groupB > 0 then
			sq.tactic = { kind = "flank", goal = p, side = side, started = now }
			sq.nextFlank = now + ST.FLANK_COOLDOWN
			local speaker = sq.groupB[1]
			TIF.Say(speaker, "moving", 0.9)
			t = sq.tactic
		end
	end

	return t
end

local function run_flank(sq, members, t, now)
	local arrived = 0
	for _, m in ipairs(sq.groupB) do
		if IsValid(m) and m:GetPos():DistToSqr(t.goal) < 250 * 250 then
			arrived = arrived + 1
		end
	end

	if arrived >= math.ceil(#sq.groupB / 2) or now - t.started > ST.BOUND_TIMEOUT * 1.5 then
		sq.tactic = { kind = "engage", started = now }
		all_base(members)
		return
	end

	all_base(sq.groupA)

	for _, m in ipairs(sq.groupB) do
		set_role(m, "maneuver", t.goal)
	end
end

local function run_bound(sq, members, t, threat, dist, obj, now)
	if not t or t.kind ~= "bound" then
		if not start_bound(sq, members, threat, now) then return end

		t = sq.tactic
		t.goal = advance_goal(sq.groupB, threat, obj)
		TIF.Say(sq.groupB[1], obj and "advance" or "moving", 0.6)
	end

	local listed = #sq.groupA + #sq.groupB
	if #sq.groupA == 0 or #sq.groupB == 0 or listed ~= #members then
		assign_groups(sq, members)
	end

	local moving = t.moving == "B" and sq.groupB or sq.groupA
	local covering = t.moving == "B" and sq.groupA or sq.groupB

	local arrived = 0
	for _, m in ipairs(moving) do
		if IsValid(m) then
			local cov = m.tifCov
			local inCoverNear = cov and cov.phase ~= "move" and cov.origin:DistToSqr(t.goal) < 420 * 420

			if inCoverNear or m:GetPos():DistToSqr(t.goal) < ST.ARRIVE * ST.ARRIVE then
				arrived = arrived + 1
			end
		end
	end

	local done = (arrived >= math.ceil(#moving * 0.6) and now - t.started > ST.BOUND_MIN) or now - t.started > ST.BOUND_TIMEOUT
	if done then
		t.moving = t.moving == "B" and "A" or "B"
		t.started = now
		moving, covering = covering, moving
		t.goal = advance_goal(moving, threat, obj)
		SQ.Log(sq, "bound: group ", t.moving, " moves (", #moving, "), ", #covering, " cover; ", math.floor(dist), "u from enemy")

		if moving[1] then
			TIF.Say(moving[1], (moving[1].tifSupp or 0) > 0.3 and "cover_me" or (obj and "advance" or "moving"), 0.6)
		end

		if covering[1] then
			TIF.Say(covering[1], "suppressing", 0.5)
		end
	end

	for _, m in ipairs(covering) do
		set_role(m, "base", nil)
	end

	for _, m in ipairs(moving) do
		set_role(m, "maneuver", t.goal)
	end
end

local function plan(sq, now)
	if TIF.GOAP and TIF.GOAP.SquadEnabled() then
		return TIF.GOAP.PlanSquad(sq, now)
	end

	end_withdraw_hold(sq, now)

	sq.groupA, sq.groupB = prune(sq.groupA), prune(sq.groupB)
	local members = SQ.Members(sq)
	search_plan(sq, members, now)

	if sq.cqb then return end
	if TIF.Mounted and TIF.Mounted.Busy(sq) then return end

	if #members < 2 or engaged_count(members) == 0 then
		if sq.tactic then
			clear_roles(sq, members)
		end

		return
	end

	sq.lastContact = now
	local k = squad_threat(sq, now)

	if not k then
		if sq.tactic then
			clear_roles(sq, members)
		end

		return
	end

	local threat = k.pos
	local o = sq.order.kind
	local playerLed = IsValid(sq.leader) and sq.leader:IsPlayer()

	if not sq.threatAnchor or sq.threatAnchor:DistToSqr(threat) > 150 * 150 then
		sq.threatAnchor, sq.threatStill = Vector(threat), now
	end

	if sq.static then
		sq.tactic = { kind = "hold" }
		all_base(members)
		return
	end

	sq.peakSize = math.max(sq.peakSize or 0, #members)

	consider_withdraw(sq, members, threat, playerLed, now)
	if run_withdraw(sq, members, threat, now) then return end

	if o == "hold" or playerLed or (#members < 3 and o ~= "advance") then
		sq.tactic = { kind = "hold" }
		all_base(members)
		return
	end

	local from = centroid(members)
	local dist = from:Distance(threat)
	local minRange = 350

	if IsValid(sq.leader) and sq.leader.tifArch then
		minRange = sq.leader.tifArch.prefRange[1] + 100
	end

	local t = consider_flank(sq, members, from, threat, dist, now)
	if t and t.kind == "flank" then
		run_flank(sq, members, t, now)
		return
	end

	local obj = o == "advance" and sq.order.pos or nil
	if obj and from:DistToSqr(obj) < ST.PUSH_ARRIVED * ST.PUSH_ARRIVED then
		obj = nil
	end

	local quiet = now - (k.time or now) > ST.PUSH_QUIET
	local holdClose = not obj or (not quiet and flat(threat - from):Dot(flat(obj - from)) >= ST.PUSH_ON_WAY)

	if t and t.kind == "engage" and now - t.started < 10 and holdClose then
		return
	end

	if dist < minRange and holdClose then
		sq.tactic = { kind = "engage", started = now }
		all_base(members)
		return
	end

	run_bound(sq, members, t, threat, dist, obj, now)
end

timer.Create("tif_squad_tactics", 1, 0, function()
	if TIF.AIDisabled() then return end

	local now = CurTime()
	for _, sq in pairs(SQ.List) do
		local ok, err = pcall(plan, sq, now)
		if not ok then
			TIF.Error("Squad tactics error: ", tostring(err))
		end

		if TIF.Chatter then
			local ok2, err2 = pcall(TIF.Chatter.Tick, sq, now)
			if not ok2 then
				TIF.Error("Squad chatter error: ", tostring(err2))
			end
		end

		local kind = sq.tactic and sq.tactic.kind or ""
		if kind ~= sq.lastTacticShown then
			sq.lastTacticShown = kind
			local members = SQ.Members(sq)

			for i = 1, #members do
				local m = members[i]
				if m:GetNW2String("tif_tactic", "") ~= kind then
					m:SetNW2String("tif_tactic", kind)
				end
			end

			if SQ.Log then
				SQ.Log(sq, "tactic: ", kind == "" and "none" or kind)
			end
		end
	end
end)
