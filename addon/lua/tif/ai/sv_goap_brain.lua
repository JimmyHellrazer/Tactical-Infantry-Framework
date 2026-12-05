local TIF = TIF
TIF.GOAP = TIF.GOAP or {}
local G = TIF.GOAP
TIF.Prof = TIF.Prof or {}
local Prof = TIF.Prof
TIF.Anim = TIF.Anim or {}
local A = TIF.Anim

local RGOAP = rtxlib.goap
local tconcat = table.concat

G.REPLAN_INTERVAL = 0.7
G.MELEE_TRY = 200
G.GOAL_HYSTERESIS = 6
G.MIN_COMMIT = 1.5
G.STALL_TIME = 4.0
G.STALL_DIST = 40

local function state_of(npc)
	local st = npc.tifGoap
	if not st then
		st = { cooldowns = {}, actionData = {} }
		npc.tifGoap = st
	end
	return st
end

local function format_debug(st, world)
	if not st.goal or not st.plan then return "" end

	local parts = {}
	for i = 1, #st.plan do
		local name = st.plan[i].name
		parts[i] = (i == st.step) and ("[" .. name .. "]") or name
	end

	local dir = world and world.squadOrder or "none"
	local extra = dir ~= "none" and (" | sq:" .. dir) or ""
	if st.covPhase then extra = extra .. " | cov:" .. st.covPhase end
	if st.stalls and st.stalls > 0 then extra = extra .. " | stalls:" .. st.stalls end
	if world and world.inKillzone then extra = extra .. " !KZ" end
	if world and world.aimedAt then extra = extra .. " !AIM" end
	if world and world.targetInCover then extra = extra .. " (entrenched)" end

	return st.goal.name .. ": " .. tconcat(parts, " -> ") .. extra
end

local function publish_debug(npc, st, world)
	if not npc.SetNW2String then return end

	if G.DebugEnabled() then
		local str = format_debug(st, world)
		if st.dbgStr ~= str then
			st.dbgStr = str
			npc:SetNW2String("tif_goap_dbg", str)
		end
	elseif st.dbgStr and st.dbgStr ~= "" then
		st.dbgStr = ""
		npc:SetNW2String("tif_goap_dbg", "")
	end
end

local function b(v) return v and 1 or 0 end

local function trace(npc, st, world, now)
	local gName = st.goal and st.plan and st.goal.name or "-"
	local aName = st.action and st.action.name or "-"
	if gName == st.logGoal and aName == st.logAct then return end

	local prevG, prevA = st.logGoal or "-", st.logAct or "-"
	st.logGoal, st.logAct = gName, aName
	if not (TIF.Event and G.LogEnabled()) then
		st.note = nil
		return
	end

	local w = world
	TIF.Event("goap", string.format(
		"#%s %s[%s] <- %s[%s] why=%s%s p=%d | vis=%d lane=%d lost=%.1f d=%d supp=%.2f hp=%.2f uf=%d aim=%d exp=%d kz=%d ammo=%d gren=%d tcov=%d cov=%s cavail=%d cd=%s sq=%s calm=%d reach=%d tgt=%s src=%s",
		npc.EntIndex and npc:EntIndex() or "?", gName, aName, prevG, prevA, tostring(st.why or "?"),
		st.note and (" (" .. st.note .. ")") or "", st.priority or 0,
		b(w.targetVisible), b(w.hasFireLane), math.min(w._lost or 0, 99), w._dist or 0, w._supp or 0, w._hpFrac or 0,
		b(w.underFire), b(w.aimedAt), b(w.exposed), b(w.inKillzone), b(w.hasAmmo), b(w.hasGrenade), b(w.targetInCover),
		tostring(npc.tifCov and npc.tifCov.phase or "-"), b(w.coverAvailable),
		w._coverDist and tostring(math.floor(w._coverDist)) or "?", tostring(w.squadOrder), b(w._recentDanger), b(w._reachable ~= false),
		tostring(w._tgt), string.gsub(tostring(w._src), " ", "_")))
	st.note = nil
end

local MOVE_ACTIONS = {
	TakeCover = true, RelocateCover = true, PushAttack = true, ReacquireTarget = true,
	FlankManeuver = true, FallbackMove = true, BreakLOS = true,
}

local function stalled(npc, st, now)
	local Move = TIF.Move
	local cov = npc.tifCov
	local trying = (Move and Move.Moving and Move.Moving(npc)) or (cov and cov.phase == "move")
	if not trying then
		st.stallPos = nil
		return false
	end

	local gap = now - (st.stallSeen or now)
	st.stallSeen = now

	local pos = npc:GetPos()
	if gap > 0.6 or not st.stallPos or pos:DistToSqr(st.stallPos) > G.STALL_DIST * G.STALL_DIST then
		st.stallPos, st.stallAt = Vector(pos), now
		return false
	end

	return now - st.stallAt >= G.STALL_TIME
