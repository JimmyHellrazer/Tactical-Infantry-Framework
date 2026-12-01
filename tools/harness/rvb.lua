local pass, fail = 0, 0
local function check(c, what) if c then pass = pass + 1 else fail = fail + 1 print("FAIL: " .. what) end end
SERVER, CLIENT = true, false
function istable(x) return type(x) == "table" end
function isfunction(x) return type(x) == "function" end
function IsValid(e) return e ~= nil and e ~= false and (type(e) ~= "table" or not e.removed) end
NULL = false
local VM = {}
VM.__index = VM
function Vector(x, y, z) if type(x) == "table" then return Vector(x.x, x.y, x.z) end return setmetatable({ x = x or 0, y = y or 0, z = z or 0 }, VM) end
function VM.__add(a, b) return Vector(a.x + b.x, a.y + b.y, a.z + b.z) end
function VM.__sub(a, b) return Vector(a.x - b.x, a.y - b.y, a.z - b.z) end
function VM.__mul(a, b) if type(a) == "number" then a, b = b, a end return Vector(a.x * b, a.y * b, a.z * b) end
function VM:Length() return math.sqrt(self.x * self.x + self.y * self.y + self.z * self.z) end
function VM:Distance(o) return (self - o):Length() end
function VM:DistToSqr(o) local d = self - o return d.x * d.x + d.y * d.y + d.z * d.z end
function VM:Dot(o) return self.x * o.x + self.y * o.y + self.z * o.z end
function VM:Mul(k) self.x, self.y, self.z = self.x * k, self.y * k, self.z * k end
vector_origin = Vector(0, 0, 0)
function VectorRand() return Vector(0, 0, 0) end
function Angle(p, y, r) return { p = p or 0, y = y or 0, r = r or 0 } end
math.Rand = function(a, b) return (a + b) / 2 end
math.AngleDifference = function(a, b) local d = (a - b) % 360 if d > 180 then d = d - 360 end return d end
math.NormalizeAngle = function(a) return math.AngleDifference(a, 0) end
math.Clamp = function(v, a, b) return math.max(a, math.min(b, v)) end
local cv = {}
function CreateConVar(n, d) local c = { v = d } c.GetBool = function() return tonumber(c.v) ~= 0 end cv[n] = c return c end
FCVAR_ARCHIVE, FCVAR_NOTIFY = 1, 2
MOVETYPE_NONE, MOVETYPE_CUSTOM = 0, 11
COLLISION_GROUP_IN_VEHICLE, COLLISION_GROUP_NPC = 10, 9
MASK_NPCSOLID_BRUSHONLY = 1
IN_ATTACK = 1
util = { TraceLine = function(t) return { Hit = true, HitPos = Vector(t.start.x, t.start.y, 0) } end,
	IsValidModel = function(m) return m ~= "" end }
local hooks = {}
hook = { Add = function(ev, id, f) hooks[ev] = f end, Run = function() end }
local T = 100
function CurTime() return T end
local players = {}
player = { Iterator = function() local i = 0 return function() i = i + 1 if players[i] then return i, players[i] end end end }
math.random = function() return 0 end

