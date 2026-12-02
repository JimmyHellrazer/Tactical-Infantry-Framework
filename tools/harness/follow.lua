local pass, fail = 0, 0
local function check(c, what) if c then pass = pass + 1 else fail = fail + 1 print("FAIL: " .. what) end end

local V = {}
V.__index = V
function Vector(x, y, z)
	if type(x) == "table" then return setmetatable({ x = x.x, y = x.y, z = x.z }, V) end
	return setmetatable({ x = x or 0, y = y or 0, z = z or 0 }, V)
end
V.__add = function(a, b) return Vector(a.x + b.x, a.y + b.y, a.z + b.z) end
V.__sub = function(a, b) return Vector(a.x - b.x, a.y - b.y, a.z - b.z) end
V.__mul = function(a, b) if type(a) == "number" then a, b = b, a end return Vector(a.x * b, a.y * b, a.z * b) end
V.__div = function(a, b) return Vector(a.x / b, a.y / b, a.z / b) end
function V:Add(o) self.x, self.y, self.z = self.x + o.x, self.y + o.y, self.z + o.z end
function V:Div(n) self.x, self.y, self.z = self.x / n, self.y / n, self.z / n end
function V:Length() return math.sqrt(self.x ^ 2 + self.y ^ 2 + self.z ^ 2) end
function V:Length2D() return math.sqrt(self.x ^ 2 + self.y ^ 2) end
function V:Length2DSqr() return self.x ^ 2 + self.y ^ 2 end
function V:Distance(o) return (self - o):Length() end
function V:DistToSqr(o) return (self.x - o.x) ^ 2 + (self.y - o.y) ^ 2 + (self.z - o.z) ^ 2 end
function V:Dot(o) return self.x * o.x + self.y * o.y + self.z * o.z end
function V:Angle() return { y = math.deg(math.atan2(self.y, self.x)) } end

NULL = {}
FCVAR_ARCHIVE, MASK_NPCSOLID_BRUSHONLY, MASK_NPCSOLID, MASK_SOLID_BRUSHONLY = 1, 2, 3, 4
function IsValid(x) return x ~= nil and x ~= false and x ~= NULL and not (type(x) == "table" and x.removed) end
function GetConVar() return nil end
local cvars_ = {}
function CreateConVar(name, def) local c = { v = def } function c:GetBool() return self.v ~= "0" end cvars_[name] = c return c end
math.Rand = function(a, b) return (a + b) * 0.5 end
math.NormalizeAngle = function(a) return (a + 180) % 360 - 180 end
math.AngleDifference = function(a, b) return math.NormalizeAngle(a - b) end
table.RemoveByValue = function(t, v) for i = #t, 1, -1 do if t[i] == v then table.remove(t, i) end end end
local now = 100
function CurTime() return now end
local timers = {}
timer = { Create = function(name, _, _, fn) timers[name] = fn end }

local walls = {}
local function blocked(a, b)
	for _, w in ipairs(walls) do
		for i = 0, 20 do
			local t = i / 20
			local x, y = a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t
			if x >= w[1] and x <= w[2] and y >= w[3] and y <= w[4] then return true end
		end
	end
	return false
end
util = {
	TraceHull = function(tr) return { Hit = blocked(tr.start, tr.endpos) } end,
	TraceLine = function(tr) return { Hit = blocked(tr.start, tr.endpos) } end,
}
local players = {}
player = { Iterator = function() local i = 0 return function() i = i + 1 if players[i] then return i, players[i] end end end }

local goals = {}
TIF = {
	AWARE = { UNAWARE = 0, SUSPICIOUS = 1, SEARCHING = 2, ALERTED = 3, ENGAGED = 4 },
	Anim = { MODE_AIM = 1, MODE_RELAXED = 0, STANCE_CROUCH = 1 },
	Move = {
		Snap = function(p)
			for _, w in ipairs(walls) do
				if p.x >= w[1] and p.x <= w[2] and p.y >= w[3] and p.y <= w[4] then return nil end
			end
			return Vector(p)
		end,
		SetGoal = function(npc, p, speed, tag) goals[npc] = { pos = Vector(p), speed = speed, tag = tag } return true end,
		Stop = function(npc) goals[npc] = nil end,
		Moving = function(npc) return goals[npc] ~= nil end,
	},
	Say = function() end,
	FactionOf = function() return "usmc" end,
	GTG = { Clip = function() return nil end },
	Action = { Play = function() end },
	Perception = {},
}

assert(loadfile(ROOT .. "tif/squad/sv_squad.lua"))()
assert(loadfile(ROOT .. "tif/squad/sv_follow.lua"))()
local SQ, F = TIF.Squad, TIF.Follow