end

function G.NoteBusy(npc, now)
	local st = npc.tifGoap
	if not st or st.thinkAt == now then return end

	local str = "busy: " .. tostring(npc.tifAction or "?")
	if st.busyStr ~= str then
		st.busyStr = str
		if TIF.Event and G.LogEnabled() then
			TIF.Event("goap", "#", npc.EntIndex and npc:EntIndex() or "?", " ", str, " (GOAP not running; plan was ",
				tostring(st.logGoal), "[", tostring(st.logAct), "])")
		end
	end

	if not npc.SetNW2String or not G.DebugEnabled() then return end
	if st.dbgStr ~= str then
		st.dbgStr = str
		npc:SetNW2String("tif_goap_dbg", str)
	end
end

local function finish_action(npc, st, ctx, now)
	if st.action and st.action.exit then
		st.action.exit(npc, ctx, now)
	end
	st.action = nil
	st.actionData = {}
end

local function start_step(npc, st, ctx, now)
	if st.plan and st.step <= #st.plan then
		local act = st.plan[st.step]
		st.action = act
		st.actionData = {}
		ctx.actionData = st.actionData
		ctx.goal = st.goal

		if not act.enter or act.enter(npc, ctx, now) ~= false then
			return true
		end
	end

	st.action = nil
	st.plan = nil
	return false
end

local EVADING_ACTIONS = { TakeCover = true, RelocateCover = true, BreakLOS = true, FallbackMove = true }
local EVASIVE_GOALS = { EscapeDanger = true, Fallback = true }
G.EVASIVE_GOALS = EVASIVE_GOALS

local function needs_urgent_replan(st, world)
	if not st.plan or not st.action then return "hard" end

	local evading = EVADING_ACTIONS[st.action.name] == true
	local evasiveGoal = EVASIVE_GOALS[st.goal.name] == true
	if world.inKillzone and (world.underFire or world.aimedAt) and not evading and not evasiveGoal then return "hard" end
	if not world.hasAmmo and st.goal.name ~= "ReloadSafely" and not evasiveGoal then
		return "hard"
	end
	if world.exposed and world.aimedAt and world.underFire and not evading and not evasiveGoal then
		return "hard"
	end
	if st.lastOrder ~= world.squadOrder then return "soft" end
	return nil
end

function G.Clear(npc)
	local st = npc.tifGoap
	if not st then return end

	if st.action and st.action.exit then
		st.action.exit(npc, { actionData = st.actionData or {} }, CurTime())
	end

	st.goal, st.plan, st.action, st.step = nil, nil, nil, nil
	if st.dbgStr and st.dbgStr ~= "" and npc.SetNW2String then
		st.dbgStr = ""
		npc:SetNW2String("tif_goap_dbg", "")
	end
end

local function build_world(npc, c, now)
	Prof.Begin("goap_world")
	local world = G.BuildWorld(npc, c, now)
	world.advancedCover = world.squadOrder ~= "advance" or npc.tifAdvanceDone == true
	Prof.End()
	return world
end

local function choose(world, npc)
	Prof.Begin("goap_plan")
	local goal, plan, cost, prio = RGOAP.Choose(G.Planner, G.Goals, world, npc)
	Prof.End()
	return goal, plan, cost, prio
end

