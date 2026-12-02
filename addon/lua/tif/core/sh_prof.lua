local TIF = TIF
TIF.Prof = TIF.Prof or {}
local P = TIF.Prof

local BENCH = rtxlib.bench
local SysTime = SysTime
P.Last = P.Last or { times = {}, counts = {}, window = 1 }
P.track = P.track or false

function P.TrackAllocs(on)
	P.track = on == true
	BENCH.TrackAllocs(P.track)
end

local windowStart = SysTime()

P.Begin = BENCH.Begin
P.End = BENCH.End
P.Count = BENCH.Count

local function roll()
	local now = SysTime()
	local window = math.max(0.001, now - windowStart)
	windowStart = now
	BENCH.Frame()

	local times, counts = {}, {}
	local scopes, scopeN = BENCH.Scopes()
	for i = 1, scopeN do
		local s = scopes[i]
		times[s.name] = {
			ms = s.lastMs / window,
			calls = s.lastCalls / window,
			max = s.lastMaxMs,
			kb = s.lastAlloc / window,
		}
	end

	local cnts, cntN = BENCH.Counts()
	for i = 1, cntN do
		local c = cnts[i]
		counts[c.name] = c.last / window
	end

	P.Last = { times = times, counts = counts, window = window }
end

timer.Create("tif_prof_roll", 1, 0, roll)