local puppets = {}
ents = { Create = function(cls)
	local p = { cls = cls, nw = {}, bg = {} }
	function p:SetModel(m) self.model = m end
	function p:SetPos() end function p:SetAngles() end function p:Spawn() end
	function p:SetParent(g) self.parent = g end
	function p:SetSoldier(s) self.soldier = s end
	function p:SetSkin(s) self.skin = s end
	function p:SetBodygroup(i, v) self.bg[i] = v end
	function p:SetNW2String(k, v) self.nw[k] = v end
	function p:Remove() self.removed = true end
	puppets[#puppets + 1] = p
	return p
end }

local function solve(tl)
	local yaw = math.deg(math.atan2(tl.y, tl.x))
	local pitch = math.deg(math.atan2(tl.z, math.sqrt(tl.x * tl.x + tl.y * tl.y)))
	return yaw, pitch
end

RVB = {
	GetWeapons = function(g) return { g.w } end,
	WeaponState = function(g) g.st = g.st or { yaw = 0, pitch = 0, rounds = { 100 }, spares = { 4 }, reloadEnd = 0 } return g.st end,
	MountSolve = function(_, _, tl) return solve(tl) end,
	TurretClamp = function(w, y, p) return math.Clamp(y, w.yawMin, w.yawMax), math.Clamp(p, w.pitchMin, w.pitchMax) end,
	TurretPoint = function(_, p) return Vector(p) end,
	WeaponOperator = function() return 2, nil end,
	WeaponForSeat = function(g) return g.w end,
}
REmp = { Active = {} }

local function mkgun(x, y, opts)
	opts = opts or {}
	local g = { pos = Vector(x, y, 0), IsEmplacement = true, GunnerSeat = 2, Seats = { {}, { pos = Vector(-30, 0, 0) } },
		w = { yawMin = -85, yawMax = 85, pitchMin = -25, pitchMax = 25, rpm = opts.rpm or 500, yawPivot = Vector(0, 0, 20), pitchPivot = Vector(0, 0, 20), elevationSpeed = 60 },
		nw = {} }
	function g:GetPos() return self.pos end
	function g:GetUp() return Vector(0, 0, self.tipped and 0.1 or 1) end
	function g:WorldToLocal(p) return p - self.pos end
	function g:LocalToWorld(p) return self.pos + p end
	function g:GetForward() return Vector(1, 0, 0) end
	function g:GetAngles() return Angle(0, 0, 0) end
	function g:GetEmpGunner() return self.gunner end
	function g:SetEmpGunner(e) self.gunner = e end
	function g:GetDestroyed() return self.destroyed == true end
	function g:GetClass() return "rvb_emp_m2" end
	function g:EntIndex() return 50 end
	function g:SetNW2Int(k, v) self.nw = self.nw or {} self.nw[k] = v end
	function g:GetNW2Int(k, d) return self.nw and self.nw[k] or d end
	g.VehicleThink = function(self) self.gunner = NULL end
	REmp.Active[g] = true
	return g
end

local function mknpc(x, y, opts)
	opts = opts or {}
	local n = { pos = Vector(x, y, 0), tifFire = {}, tifMove = {}, tifArch = opts.arch or { id = "rifleman", spread = 2.2 },
		nw = {}, coll = COLLISION_GROUP_NPC, side = opts.side or "a", TIFSoldier = true, hp = 100 }
	function n:GetPos() if self.parent then return self.parent:LocalToWorld(self.lp or Vector()) end return self.pos end
	function n:GetAngles() return Angle(0, 0, 0) end
	function n:WorldSpaceCenter() return self:GetPos() + Vector(0, 0, 40) end
	function n:GetCollisionGroup() return self.coll end
	function n:SetCollisionGroup(c) self.coll = c end
	function n:SetMoveType(m) self.mt = m end
	function n:SetParent(p) self.parent = p or nil end
	function n:SetLocalPos(p) self.lp = p end
	function n:SetLocalAngles() end
	function n:SetNotSolid(b) self.notsolid = b end
	function n:SetNW2Bool(k, v) self.nw[k] = v end
	function n:SetNW2Entity(k, v) self.nw[k] = v end
	function n:GetNW2String() return "models/helmet.mdl#3" end
	function n:SetPos(p) self.pos = p end
	function n:SetAngles() end
	function n:GetModel() return "models/tif_mw/mw_male.mdl" end
	function n:GetTIFVisual() return "models/ins.mdl" end
	function n:GetTIFSkin() return 2 end
	function n:GetTIFBodygroups() return "1 0 3" end
	function n:EntIndex() return 7 end
	function n:GetVelocity() return Vector(0, 0, 0) end
	n.loco = { SetVelocity = function() end }
	return n
end

local goals = {}
TIF = {
	AWARE = { UNAWARE = 0, ALERTED = 2, ENGAGED = 3 },
	Anim = { MODE_RELAXED = 0, MODE_AIM = 1, STANCE_STAND = 0 },
	REL_ALLY = 1, REL_HOSTILE = -1,
	Relation = function(a, b) return a.side == b.side and 1 or -1 end,
	IsLiveCombatant = function(e) return IsValid(e) and not e.dead end,
	Soldiers = {},
	Move = { Stop = function(n) n.tifMove.goal = nil end,
		SetGoal = function(n, pos, speed, tag) goals[#goals + 1] = { pos = pos, speed = speed, tag = tag } n.tifMove.goal = pos return true end },
	Action = { Clear = function() end },
	CoverBehave = { In = function() return false end },
	Event = function() end,
}
assert(loadfile(ROOT .. "tif/compat/sv_rvb.lua"))()
local R = TIF.RVB

local enemy = mknpc(1500, 0, { side = "b" })
local c = { ent = enemy, pos = enemy:GetPos(), visible = true, seenAt = T }

check(R.Available(), "available with RVB loaded")
local gun = mkgun(0, 0)
local far = mkgun(5000, 0)
local s1 = mknpc(-200, 0)
TIF.Soldiers = { s1 }

check(R.Consider(s1, c, T) == true and s1.tifRVBGo and s1.tifRVBGo.gun == gun and gun.tifClaim == s1, "engaged soldier heads for the nearest free gun")
local s2 = mknpc(-150, 30)
check(R.Consider(s2, c, T) == false, "a claimed gun isn't taken by a second soldier")
check(R.Consider(s1, c, T) == false, "already going: no new claim")

local back = { ent = mknpc(-1500, 0, { side = "b" }), pos = Vector(-1500, 0, 0), visible = true, seenAt = T }
local s3 = mknpc(100, 100)
check(R.Consider(s3, back, T) == false, "target behind the gun (outside its arc): no claim")

local ld = mknpc(-100, 0, { arch = { id = "leader" } })
check(R.Consider(ld, c, T) == false, "leaders don't man guns")
local bm = mknpc(-100, 0, { arch = { id = "bomber", bomber = true } })
check(R.Consider(bm, c, T) == false, "bombers don't man guns")
local fo = mknpc(-100, 0)
fo.tifSquad = { order = { kind = "follow" } }
check(R.Consider(fo, c, T) == false, "a squad following its leader doesn't man guns")
local close = { ent = enemy, pos = Vector(100, 0, 0), visible = true, seenAt = T }
local s4 = mknpc(-100, -100)
check(R.Consider(s4, close, T) == false, "enemy right at the gun: no claim")

check(R.Think(s1, c, T) == true and goals[#goals].tag == "rvb" and goals[#goals].speed == "run", "runs to the seat with the rvb move tag")
s1.pos = Vector(-30, 0, 0)
T = T + 0.1
check(R.Think(s1, c, T) == true and s1.tifRVB and gun.tifGunner == s1, "at the seat: mounts")
local pup = gun.tifPuppet
check(pup and pup.cls == "tif_rvb_gunner" and pup.model == "models/ins.mdl" and pup.skin == 2 and pup.bg[0] == 1 and pup.bg[2] == 3, "stand-in wears the soldier's visible model, skin and bodygroups")
check(pup.nw.tif_parts == "models/helmet.mdl#3", "and his modular parts")
check(gun:GetEmpGunner() == pup, "the stand-in is the gun's networked gunner")
check(s1.parent == gun and s1.mt == MOVETYPE_NONE and s1.notsolid and s1.nw.tif_rvb == true and s1.tifNoDeathClip == true, "soldier seated: parented, frozen, not solid, body hidden, no pain clips")

local ctl, op = RVB.WeaponOperator(gun, gun.w)
check(ctl == 2 and op == s1, "RVB sees the soldier as the operator (bullets credited to him)")
gun:VehicleThink(0.1)
check(gun:GetEmpGunner() == pup, "the gun's own think no longer resets the gunner")

T = T + 0.1
R.Think(s1, c, T)
check(gun.tifAim and math.abs(gun.tifAim.x - 1500) < 1 and math.abs(gun.tifAim.z - 40) < 1, "aims at the visible enemy")
check(gun.tifTrigger == false, "gun not on target yet: holds fire")
check(gun:RVBWeaponAimPos(2, s1, gun.w) == gun.tifAim, "RVB slews toward the soldier's aim point")
gun.st.yaw, gun.st.pitch = 0, select(2, solve(gun:WorldToLocal(gun.tifAim)))
T = T + 0.1
R.Think(s1, c, T)
check(gun.tifTrigger == false, "settles on the gun before the first burst")
T = T + 0.8
R.Think(s1, c, T)
check(gun.tifTrigger == true and gun:RVBWeaponTrigger(2, s1, gun.w) == true, "on target: fires")
local onT, offT = 0, 0
for _ = 1, 60 do T = T + 0.1 R.Think(s1, c, T) if gun.tifTrigger then onT = onT + 1 else offT = offT + 1 end end
check(onT > 10 and offT > 10, "bursts with pauses (" .. onT .. " on / " .. offT .. " off)")

local ally = mknpc(700, 5)
TIF.Soldiers = { s1, ally }
local s1rec = s1.tifRVB
s1rec.burstEnd, s1rec.nextBurst = 0, 0
T = T + 0.1
R.Think(s1, c, T)
check(gun.tifTrigger == false, "ally in the line of fire: holds")
TIF.Soldiers = { s1 }

local ply = { side = "a", IsPlayer = function() return true end, KeyDown = function() return true end }
check(gun:RVBWeaponTrigger(2, ply, gun.w) == true, "players still fire with the attack key")

c.visible = false
c.seenAt = T
T = T + 1
R.Think(s1, c, T)
check(gun.tifAim ~= nil, "lost sight: keeps suppressing the last known spot")
T = T + 5
R.Think(s1, c, T)
check(gun.tifTrigger == false, "after a few seconds: stops")
T = T + 30
check(R.Think(s1, c, T) == false and not s1.tifRVB, "quiet for 25 s: gets off")
check(s1.parent == nil and s1.mt == MOVETYPE_CUSTOM and s1.notsolid == false and s1.nw.tif_rvb == false and s1.tifNoDeathClip == nil, "soldier restored on dismount")
check(gun.tifGunner == nil and not gun:GetEmpGunner() and pup.removed, "gun freed, stand-in removed")
check(R.Consider(s1, { ent = enemy, pos = enemy:GetPos(), visible = true, seenAt = T }, T) == false, "cooldown before manning again")

local function seat(n, g)
	n.tifRVBGo = { gun = g, t0 = T }
	n.pos = Vector(g.pos.x - 30, g.pos.y, 0)
	R.Think(n, nil, T)
	return n.tifRVB ~= nil
end

local s5 = mknpc(0, 0)
check(seat(s5, gun), "second soldier seats")
local flank = { ent = mknpc(-200, 50, { side = "b" }), pos = Vector(-200, 50, 0), visible = true, seenAt = T }
check(R.Think(s5, flank, T) == false and not s5.tifRVB, "enemy close behind the gun: gets off to fight")

local s6 = mknpc(0, 0)
seat(s6, gun)
hooks.TIF_SoldierKilled(s6)
check(not s6.tifRVB and s6.tifNoDeathClip == true and gun.tifGunner == nil, "killed on the gun: freed, ragdolls without a death clip")

local s7 = mknpc(0, 0)
seat(s7, gun)
local friend = { side = "a" }
hooks.PlayerUse(friend, gun)
check(not s7.tifRVB, "a friendly player taking the gun gets the soldier off")
local s8 = mknpc(0, 0)
T = T + 2
seat(s8, gun)
hooks.PlayerUse({ side = "b" }, gun)
check(s8.tifRVB ~= nil, "an enemy player can't kick him off")
hooks.EntityRemoved(gun)
check(not s8.tifRVB, "gun deleted: soldier gets off")

local s9 = mknpc(0, 0)
seat(s9, gun)
gun.tipped = true
check(R.Think(s9, c, T) == false and not s9.tifRVB, "gun knocked over: gets off")
gun.tipped = false

local s10 = mknpc(0, 0)
seat(s10, gun)
gun.st.spares[1] = 0
c.visible = true
R.Think(s10, c, T)
check(gun.st.spares[1] == R.SPARES, "spare belts topped up")
check(gun.nw and gun.nw.rvbt_s1 == R.SPARES, "the gun shows the topped-up belts of its current ammo type")
local cl = io.open(ROOT .. "tif/compat/cl_rvb.lua"):read("*a")
check(cl:find("self.EmpPlayerSeq = keep", 1, true) ~= nil, "the kneel fallback is put back after drawing")
cv.tif_rvb_ammo.v = "0"
gun.st.spares[1], gun.st.rounds[1] = 0, 0
check(R.Think(s10, c, T) == false and not s10.tifRVB, "ammo top-up off and dry: gets off")
cv.tif_rvb_ammo.v = "1"

local hl2 = { side = "a", IsNPC = function() return true end, MountedRVBGun = gun }
local dmg = { GetAttacker = function() return hl2 end }
check(hooks.EntityTakeDamage(s1, dmg) == true, "allied HL2 gunner on an RVB gun can't hurt TIF allies")
hl2.side = "b"
check(hooks.EntityTakeDamage(s1, dmg) == nil, "hostile one still can")

local pg = mkgun(8000, 0)
check(R.FindGun(Vector(7700, 0, 0)) == pg and R.FindGun(Vector(7000, 0, 0)) == nil, "a post finds the emplacement within 600 u")
local ps = mknpc(7700, 0)
ps.tifRVBPost = pg
T = T + 1
check(R.GoPost(ps, T) == true and ps.tifRVBGo and ps.tifRVBGo.posted, "posted gunner heads to his gun with nobody around")
ps.pos = Vector(pg.pos.x - 30, pg.pos.y, 0)
R.Think(ps, nil, T)
check(ps.tifRVB and ps.tifRVB.posted, "and mounts as a posted gunner")
T = T + 40
check(R.Think(ps, nil, T) == true and ps.tifRVB, "quiet for 40 s: a posted gunner stays on")
local behind = { ent = mknpc(6000, 0, { side = "b" }), pos = Vector(6000, 0, 0), visible = true, seenAt = T }
R.Think(ps, behind, T)
T = T + 10
behind.seenAt = T
check(R.Think(ps, behind, T) == true and ps.tifRVB, "target outside the arc for 10 s, far away: a posted gunner stays on")
local flankP = { ent = mknpc(7800, 50, { side = "b" }), pos = Vector(7800, 50, 0), visible = true, seenAt = T }
check(R.Think(ps, flankP, T) == false and not ps.tifRVB, "flanked: the posted gunner gets off to fight")
ps.tifPrimaryC = flankP
T = T + 25
check(R.GoPost(ps, T) == false, "won't go back while the flanker is still close")
ps.tifPrimaryC = nil
T = T + 2
check(R.GoPost(ps, T) == true, "threat gone: back to the gun")
local pc = mknpc(7700, 100)
pc.tifRVBPost = pg
check(R.Consider(pc, { ent = enemy, pos = enemy:GetPos(), visible = true, seenAt = T }, T) == false, "a gun another posted man is heading for isn't taken")
cv.tif_rvb.v = "0"
check(R.Consider(mknpc(-100, 0), c, T + 100) == false, "tif_rvb 0: nobody mans guns")

print(string.format("passed %d, failed %d", pass, fail))