function G.Think(npc, c, awareState, now)
	if Prof then Prof.Begin("goap") end

	local f = npc.tifFire
	npc.tifMode = A.MODE_AIM
	f.target = c.ent

	if TIF.Shield and TIF.Shield.Try(npc, c, now) then
		if Prof then Prof.End() end
		return
	end
	if TIF.MeleeMW and c.visible and npc:GetPos():DistToSqr(c.pos) < G.MELEE_TRY * G.MELEE_TRY and TIF.MeleeMW.Try(npc, c, now) then
		if Prof then Prof.End() end
		return
	end
	if TIF.Launcher and TIF.Launcher.Consider(npc, c, now) then
		if Prof then Prof.End() end
		return
	end
	if TIF.RVB and TIF.RVB.Consider(npc, c, now) then
		if Prof then Prof.End() end
		return
	end
	if TIF.GrenadeMW and npc.tifThrow and TIF.GrenadeMW.OpenThink(npc, now) then
		if Prof then Prof.End() end
		return
	end
	if TIF.BipodMW and npc.tifBipod and TIF.BipodMW.Update(npc, c, now) then
		if Prof then Prof.End() end
		return
	end

	local st = state_of(npc)
	local world = build_world(npc, c, now)
	local ctx = { c = c, world = world, aware = awareState, actionData = st.actionData }

	local urgent = needs_urgent_replan(st, world)
	local periodic = now >= (st.nextReplan or 0)

	if urgent or periodic then
		st.nextReplan = now + G.REPLAN_INTERVAL * TIF.Difficulty.Get(npc, "replan") * TIF.Style.Get("replan")
		local bestGoal, bestPlan, _, bestPrio = choose(world, npc)

		local curPrio = 0
		if st.goal and st.plan then
			curPrio = type(st.goal.priority) == "function" and st.goal.priority(npc, world) or st.goal.priority
		end

		local committed = st.goal and st.plan and curPrio > 0 and now - (st.goalSince or 0) < G.MIN_COMMIT * TIF.Style.Get("commit")
		local better = bestGoal and bestGoal ~= st.goal and bestPrio >= curPrio + G.GOAL_HYSTERESIS * TIF.Style.Get("hysteresis")
		local shouldSwitch
		if not st.plan or not st.goal or curPrio <= 0 then
			shouldSwitch = true
		elseif bestGoal == st.goal then
			shouldSwitch = false
		elseif urgent == "hard" then
			shouldSwitch = true
		else
			shouldSwitch = better and not committed
		end
		st.lastOrder = world.squadOrder

		if shouldSwitch and bestGoal and bestPlan then
			if bestGoal ~= st.goal then
				st.goalSince = now
			end
			if st.plan and st.goal then
				st.why = urgent or "better"
			elseif not st.why or st.why == "better" or st.why == "hard" or st.why == "soft" then
				st.why = "noplan"
			end
			finish_action(npc, st, ctx, now)
			st.goal = bestGoal
			st.priority = bestPrio
			st.plan = bestPlan
			st.step = 1
			st.lastOrder = world.squadOrder

			if not start_step(npc, st, ctx, now) then
				local retryGoal, retryPlan, _, retryPrio = choose(world, npc)
				if retryGoal and retryPlan then
					st.goal, st.priority, st.plan, st.step = retryGoal, retryPrio, retryPlan, 1
					start_step(npc, st, ctx, now)
				end
			end
		end
	end

	st.thinkAt = now
	st.busyStr = nil
	st.covPhase = npc.tifCov and npc.tifCov.phase or nil

	if st.action and MOVE_ACTIONS[st.action.name] and stalled(npc, st, now) then
		local name = st.action.name
		local cov = npc.tifCov
		if TIF.Move and TIF.Move.Stop then TIF.Move.Stop(npc) end

		if cov and cov.phase == "move" then
			npc.tifBadCover = npc.tifBadCover or {}
			npc.tifBadCover[#npc.tifBadCover + 1] = { pos = cov.origin, time = now }
			TIF.CoverBehave.Leave(npc, "goap stalled")
		end

		G.MarkActionFailed(npc, name, 4.0, now)
		finish_action(npc, st, ctx, now)
		st.plan, st.stallPos = nil, nil
		st.why = "stall:" .. name
		st.stalls = (st.stalls or 0) + 1

		if TIF.Event then
			TIF.Event("goap", "stalled in ", name, ", replanning: ", npc.EntIndex and npc:EntIndex() or "?")
		end

		local g2, p2, _, pr2 = choose(world, npc)
		if g2 and p2 then
			if g2 ~= st.goal then st.goalSince = now end
			st.goal, st.priority, st.plan, st.step = g2, pr2, p2, 1
			start_step(npc, st, ctx, now)
		end
	end

	if st.goal and (EVASIVE_GOALS[st.goal.name] or (st.action and st.action.name == "BreakLOS")) then
		st.lastEvadeAt = now
	end

	if st.action then
		ctx.actionData = st.actionData
		ctx.goal = st.goal
		npc.tifAction = "goap: " .. (st.goal and st.goal.name or "?") .. " [" .. st.action.name .. "]"
		local status = st.action.tick and st.action.tick(npc, ctx, now) or "done"

		if status == "done" then
			st.why = "done:" .. st.action.name
			finish_action(npc, st, ctx, now)
			st.step = (st.step or 1) + 1
			if not start_step(npc, st, ctx, now) then
				st.nextReplan = 0
			end
		elseif status == "fail" then
			st.why = "fail:" .. st.action.name
			finish_action(npc, st, ctx, now)
			st.plan = nil
			st.nextReplan = 0
		end

		if not st.action then
			local g2, p2, _, pr2 = choose(world, npc)
			if g2 and p2 then
				if g2 ~= st.goal then st.goalSince = now end
				st.goal, st.priority, st.plan, st.step = g2, pr2, p2, 1
				st.lastOrder = world.squadOrder
				if start_step(npc, st, ctx, now) then
					st.nextReplan = now + G.REPLAN_INTERVAL * TIF.Difficulty.Get(npc, "replan") * TIF.Style.Get("replan")
				end
			end
		end
	else
		npc.tifAction = "goap: idle"
		npc.tifFire.want = false
		npc.tifFace = c.pos + Vector(0, 0, 40)
	end

	trace(npc, st, world, now)
	publish_debug(npc, st, world)

	if Prof then Prof.End() end
end
