local TIF = TIF
TIF.Action = TIF.Action or {}
local Act = TIF.Action
local AW = TIF.AWARE

TIF.SearchMW = TIF.SearchMW or {}
local S = TIF.SearchMW

S.LOOP_FOR = { 2.5, 4.5 }
S.PREFER = { under = 3, under_low = 3, over = 2.5, down = 2.5, high = 1.5 }
S.LKP = { "mwg_lkp_1", "mwg_lkp_2", "mwg_lkp_3", "mwg_lkp_4" }
S.LKP_CHANCE = 0.4
S.LKP_PAD = 24

local function yaw_dir(y)
	local r = math.rad(y)
	return Vector(math.cos(r), math.sin(r), 0)
end

local function trace(a, b, skip)
	return util.TraceLine({ start = a, endpos = b, mask = MASK_SOLID, filter = function(x)
		return x ~= skip and not (x:IsNPC() or x:IsNextBot() or x:IsPlayer())
	end })
end

function S.Use(npc)
	return npc.tifHomeHost ~= nil and TIF.Rig.Clip("mwl_around_loop", npc.tifHomeHost) ~= nil
end

local function has(npc, kind)
	return TIF.Rig.Clip("mwl_" .. kind .. "_loop", npc.tifHomeHost) ~= nil
end

function S.Find(npc, hint)
	local out = {}
	local base = npc:GetPos()

	for i = 0, 7 do
		local yaw = i * 45
		local d = yaw_dir(yaw)
		local mid = trace(base + Vector(0, 0, 30), base + Vector(0, 0, 30) + d * 60, npc)

		if mid.Hit and math.abs(mid.HitNormal.z) < 0.5 then
			local dist = mid.Fraction * 60
			local high = trace(base + Vector(0, 0, 62), base + Vector(0, 0, 62) + d * (dist + 80), npc)
			local low = trace(base + Vector(0, 0, 12), base + Vector(0, 0, 12) + d * (dist + 25), npc)
			local gap = trace(base + Vector(0, 0, 4), base + Vector(0, 0, 4) + d * (dist + 30), npc)

			if not low.Hit and not high.Hit then
				out[#out + 1] = { kind = "under", yaw = yaw }
			elseif low.Hit and not gap.Hit then
				out[#out + 1] = { kind = "under_low", yaw = yaw }
			elseif not high.Hit then
				out[#out + 1] = { kind = "over", yaw = yaw }
			end
		else
			local p = base + d * 50
			local g = trace(p + Vector(0, 0, 20), p - Vector(0, 0, 120), npc)

			if not g.Hit then
				out[#out + 1] = { kind = "down", yaw = yaw }
			end
		end
	end

	local up = trace(base + Vector(0, 0, 64), base + Vector(0, 0, 400), npc)
	if not up.Hit or up.HitSky then
		local y = hint or npc:GetAngles().y
		local tall = trace(base + Vector(0, 0, 220), base + Vector(0, 0, 220) + yaw_dir(y) * 500, npc)

		if tall.Hit and not tall.HitSky then
			out[#out + 1] = { kind = "high", yaw = y }
		end
	end

	local ok = {}
	for _, f in ipairs(out) do
		if has(npc, f.kind) then
			ok[#ok + 1] = f
		end
	end

	return ok
end

local function choose(npc, list, hint)
	local total, w = 1, {}
	for i, f in ipairs(list) do
		local k = S.PREFER[f.kind] or 1
		if hint then
			k = k * (1.5 - math.abs(math.AngleDifference(f.yaw, hint)) / 180)
		end

		w[i] = k
		total = total + k
	end

	local r = math.random() * total
	for i, f in ipairs(list) do
		r = r - w[i]
		if r <= 0 then return f end
	end

	return { kind = "around", yaw = hint or npc:GetAngles().y }
end

function S.Look(npc, now, hint)
	if not S.Use(npc) or npc.tifLook or npc.tifAct or npc.tifCov or npc.tifProne or npc.tifVeh then
		return false
	end

	local f = choose(npc, S.Find(npc, hint), hint)
	local d = Act.Play(npc, "mwl_" .. f.kind .. "_enter", { root = true, to = { pos = npc:GetPos(), yaw = f.yaw } })
	if not d then return false end

	npc.tifLook = { kind = f.kind, phase = "enter", untilT = now + d, yaw = f.yaw }
	npc.tifAction = "search: look " .. f.kind
	return true
end

local lkpTr = { mins = Vector(-14, -14, 8), maxs = Vector(14, 14, 64), mask = MASK_NPCSOLID }

function S.Lkp(npc, now, yaw)
	if npc.tifLook or npc.tifAct or npc.tifCov or npc.tifProne or npc.tifVeh then return false end
	if math.random() > S.LKP_CHANCE then return false end

	local host = npc.tifHomeHost
	local pos = npc:GetPos()
	local dir = yaw_dir(yaw)
	local fits = {}

	for _, name in ipairs(S.LKP) do
		local c = host and TIF.Rig.Clip(name, host)

		if c and c.move then
			local dist = math.sqrt(c.move[1] ^ 2 + c.move[2] ^ 2)
			lkpTr.start, lkpTr.endpos, lkpTr.filter = pos, pos + dir * (dist + S.LKP_PAD), npc

			if not util.TraceHull(lkpTr).Hit then
				fits[#fits + 1] = name
			end
		end
	end

	if #fits == 0 then return false end

	local name = fits[math.random(#fits)]
	npc:SetAngles(Angle(0, yaw, 0))
	local d = Act.Play(npc, name, { root = true, clear = true })
	if not d then return false end

	npc.tifLook = { kind = "lkp", phase = "lkp", untilT = now + d, yaw = yaw, name = name }
	npc.tifAction = "search: moving up to the last known position"
	return true
end

local function stop(npc)
	npc.tifLook = nil
	local a = npc.tifAct

	if a and a.name and (string.sub(a.name, 1, 4) == "mwl_" or string.sub(a.name, 1, 8) == "mwg_lkp_") then
		Act.Clear(npc)
	end
end

S.Stop = stop

function S.Busy(npc, now)
	local l = npc.tifLook
	if not l then return false end

	local a = npc.tifAct

	if l.kind == "lkp" then
		if npc.tifAware == AW.ENGAGED or not a or a.name ~= l.name or now >= l.untilT then
			stop(npc)
			return false
		end

		TIF.Move.Stop(npc)
		return true
	end

	if npc.tifAware == AW.ENGAGED or not a or string.sub(a.name or "", 1, 4) ~= "mwl_" then
		stop(npc)
		return false
	end

	TIF.Move.Stop(npc)

	if l.phase == "enter" and now >= l.untilT then
		Act.Loop(npc, "mwl_" .. l.kind .. "_loop")
		l.phase, l.untilT = "loop", now + math.Rand(S.LOOP_FOR[1], S.LOOP_FOR[2])
	elseif l.phase == "loop" and now >= l.untilT then
		local d = Act.Play(npc, "mwl_" .. l.kind .. "_exit", { root = true, to = { pos = npc:GetPos(), yaw = l.yaw }, clear = true })
		l.phase, l.untilT = "exit", now + (d or 0)
	elseif l.phase == "exit" and now >= l.untilT then
		npc.tifLook = nil
		return false
	end

	return true
end
