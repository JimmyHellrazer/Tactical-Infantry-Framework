local pass, fail = 0, 0
local function check(c, what) if c then pass = pass + 1 else fail = fail + 1 print("FAIL: " .. what) end end
TIF = {}
local rollFn
timer = { Create = function(_, _, _, fn) rollFn = fn end }
local clock = 0
SysTime = function() return clock end
rtxlib = { bench = {} }
assert(loadfile(ROOT .. "tif/vendor/rtxlib/bench.lua"))()
assert(loadfile(ROOT .. "tif/core/sh_prof.lua"))()
local P = TIF.Prof
local keep = {}
P.Begin("idle")
clock = clock + 0.001
P.End()
P.TrackAllocs(true)
P.Begin("churn")
for i = 1, 20000 do keep[i] = { i, i } end
clock = clock + 0.002
P.End()
P.Begin("outer")
P.Begin("inner")
local more = {}
for i = 1, 5000 do more[i] = { i } end
P.End()
P.End()
clock = clock + 1
rollFn()
local t = P.Last.times
check(t.churn and t.churn.kb > 100, "a scope that builds 20k tables reports its allocation (" .. string.format("%.0f", t.churn and t.churn.kb or 0) .. " KB/s)")
check(t.idle and t.idle.kb == 0, "a scope run while tracking was off reports none")
check(t.outer.kb >= t.inner.kb and t.inner.kb > 0, "nested scopes: the outer one includes the inner one's allocations")
check(t.churn.ms > 0, "timing still works")
P.TrackAllocs(false)
P.Begin("off")
for i = 1, 20000 do keep[i] = { i } end
P.End()
clock = clock + 1
rollFn()
check(P.Last.times.off.kb == 0, "tracking off: nothing counted")

local init = io.open(ROOT .. "autorun/tif_init.lua"):read("*a")
check(init:find('local MANIFEST = {\n\t"vendor/rtxlib/init.lua",', 1, true) ~= nil, "rtxlib loads first")
local files = { "init", "math", "ease", "spring", "curve", "random", "ds", "signal", "trove", "spatial", "geom", "quat", "matrix", "bone", "anim", "ik", "net", "buf", "mdl", "task", "bench", "layout", "goap" }
local missing = {}
for _, f in ipairs(files) do
	local h = io.open(ROOT .. "tif/vendor/rtxlib/" .. f .. ".lua")
	if h then h:close() else missing[#missing + 1] = f end
end
check(#missing == 0, "all rtxlib files are bundled: missing " .. table.concat(missing, ", "))
print(string.format("passed %d, failed %d", pass, fail))
