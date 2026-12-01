local TIF = TIF
TIF.Prof = TIF.Prof or {}
local P = TIF.Prof

local SysTime = SysTime
local gc = collectgarbage
P.acc = P.acc or {}
P.cnt = P.cnt or {}
P.Last = P.Last or { times = {}, counts = {}, window = 1 }
local stack, depth = {}, 0
local mem = {}
P.track = P.track or false

function P.TrackAllocs(on)
	P.track = on == true
end
local windowStart = SysTime()

function P.Begin(key)
	depth = depth + 1
	stack[depth * 2 - 1] = key
	stack[depth * 2] = SysTime()

	if P.track then
		mem[depth] = gc("count")
	end
end

function P.End()
	if depth <= 0 then return end

	local key, t0 = stack[depth * 2 - 1], stack[depth * 2]
	local d = depth
	depth = depth - 1
	local dt = SysTime() - t0
	local a = P.acc[key]

	if not a then
		a = { t = 0, n = 0, max = 0, kb = 0 }
		P.acc[key] = a
	end

	a.t, a.n = a.t + dt, a.n + 1

	if P.track and mem[d] then
		local kb = gc("count") - mem[d]
		mem[d] = nil

		if kb > 0 then
			a.kb = (a.kb or 0) + kb
		end
	end

	if dt > a.max then
		a.max = dt
	end
end

function P.Count(key, n)
	P.cnt[key] = (P.cnt[key] or 0) + (n or 1)
end

local function roll()
	local now = SysTime()
	local window = math.max(0.001, now - windowStart)
	windowStart = now
	local times, counts = {}, {}

	for k, a in pairs(P.acc) do
		times[k] = { ms = a.t * 1000 / window, calls = a.n / window, max = a.max * 1000, kb = (a.kb or 0) / window }
		a.t, a.n, a.max, a.kb = 0, 0, 0, 0
	end

	for k, v in pairs(P.cnt) do
		counts[k] = v / window
		P.cnt[k] = 0
	end

	P.Last = { times = times, counts = counts, window = window }

	depth = 0
end

timer.Create("tif_prof_roll", 1, 0, roll)
