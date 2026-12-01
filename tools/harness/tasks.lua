local pass, fail = 0, 0
local function check(c, what) if c then pass = pass + 1 else fail = fail + 1 print("FAIL: " .. what) end end
local V = {}
V.__index = V
function Vector(x, y, z) if type(x) == "table" then return setmetatable({ x = x.x, y = x.y, z = x.z }, V) end return setmetatable({ x = x or 0, y = y or 0, z = z or 0 }, V) end
V.__add = function(a, b) return Vector(a.x + b.x, a.y + b.y, a.z + b.z) end
V.__sub = function(a, b) return Vector(a.x - b.x, a.y - b.y, a.z - b.z) end
function V:DistToSqr(o) return (self.x - o.x) ^ 2 + (self.y - o.y) ^ 2 + (self.z - o.z) ^ 2 end
function V:Angle() return { y = math.deg(math.atan2(self.y, self.x)) } end
function IsValid(x) return x ~= nil and x ~= false and (type(x) ~= "table" or not x.removed) end
FCVAR_ARCHIVE, FCVAR_NOTIFY = 1, 2
local cvars_ = {}
function CreateConVar(name, def) local c = { v = def } function c:GetBool() return self.v ~= "0" end cvars_[name] = c return c end
util = { AddNetworkString = function() end }
local timers = {}
timer = { Create = function(name, _, _, fn) timers[name] = fn end }
local cb = {}
cvars = { AddChangeCallback = function(name, fn) cb[name] = fn end }
local veto = nil
hook = { Run = function(name, sq) if name == "TIF_AutoPatrol" and veto then return veto(sq) end end }
net = {}
player = { Iterator = function() return function() return nil end end }
game = { SinglePlayer = function() return true end }
local now = 100
math.Rand = math.Rand or function(a, b) return a + math.random() * (b - a) end
function CurTime() return now end