local function soldier(pos)
	local s = { TIFSoldier = true, pos = Vector(pos), tifFire = { want = false }, tifMode = 0, nw = {},
		tifSpeeds = { walk = 68, tactical = 90, run = 186, sprint = 278 } }
	function s:GetPos() return self.pos end
	function s:SetPos(p) self.pos = Vector(p) end
	function s:IsPlayer() return false end
	function s:GetVelocity() return Vector() end
	function s:GetAngles() return { y = 0 } end
	function s:Health() return 100 end
	function s:EntIndex() return 1 end
	function s:SetNW2Int() end
	function s:SetNW2Bool() end
	function s:SetNW2Entity(k, v) self.nw[k] = v end
	function s:GetNW2Entity(k, d) return self.nw[k] or d end
	function s:SetNW2String(k, v) self.nw[k] = v end
	function s:GetNW2String(k, d) return self.nw[k] or d end
	return s
end

local function make_player(pos)
	local p = { pos = Vector(pos), vel = Vector(), eye = 0, alive = true }
	function p:GetPos() return self.pos end
	function p:GetVelocity() return Vector(self.vel) end
	function p:IsPlayer() return true end
	function p:Alive() return self.alive end
	function p:InVehicle() return false end
	function p:EyeAngles() return { y = self.eye } end
	function p:EyePos() return self.pos + Vector(0, 0, 64) end
	function p:GetAimVector() local r = math.rad(self.eye) return Vector(math.cos(r), math.sin(r), 0) end
	function p:GetAngles() return { y = self.eye } end
	function p:GetForward() return self:GetAimVector() end
	return p
end

local function setup(n, ppos)
	walls = {}
	local ply = make_player(ppos or Vector(0, 0, 0))
	players = { ply }
	local sq = SQ.ForPlayer(ply)
	local list = {}
	for i = 1, n do
		list[i] = soldier(Vector(-60 * i, 0, 0))
		SQ.Add(sq, list[i])
	end
	return ply, sq, list
end

local function tick(dt) now = now + (dt or 0.2) end
local function slot_of(sq, m) return sq.follow.slots[m].pos end

do
	local ply, sq, m = setup(4)
	F.Update(sq, now)
	local before = {}
	for i = 1, 4 do before[i] = Vector(slot_of(sq, m[i])) end
	check(before[1].x < 0 and before[2].x < 0, "slots start behind the leader's facing")

	for _, yaw in ipairs({ 90, 180, -120, 45 }) do
		ply.eye = yaw
		tick()
		F.Update(sq, now)
	end
	local same = true
	for i = 1, 4 do if slot_of(sq, m[i]):DistToSqr(before[i]) > 1 then same = false end end
	check(same, "looking around while standing does not move the formation")
end

do
	local ply, sq, m = setup(4)
	ply.eye, ply.vel = 90, Vector(0, 200, 0)
	for _ = 1, 30 do
		ply.pos = ply.pos + ply.vel * 0.2
		tick()
		F.Update(sq, now)
	end
	check(math.abs(math.AngleDifference(sq.follow.heading, 90)) < 5, "heading follows the direction of travel")
	local behind = true
	for i = 1, 4 do if slot_of(sq, m[i]).y >= ply.pos.y then behind = false end end
	check(behind, "moving leader: every slot trails behind the direction of travel")

	ply.vel = Vector(0, -150, 0)
	for _ = 1, 10 do
		ply.pos = ply.pos + ply.vel * 0.2
		tick()
		F.Update(sq, now)
	end
	check(math.abs(math.AngleDifference(sq.follow.heading, 90)) < 5, "backpedalling does not flip the formation")
end

do
	local ply, sq, m = setup(2)
	ply.vel = Vector(200, 0, 0)
	for _ = 1, 20 do
		ply.pos = ply.pos + ply.vel * 0.2
		tick()
		F.Update(sq, now)
	end
	ply.vel = Vector()
	walls = { { ply.pos.x - 400, ply.pos.x + 400, 30, 60 }, { ply.pos.x - 400, ply.pos.x + 400, -60, -30 } }
	sq.follow.anchor = nil
	tick()
	F.Update(sq, now)
	local s1, s2 = slot_of(sq, m[1]), slot_of(sq, m[2])
	check(math.abs(s1.y) < 30 and math.abs(s2.y) < 30, "corridor: wedge slots behind walls collapse into a file on the leader's trail")
	check(s1.x < ply.pos.x and s2.x < s1.x, "corridor file is ordered back along the path walked")
end

