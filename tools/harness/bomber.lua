local pass, fail = 0, 0
local function check(c, what) if c then pass = pass + 1 else fail = fail + 1 print("FAIL: " .. what) end end
SERVER, CLIENT = true, false
function AddCSLuaFile() end
function istable(x) return type(x) == "table" end
function IsValid(e) return e ~= nil and e ~= false and (type(e) ~= "table" or not e.removed) end
local VM = {}
VM.__index = VM
function Vector(x, y, z) return setmetatable({ x = x or 0, y = y or 0, z = z or 0 }, VM) end
function VM.__add(a, b) return Vector(a.x + b.x, a.y + b.y, a.z + b.z) end
function VM.__sub(a, b) return Vector(a.x - b.x, a.y - b.y, a.z - b.z) end
function VM:Distance(o) local d = self - o return math.sqrt(d.x * d.x + d.y * d.y + d.z * d.z) end
function VM:Length2D() return math.sqrt(self.x * self.x + self.y * self.y) end
function VM:Length() return math.sqrt(self.x * self.x + self.y * self.y + self.z * self.z) end
function VM.__mul(a, b) if type(a) == "number" then a, b = b, a end return Vector(a.x * b, a.y * b, a.z * b) end
function VM:Normalize() local l = self:Length() if l > 0 then self.x, self.y, self.z = self.x / l, self.y / l, self.z / l end end
function VectorRand() return Vector(0.3, -0.2, 0.1) end
function Angle(p, y, r) return { p = p, y = y, r = r } end
math.Rand = function(a, b) return (a + b) / 2 end
COLLISION_GROUP_DEBRIS, MASK_NPCSOLID, MASK_NPCSOLID_BRUSHONLY = 1, 2, 3
function GetConVar() return nil end
function SafeRemoveEntityDelayed() end
local wall, gap = false, false
local spawned = {}
ents = { Create = function(cls)
	local e = { cls = cls }
	for _, k in ipairs({ "SetPos", "SetAngles", "Spawn", "Activate", "SetCollisionGroup" }) do e[k] = function() end end
	e.SetModel = function(_, m) e.model = m end
	e.GetPhysicsObjectCount = function() return 0 end
	spawned[#spawned + 1] = e
	return e
end }
timer = { Simple = function(_, f) f() end }
local cv = {}
function CreateConVar(n, d) local c = { v = d } c.GetBool = function() return tonumber(c.v) ~= 0 end c.GetFloat = function() return tonumber(c.v) end cv[n] = c return c end
FCVAR_ARCHIVE, FCVAR_NOTIFY = 1, 2
CHAN_STATIC = 6
HITGROUP_GENERIC, HITGROUP_HEAD, HITGROUP_LEFTLEG, HITGROUP_RIGHTLEG = 0, 1, 6, 7
DMG_BLAST = 64
local sounds, effects, blasts = {}, {}, {}
sound = { Add = function(t) sounds[t.name] = t end }
function EffectData() local e = {} e.SetOrigin = function(_, p) e.pos = p end e.SetMagnitude = function() end e.SetScale = function() end return e end
util = { Effect = function(n) effects[#effects + 1] = n end, ScreenShake = function() end, Decal = function() end,
	BlastDamage = function(inf, att, pos, r, d) blasts[#blasts + 1] = { pos = pos, r = r, d = d } end,
	IsValidRagdoll = function() return true end,
	TraceHull = function() return { Hit = wall } end,
	TraceLine = function(t)
		if gap and t.start.x < 300 and t.start.x > 200 then return { Hit = false } end
		return { Hit = true, HitPos = Vector(t.start.x, t.start.y, 0), HitNormal = Vector(0, 0, 1) }
	end }
function DamageInfo() local d = {} for _, k in ipairs({ "SetDamage", "SetDamageType", "SetAttacker", "SetInflictor", "SetDamagePosition", "SetDamageForce" }) do d[k] = function() end end return d end
local hooks = {}
hook = { Add = function(ev, id, f) hooks[ev] = f end, Run = function() end }
local T = 0
function CurTime() return T end

local CLIPS = { mwbm_arrive1 = { dur = 31 / 30 }, mwbm_arrive2 = { dur = 36 / 30 }, mwbm_arrive3 = { dur = 28 / 30 },
	mwbm_arrive4 = { dur = 27 / 30 }, mwbm_pain_head_1 = {}, mwbm_pain_torso_1 = {}, mwbm_pain_torso_2 = {}, mwbm_pain_legs_1 = {} }
local played, goals = {}, {}
TIF = {
	AWARE = { UNAWARE = 0, SUSPICIOUS = 1, ALERTED = 2, ENGAGED = 3, SEARCHING = 4 },
	Anim = { MODE_RELAXED = 0, MODE_AIM = 1, STANCE_STAND = 0 },
	Action = {
		Clip = function(_, n) return CLIPS[n] end,
		Play = function(npc, n, o) played[#played + 1] = { n = n, o = o, t = T } npc.tifAct = { name = n } return CLIPS[n].dur end,
	},
	Move = { Stop = function(npc) npc.stopped = (npc.stopped or 0) + 1 end,
		SetGoal = function(npc, pos, speed, tag) goals[#goals + 1] = { pos = pos, speed = speed, tag = tag } npc.tifMove.goal = pos return true end },
	IsLiveCombatant = function(e) return not e.dead end,
	Say = function() end,
	Event = function() end,
	CoverBehave = { In = function() return false end },
	ProneB = { Is = function() return false end },
}
assert(loadfile(ROOT .. "tif/tactics/sv_bomber.lua"))()
local B = TIF.Bomber

local function mk(x)
	local n = { tifArch = { bomber = true }, tifFire = {}, tifAware = TIF.AWARE.UNAWARE, nw = {}, emitted = {}, stoppedSnd = {},
		pos = Vector(x or 2000, 0, 0), hp = 85, vel = Vector(200, 0, 0) }
	n.GetPos = function() return n.pos end
	n.WorldSpaceCenter = function() return n.pos + Vector(0, 0, 40) end
	n.SetTIFWeapon = function(_, c) n.weapon = c end
	n.SetNW2Int = function(_, k, v) n.nw[k] = v end
	n.SetNW2Bool = function(_, k, v) n.nw[k] = v end
	n.EmitSound = function(_, s) n.emitted[#n.emitted + 1] = s end
	n.StopSound = function(_, s) n.stoppedSnd[#n.stoppedSnd + 1] = s end
	n.Health = function() return n.hp end
	n.TakeDamageInfo = function() n.hp = 0 n.tifDead = true end
	n.EntIndex = function() return 7 end
	n.loco = { GetVelocity = function() return n.vel end, SetAcceleration = function(_, a) n.accel = a end }
	n.tifMove = {}
	return n
end

check(#B.RINGS == 2 and sounds["TIF.BomberRing"] and sounds["TIF.BomberRing2"], "both ringtones registered")
check(B.RINGS[1].dist > B.RINGS[2].dist, "the long ring starts further out than the short one")
check(math.abs(B.RINGS[1].dist - (2.85 * 200 + 70)) < 0.01, "ring distance = blast time at charge speed + pad")

local plain = { tifArch = {} }
check(B.Think(plain, nil, 0) == false, "non-bombers are ignored")

local enemy = { pos = Vector(0, 0, 0) }
enemy.GetPos = function() return enemy.pos end
local c = { ent = enemy, pos = enemy.pos, visible = true }

local n = mk(2000)
check(B.Think(n, nil, 0) == false, "calm bomber falls through to normal duty")
check(n.weapon == "" and n.nw.tif_bomber == 1 and n.nw.tif_bomber_phone == true, "setup: no gun, phone out, armed state")
check(n.TIFDropWeapon ~= nil, "no weapon drop on death")
check(n.tifMwPassive == false, "no spot / startle reactions or rifle activities")
check(n.accel == B.ACCEL, "no run build-up: high acceleration")

n.tifAware = TIF.AWARE.ENGAGED
T = 1
check(B.Think(n, c, T) == true, "engaged bomber takes over the brain")
check(n.nw.tif_bomber == 2 and n.tifMode == 0, "charging state, relaxed mode")
check(#goals == 1 and goals[1].speed == "sprint" and goals[1].tag == "bomber", "sprints at the target with the bomber tag")
check(n.tifMove.direct ~= nil and n.tifMove.direct.x == 0, "clear flat ground: straight line at the target")
check(n.tifFire.want == false, "never fires")
check(#n.emitted == 0, "no ring while far away")

n.tifBomberRingDef = B.RINGS[1]
n.pos = Vector(600, 0, 0)
T = 2
B.Think(n, c, T)
check(n.emitted[1] == "TIF.BomberRing", "rings once inside the ring distance")
local ringAt = T
T = 2.2
B.Think(n, c, T)
check(#n.emitted == 1, "rings only once")
check(#blasts == 0, "no blast before the ring ends")

n.pos = Vector(140, 0, 0)
T = ringAt + 2.85 - 0.75
B.Think(n, c, T)
check(#played == 1 and played[1].n == "mwbm_arrive1" and played[1].o.root, "close in time for the long arrival: lunge with root motion")
T = T + 0.3
B.Think(n, c, T)
check(#played == 1, "arrival not restarted")
T = ringAt + 2.86
B.Think(n, c, T)
check(#blasts == 1 and blasts[1].r == 420 and blasts[1].d == 260, "detonates at the ring's blast time")
check(n.stoppedSnd[1] == "TIF.BomberRing", "ring stopped on the blast")
check(n.tifDead and n.nw.tif_bomber_phone == false, "bomber dies in the blast, phone gone")
check(n.tifGibbed and #spawned == 1 and spawned[1].cls == "prop_ragdoll"
	and (spawned[1].model == B.GIBS[1] or spawned[1].model == B.GIBS[2]), "blast leaves a zombie torso or legs gib, no body")
B.Think(n, c, T + 1)
check(#blasts == 1, "one blast only")

local k = mk(500)
k.tifBomberRingDef = B.RINGS[1]
k.tifAware = TIF.AWARE.ENGAGED
T = 10
B.Think(k, c, T)
check(#k.emitted == 1, "second bomber rings")
k.tifDead = true
hooks.TIF_SoldierKilled(k)
check(k.stoppedSnd[1] == "TIF.BomberRing", "shot dead: ring stops")
check(#blasts == 1, "shot dead: no blast")

local s = mk(150)
s.tifBomberRingDef = B.RINGS[2]
s.tifAware = TIF.AWARE.ENGAGED
T = 20
B.Think(s, c, T)
check(s.emitted[1] == "TIF.BomberRing2", "short ring starts close")
T = 20 + 0.86 - 0.3
B.Think(s, c, T)
local last = played[#played]
local note = last.t + CLIPS[last.n].dur * B.ARRIVE[last.n]
check(last.t >= 20 and math.abs(note - (20 + 0.86)) < 0.2, "short ring: an arrival whose explode note lands on the blast")
T = 20 + 0.87
B.Think(s, c, T)
check(#blasts == 2, "short ring detonates near its end")

local d = mk(100)
d.tifArch.bomber = true
d.tifBomberArmed, d.tifBomberState = true, B.NW_CHARGE
d.tifLastHitGroup = HITGROUP_HEAD
check(B.Pain(d) == "mwbm_pain_head_1", "head hit while charging: arm-raised head pain")
d.tifLastHitGroup = HITGROUP_LEFTLEG
check(B.Pain(d) == "mwbm_pain_legs_1", "leg hit: leg pain")
local sit = B.DeathSituation(d)
check(sit and sit[1] == "bomber" and sit[2] == "run", "charging death uses the bomber run deaths")
d.vel = Vector(0, 0, 0)
check(B.DeathSituation(d) == nil, "standing still: normal deaths")

local g = mk(3000)
g.tifAware = TIF.AWARE.ENGAGED
T = 30
B.Think(g, c, T)
g.tifAware = TIF.AWARE.SEARCHING
T = 30 + B.GIVE_UP + 1
check(B.Think(g, nil, T) == false and g.nw.tif_bomber == 1, "loses the target for a while before ringing: stands down")

cv.tif_bomber.v = "0"
local o = mk(100)
o.tifAware = TIF.AWARE.ENGAGED
check(B.Think(o, c, 40) == false and o.tifFire.want == false, "tif_bomber 0: no charge, still no gun")

local w = mk(1000)
w.tifAware = TIF.AWARE.ENGAGED
check(B.Straight(w, enemy, Vector(0, 0, 0)) == true, "straight: clear")
wall = true
check(B.Straight(w, enemy, Vector(0, 0, 0)) == false, "straight: wall in the way -> navmesh path")
wall, gap = false, true
check(B.Straight(w, enemy, Vector(0, 0, 0)) == false, "straight: gap in the floor -> navmesh path")
gap = false
check(B.Straight(w, enemy, Vector(0, 0, 200)) == false, "straight: big height change -> navmesh path")
B.Think(w, c, 50)
wall = true
B.Think(w, c, 51)
check(w.tifMove.direct == nil, "direct drive drops when the line closes")
wall = false
local k2 = mk(5000)
k2.TIFSoldier = true
hooks.OnEntityCreated(k2)
check(k2.nw.tif_bomber_phone == true and k2.tifMwPassive == false, "set up at spawn")

print(string.format("bomber: %d passed, %d failed", pass, fail))