local areas, grid = {}, {}
local AREA = {}
AREA.__index = AREA
function AREA:GetCenter() return Vector(self.c) end
function AREA:IsUnderwater() return false end
function AREA:GetAdjacentAreas() return self.adj end
for gx = -20, 20 do
	grid[gx] = {}
	for gy = -20, 20 do
		local a = setmetatable({ c = Vector(gx * 100, gy * 100, 0), adj = {} }, AREA)
		grid[gx][gy] = a
		areas[#areas + 1] = a
	end
end
for gx = -20, 20 do
	for gy = -20, 20 do
		local a = grid[gx][gy]
		for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
			local b = grid[gx + d[1]] and grid[gx + d[1]][gy + d[2]]
			if b then a.adj[#a.adj + 1] = b end
		end
	end
end
local navOn = true
navmesh = {
	GetNavAreaCount = function() return navOn and #areas or 0 end,
	GetNearestNavArea = function(p)
		local gx, gy = math.floor(p.x / 100 + 0.5), math.floor(p.y / 100 + 0.5)
		return grid[gx] and grid[gx][gy]
	end,
}

local said = 0
local SQ = { List = {} }
function SQ.Members(sq) local o = {} for _, m in ipairs(sq.members) do if IsValid(m) and not m.tifDead then o[#o + 1] = m end end return o end
function SQ.SetOrder(sq, kind, pos, yaw) said = said + 1 sq.order = { kind = kind, pos = pos, yaw = yaw, time = now } end
function SQ.Publish() end
TIF = {
	AWARE = { UNAWARE = 0, SUSPICIOUS = 1, ALERTED = 2, ENGAGED = 3 },
	Squad = SQ,
	Move = { Snap = function(p) return Vector(p) end },
	API = {},
}
local nextId = 1
local function soldier(arch, pos)
	local m = { TIFSoldier = true, tifArchId = arch or "rifleman", tifArch = {}, tifAware = 0, p = pos or Vector() }
	function m:GetPos() return self.p end
	function m:IsPlayer() return false end
	return m
end
local function squad(list, opts)
	local sq = { id = nextId, faction = "insurgents", members = list, leader = list[1], order = { kind = "free" } }
	for k, v in pairs(opts or {}) do sq[k] = v end
	for _, m in ipairs(list) do m.tifSquad = sq end
	SQ.List[nextId] = sq
	nextId = nextId + 1
	return sq
end
function TIF.API.FormSquad(list)
	for _, m in ipairs(list) do
		local old = m.tifSquad
		if old then for i, x in ipairs(old.members) do if x == m then table.remove(old.members, i) break end end end
	end
	return squad(list)
end

assert(loadfile(ROOT .. "tif/squad/sv_tasks.lua"))()
local T = TIF.Tasks
local tick = timers.tif_auto_patrol
check(tick ~= nil and timers.tif_task_view ~= nil, "auto patrol and the tool view run on timers")

local a = squad({ soldier(), soldier(), soldier() })
check(T.Eligible(a), "a free, calm squad can auto patrol")
local pl = squad({ soldier() })
pl.leader = { IsPlayer = function() return true end }
check(not T.Eligible(pl), "not a player-led squad")
local base = squad({ soldier(), soldier() })
base.members[2].tifBase = {}
check(not T.Eligible(base), "not a garrison")
local hunt = squad({ soldier() })
hunt.members[1].tifHunter = true
check(not T.Eligible(hunt), "not director / survival squads")
local guards = squad({ soldier("guard"), soldier("guard"), soldier() })
check(not T.Eligible(guards), "mostly Security: they stay on their post")
local mixed = squad({ soldier("leader"), soldier("guard"), soldier() })
check(T.Eligible(mixed), "one guard in a mixed squad: the squad still patrols")
local held = squad({ soldier() })
held.order = { kind = "hold" }
check(not T.Eligible(held), "a squad with an order keeps it")
local attack = squad({ soldier() }, { tifAttack = {} })
check(not T.Eligible(attack), "not squads on an attack point")
veto = function(sq) if sq == a then return false end end
check(not T.Eligible(a), "other addons can veto with the TIF_AutoPatrol hook")
veto = nil
for _, sq in ipairs({ pl, base, hunt, guards, held, attack }) do SQ.List[sq.id] = nil end

tick()
check(a.order.kind == "free" and a.tifCalmSince == now, "calm clock starts")
now = now + 14
tick()
check(a.order.kind == "free", "nothing before 15 s calm")
now = now + 1.5
tick()
tick()
local r = a.order.route
check(a.order.kind == "patrol" and a.tifAuto and r and #r >= 3, "after 15 s calm: an auto patrol loop (" .. (r and #r or 0) .. " points)")
local ringOk = true
for i = 2, #(r or {}) do
	local d = math.sqrt((r[i].x) ^ 2 + (r[i].y) ^ 2)
	if d < 1000 or d > 2600 then ringOk = false end
end
check(r and r[1].x == 0 and r[1].y == 0 and ringOk, "it starts at the spawn and its points are 1000-2600 u out")
check(a.order.ends == "loop" and a.order.pace == "walk" and said == 0, "a walking loop, set quietly (no radio)")

local b = squad({ soldier(nil, Vector(500, 500, 0)) })
b.members[1].tifAware = 2
tick()
check(b.tifCalmSince == nil, "an alerted squad isn't calm")
b.members[1].tifAware = 0

local many = {}
for i = 1, 5 do many[i] = squad({ soldier(nil, Vector(i * 50, 0, 0)) }) end
tick()
now = now + 16
tick()
local started = 0
for i = 1, 5 do if many[i].tifAuto then started = started + 1 end end
check(started <= T.BUILDS_PER_TICK, "at most " .. T.BUILDS_PER_TICK .. " loops built per second (" .. started .. ")")
for i = 1, 6 do tick() end
started = 0
for i = 1, 5 do if many[i].tifAuto then started = started + 1 end end
check(started == 5, "the rest follow over the next seconds")
for i = 1, 5 do SQ.List[many[i].id] = nil end
SQ.List[b.id] = nil

navOn = false
local nonav = squad({ soldier() })
tick()
now = now + 16
tick()
check(nonav.order.kind == "free" and (nonav.tifAutoRetry or 0) > now, "no navmesh: stays put, retries later")
navOn = true
SQ.List[nonav.id] = nil

cvars_.tif_auto_patrol.v = "0"
cb.tif_auto_patrol(nil, "1", "0")
check(a.order.kind == "free" and not a.tifAuto, "tif_auto_patrol 0: auto squads stop")
cvars_.tif_auto_patrol.v = "1"

local gun = { IsEmplacement = true, pos = Vector(300, 0, 0) }
function gun:GetPos() return self.pos end
TIF.RVB = { On = function() return true end, POST_DIST = 600, FindGun = function(pos, rad) if pos:DistToSqr(gun.pos) <= rad * rad then return gun end end,
	Dismount = function(m) m.tifRVB = nil m.dismounted = true end }
local p = squad({ soldier("leader"), soldier("support"), soldier() })
local g = T.Post(p, Vector(100, 0, 0), 90, true)
check(p.order.kind == "hold" and p.order.pos.x == 100 and p.order.yaw == 90 and p.tifTask.kind == "post", "post: the squad holds there, facing your way")
check(g == gun and p.members[2].tifRVBPost == gun and not p.members[1].tifRVBPost and p.order.gunAt, "an emplacement in reach: a man (not the leader) is posted on it")
check(T.Eligible(p) == false, "a tasked squad never auto patrols")
local far = squad({ soldier(), soldier() })
check(T.Post(far, Vector(2000, 0, 0), 0, true) == nil and not far.members[2].tifRVBPost, "no gun near the post: just the post")
local solo = squad({ soldier() })
T.Post(solo, Vector(200, 0, 0), 0, true)
check(solo.members[1].tifRVBPost == gun, "a lone soldier mans it himself")

p.members[2].tifRVB = {}
T.Route(p, { Vector(0, 0, 0), Vector(500, 0, 0), Vector(500, 500, 0) }, "back", "run")
check(p.order.kind == "patrol" and p.order.ends == "back" and p.order.pace == "run" and p.order.i == 1 and p.tifTask.kind == "route", "route: there and back, running, from point 1")
check(p.members[2].tifRVBPost == nil and p.members[2].dismounted, "a new task takes the gunner off his gun")
check(T.Route(p, { Vector() }) == nil, "a route needs 2 points")
T.Route(p, { Vector(0, 0, 0), Vector(1, 0, 0) }, "bogus", "bogus")
check(p.order.ends == "loop" and p.order.pace == "walk", "unknown options fall back to loop / walk")

T.Post(p, Vector(100, 0, 0), 0, true)
T.Clear(p)
check(p.order.kind == "free" and p.tifTask == nil and not p.members[2].tifRVBPost, "clear: back to free (auto patrol takes over)")

local big = squad({ soldier(), soldier(), soldier() })
local lone = big.members[3]
local split = T.Split(lone)
check(split and split ~= big and split.members[1] == lone and #big.members == 2, "Use-pick: the soldier is split into his own squad")

local ply = {}
T.Select(ply, big)
check(T.Selected(ply) == big, "selection")
for i = 1, 40 do T.AddDraft(ply, Vector(i, 0, 0)) end
check(#ply.tifTaskDraft == T.MAX_DRAFT, "route drafts are capped at " .. T.MAX_DRAFT)

local restored = squad({ soldier(), soldier() })
restored.order = { kind = "hold", pos = Vector(100, 0, 0) }
T.Restore(restored, { gunAt = Vector(310, 0, 0) })
check(restored.members[2].tifRVBPost == gun and restored.tifTask, "a saved post gets its gunner back on load")

local v = T.ViewOf({ tifTaskSel = big.id, tifTaskDraft = { Vector() } })
check(v.sel == big.id and #v.draft == 1 and #v.squads > 0, "the tool view lists squads, the pick and the draft")

local src = io.open(ROOT .. "tif/squad/sv_squad.lua"):read("*a")
local block = src:match("(SQ%.PATROL_PAUSE = .-\nSQ%.PatrolNext = patrol_next\n)")
check(block ~= nil, "found the patrol end logic")
local S2 = { SetOrder = function(sq, kind, pos, yaw) sq.order = { kind = kind, pos = pos, yaw = yaw } end }
assert(load(block, "patrol", "t", setmetatable({ SQ = S2 }, { __index = _G })))()
local pts = { Vector(0, 0, 0), Vector(100, 0, 0), Vector(200, 0, 0) }
local function walk(ends, steps)
	local sq = {}
	sq.order = { kind = "patrol", route = pts, ends = ends, i = 1 }
	local seen = { 1 }
	for _ = 1, steps do
		if sq.order.kind ~= "patrol" then break end
		S2.PatrolNext(sq, sq.order)
		if sq.order.kind == "patrol" then seen[#seen + 1] = sq.order.i end
	end
	return table.concat(seen, ","), sq
end
check(walk("loop", 4) == "1,2,3,1,2", "loop: 1,2,3,1,2")
check(walk("back", 6) == "1,2,3,2,1,2,3", "there and back: 1,2,3,2,1,2,3")
local seq, hsq = walk("hold", 5)
check(seq == "1,2,3" and hsq.order.kind == "hold" and hsq.order.pos == pts[3], "stop and hold: 1,2,3 then a hold at the last point")
check(src:find('SQ.PATROL_SPEED = { careful = "tactical", run = "run" }', 1, true) ~= nil, "careful = aimed walk, run = run")

local save = io.open(ROOT .. "tif/core/sv_save.lua"):read("*a")
check(save:find("ends = o.ends, gunAt = vec(o.gunAt)", 1, true) ~= nil and save:find("TIF.Tasks.Restore(sq, o)", 1, true) ~= nil, "saves keep route ends and the post's gun")
local tool = io.open(ROOT .. "weapons/gmod_tool/stools/tif_tasking.lua"):read("*a")
check(tool:find("T.Post(sq, tr.HitPos, ply:EyeAngles().y", 1, true) and tool:find("T.Route(sq, draft", 1, true) and tool:find("T.Clear(ent.tifSquad)", 1, true), "the tool sets posts, gives routes and clears")
local brain = io.open(ROOT .. "tif/npc/sv_brain.lua"):read("*a")
check(brain:find("if npc.tifRVBPost and TIF.RVB and TIF.RVB.GoPost(npc, now) then return end", 1, true) ~= nil, "posted gunners head to the gun while calm")
local init = io.open(ROOT .. "autorun/tif_init.lua"):read("*a")
check(init:find('"squad/sv_tasks.lua",\n\t"squad/cl_tasks.lua",', 1, true) ~= nil, "the modules load")

V.__mul = function(a, k) return Vector(a.x * k, a.y * k, a.z * k) end
function V:Distance(o) return math.sqrt(self:DistToSqr(o)) end
function V:Length() return math.sqrt(self.x ^ 2 + self.y ^ 2 + self.z ^ 2) end
function V:Length2DSqr() return self.x ^ 2 + self.y ^ 2 end
local tb = src:match("(SQ%.TRAIL_STEP = .-\nSQ%.TrailRecord = trail_record\n.-\nlocal function trail_slot.-\nend\n)\nfunction SQ%.Slot")
check(tb ~= nil, "found the trail code")
local S3 = {}
local env = setmetatable({ SQ = S3, Move = { Snap = function(q) return Vector(q) end } }, { __index = _G })
local fn = assert(load(tb .. "\nreturn trail_slot", "trail", "t", env))
local trail_slot = fn()
local L = { p = Vector(0, 0, 0), v = Vector(80, 0, 0) }
function L:GetPos() return self.p end
function L:GetVelocity() return self.v end
function L:GetAngles() return { y = 0 } end
function L:GetForward() return Vector(1, 0, 0) end
local tsq = { members = { L, {}, {}, {}, {} }, order = {}, leader = L }
local function walk_to(x, y)
	local from = L.p
	for k = 1, 40 do
		L.p = Vector(from.x + (x - from.x) * k / 40, from.y + (y - from.y) * k / 40, 0)
		S3.TrailRecord(tsq, L)
	end
end
S3.TrailRecord(tsq, L)
walk_to(400, 0)
local me = { GetPos = function() return Vector(-50, -50, 0) end }
local p1, y1 = trail_slot(tsq, me, 1, 4)
local p2 = trail_slot(tsq, me, 2, 4)
check(math.abs(p1.x - 290) < 2 and math.abs(p1.y - 34) < 1 and math.abs(y1) < 1, "man 1 walks 110 u behind the leader, staggered left (" .. string.format("%.0f %.0f", p1.x, p1.y) .. ")")
check(math.abs(p2.x - 180) < 2 and math.abs(p2.y + 34) < 1, "man 2 220 u back, staggered right")
local p4 = trail_slot(tsq, me, 4, 4)
check(math.abs(p4.x + 40) < 2 and math.abs(p4.y + 34) < 1, "trail not long enough for man 4 yet: he still gets a spot, in line behind the start (everyone steps off at once)")
local _, _, k1 = trail_slot(tsq, me, 1, 4)
check(k1 and math.abs(k1.x - 370) < 2, "on the move, man 1 aims 80 u ahead of his spot so he never stops short")
walk_to(400, 300)
local c1 = trail_slot(tsq, me, 1, 4)
local c3, y3 = trail_slot(tsq, me, 3, 4)
check(math.abs(c1.x - 366) < 2 and math.abs(c1.y - 190) < 2, "after the leader turns: man 1 is behind him on the new leg")
check(math.abs(c3.x - 370) < 3 and math.abs(c3.y - 34) < 2 and math.abs(y3) < 1, "man 3 is still on the old leg, facing along it: he turns at the corner, not across it")
L.v = Vector(0, 0, 0)
local _, h1 = trail_slot(tsq, me, 1, 4)
local _, h2 = trail_slot(tsq, me, 2, 4)
local _, h4 = trail_slot(tsq, me, 4, 4)
check(math.abs(h1 - 180) < 1 and math.abs(h2 - 0) < 1 and math.abs(h4 - 180) < 1, "leader stops: the file faces out left / right, last man (still on the first leg) covers the rear")
local _, _, kh = trail_slot(tsq, me, 1, 4)
check(kh == nil, "leader stopped: no lead point, they walk into their spots and stop properly")
L.v = Vector(80, 0, 0)
L.p = Vector(2000, 2000, 0)
S3.TrailRecord(tsq, L)
check(#tsq.trail == 1, "leader far from the trail (after a fight): the trail starts over")
tsq.order = {}
L.p = Vector(2010, 2000, 0)
S3.TrailRecord(tsq, L)
check(#tsq.trail == 1, "a new order starts a new trail")
for i = 1, 400 do
	L.p = Vector(2010 + i * 33, 2000, 0)
	S3.TrailRecord(tsq, L)
end
check(#tsq.trail <= math.ceil(6 * 110 / 32) + 8, "the trail is trimmed to what the squad needs (" .. #tsq.trail .. " points)")
check(src:find("if o.kind == \"patrol\" and is_valid_leader(sq.leader) and sq.leader.TIFSoldier then\n\t\treturn trail_slot(sq, npc, index, count)", 1, true) ~= nil, "patrols use the trail; other orders keep their formations")
check(src:find('Move.SetGoal(npc, carrot, speed, "trail")', 1, true) and src:find('local speed = d2 > SQ.TRAIL_JOG * SQ.TRAIL_JOG and "run" or "walk"', 1, true), "on the move: the trail tag (no stop clip), jogging when behind")
local mv = io.open(ROOT .. "tif/npc/sv_move.lua"):read("*a")
local tr = io.open(ROOT .. "tif/tactics/sv_trans_mw.lua"):read("*a")
local stopTags = tr:match("T%.STOP_TAGS = (%b{})")
local startTags = tr:match("T%.START_TAGS = (%b{})")
check(stopTags and not stopTags:find("trail", 1, true) and startTags and startTags:find("trail = true", 1, true), "trail: a start clip when stepping off, never a stop clip mid-walk")
check(select(2, mv:gsub("rvb = true, trail = true }", "")) == 2, "trail moves aren't leashed or spread apart")
print(string.format("passed %d, failed %d", pass, fail))