do
	local ply, sq, m = setup(3)
	F.Update(sq, now)
	local a = m[1]
	a.pos = Vector(slot_of(sq, a))
	local handled, settled = F.Think(a, now)
	check(handled and goals[a] == nil, "in its slot with a standing leader: stands still")
	check(a.tifFace ~= nil, "standing follower watches a sector")

	a.pos = slot_of(sq, a) + Vector(-150, 0, 0)
	F.Think(a, now)
	check(goals[a] and goals[a].speed == "walk", "short gap to a standing leader: walks")
	a.pos = slot_of(sq, a) + Vector(-300, 0, 0)
	F.Think(a, now)
	check(goals[a] and goals[a].speed == "run", "larger gap: runs to catch up")
	a.pos = slot_of(sq, a) + Vector(-700, 0, 0)
	F.Think(a, now)
	check(goals[a] and goals[a].speed == "sprint", "far behind: sprints")

	ply.vel = Vector(200, 0, 0)
	for _ = 1, 5 do
		ply.pos = ply.pos + ply.vel * 0.2
		tick()
		F.Update(sq, now)
	end
	a.pos = Vector(slot_of(sq, a))
	goals[a] = nil
	F.Think(a, now)
	check(goals[a] and goals[a].speed == "sprint" and goals[a].pos.x > slot_of(sq, a).x,
		"moving leader faster than a run: keeps moving, aiming ahead of the slot")

	tick(F.IDLE_AFTER + 1)
	ply.vel = Vector()
	F.Update(sq, now)
	tick(F.IDLE_AFTER + 1)
	a.pos = Vector(slot_of(sq, a))
	goals[a] = nil
	local _, idle = F.Think(a, now)
	check(idle == true, "leader standing a while: follower reports settled")
end

do
	local ply, sq, m = setup(2)
	sq.order = { kind = "regroup", time = now }
	F.Update(sq, now)
	local tight = slot_of(sq, m[1]):Distance(ply.pos)
	check(tight < 95, "regroup uses tight spacing")
	for i = 1, 2 do m[i].pos = Vector(slot_of(sq, m[i])) end
	tick()
	F.Update(sq, now)
	check(sq.order.kind == "follow", "regroup turns back into follow once everyone is in")
end

do
	local ply, sq, m = setup(2)
	ply.alive = false
	timers.tif_squad_gc()
	check(sq.leader == ply and sq.order.kind == "follow", "dead player keeps the squad")
	tick()
	local handled = F.Think(m[1], now)
	check(handled and m[1].tifAction == "waiting for leader", "followers wait while the leader is dead")
	ply.alive = true
	tick()
	m[1].pos = Vector(-900, 0, 0)
	F.Think(m[1], now)
	check(goals[m[1]] ~= nil, "followers resume when the leader is back")

	ply.removed = true
	timers.tif_squad_gc()
	check(sq.leader ~= ply and sq.order.kind == "hold", "player gone for good: squad holds under its own leader")
end

do
	local ply, sq, m = setup(2)
	local AW = TIF.AWARE
	local a = m[1]
	a.pos = Vector(-600, 0, 0)
	check(F.Pull(a, nil, AW.ENGAGED, now) == false, "fighting near the leader: no pull")
	a.pos = Vector(-1500, 0, 0)
	check(F.Pull(a, { visible = true, pos = Vector(-1600, 0, 0) }, AW.ENGAGED, now) == false, "enemy in the face: finish the fight first")
	check(F.Pull(a, { visible = false, pos = Vector(-2500, 0, 0) }, AW.ENGAGED, now) == true, "leader far away: break off and rejoin")
	a.pos = Vector(-800, 0, 0)
	check(F.Pull(a, nil, AW.ENGAGED, now) == true, "keeps rejoining until properly close")
	a.pos = Vector(-300, 0, 0)
	check(F.Pull(a, nil, AW.ENGAGED, now) == false, "pull ends near the leader")
	a.tifSearch = { start = now - 10 }
	check(F.Pull(a, nil, AW.SEARCHING, now) == true, "long search is cut short for followers")
end

do
	local ply, sq, m = setup(1)
	ply.eye = 0
	local a = m[1]
	a.pos = Vector(-3000, 0, 0)
	F.Update(sq, now)
	F.Think(a, now)
	check(a.pos.x > -1000, "far behind and unseen: rejoins near the leader")
	check(a.pos.x < ply.pos.x, "rejoin point is behind the leader, out of view")

	local ply2, sq2, m2 = setup(1)
	ply2.eye = 180
	local b = m2[1]
	b.pos = Vector(-3000, 0, 0)
	F.Update(sq2, now)
	F.Think(b, now)
	check(b.pos.x == -3000, "no rejoin while a player is looking at the soldier")
end

do
	local ply, sq, m = setup(1)
	F.Update(sq, now)
	local a = m[1]
	sq.follow.slots[a].pos = Vector(20, 0, 0)
	a.pos = Vector(20, 0, 0)
	goals[a] = nil
	F.Think(a, now)
	check(goals[a] ~= nil and math.abs(goals[a].pos.y) > 40, "standing on top of the leader: steps aside")
end

print(string.format("passed %d, failed %d", pass, fail))
