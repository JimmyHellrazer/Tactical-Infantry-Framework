local TIF = TIF
TIF.Action = TIF.Action or {}
local Act = TIF.Action
local AW = TIF.AWARE

TIF.Bomber = TIF.Bomber or {}
local B = TIF.Bomber

B.RINGS = {
	{ name = "TIF.BomberRing", file = "tif/bomber/ringtone.ogg", blastAt = 2.85 },
	{ name = "TIF.BomberRing2", file = "tif/bomber/ringtone2.ogg", blastAt = 0.86 },
}
B.RUN_SPEED = 200
B.RING_PAD = 70
B.RING_MIN = 170
B.ARRIVE_DIST = 170
B.REPATH = 0.4
B.GIVE_UP = 14
B.CHARGE = { "mwbm_charge1", "mwbm_charge2", "mwbm_charge3" }
B.ARRIVE = { mwbm_arrive1 = 22 / 31, mwbm_arrive2 = 14 / 36, mwbm_arrive3 = 9 / 28, mwbm_arrive4 = 10 / 27 }
B.NW_OFF, B.NW_ARMED, B.NW_CHARGE = 0, 1, 2
B.ACCEL = 2600
B.DIRECT_MAX = 2500
B.DIRECT_EVERY = 0.25
B.DIRECT_STEP = 64
B.DIRECT_DZ = 36
B.GIBS = { "models/Gibs/Fast_Zombie_Torso.mdl", "models/Zombie/Classic_legs.mdl" }
B.GIB_SPEED = { 260, 520 }

local cvOn = CreateConVar("tif_bomber", "1", FCVAR_ARCHIVE + FCVAR_NOTIFY,
	"Suicide bombers charge and detonate (1) or behave as unarmed riflemen (0)")
local cvDamage = CreateConVar("tif_bomber_damage", "260", FCVAR_ARCHIVE, "Suicide bomber blast damage at the centre")
local cvRadius = CreateConVar("tif_bomber_radius", "420", FCVAR_ARCHIVE, "Suicide bomber blast radius")

for _, ring in ipairs(B.RINGS) do
	sound.Add({ name = ring.name, channel = CHAN_STATIC, volume = 1, level = 82, pitch = 100, sound = ring.file })
	ring.dist = math.max(B.RING_MIN, ring.blastAt * B.RUN_SPEED + B.RING_PAD)
end

local function ring_of(npc)
	if not npc.tifBomberRingDef then
		npc.tifBomberRingDef = B.RINGS[math.random(#B.RINGS)]
	end

	return npc.tifBomberRingDef
end

function B.Is(npc)
	return npc.tifArch and npc.tifArch.bomber == true
end

local function no_drop() end

local function setup(npc)
	if npc.tifBomberSetup then return end

	npc.tifBomberSetup = true
	npc.tifBomberState = B.NW_ARMED
	npc.TIFDropWeapon = no_drop
	npc.tifMwPassive = false
	npc.tifPendingReact = nil
	npc.loco:SetAcceleration(B.ACCEL)
	npc:SetTIFWeapon("")
	npc:SetNW2Int("tif_bomber", B.NW_ARMED)
	npc:SetNW2Bool("tif_bomber_phone", true)
end

local function set_state(npc, s)
	if npc.tifBomberState == s then return end

	npc.tifBomberState = s
	npc:SetNW2Int("tif_bomber", s)
end

local function stop_ring(npc)
	if npc.tifBomberRing then
		npc:StopSound(ring_of(npc).name)
		npc.tifBomberRing = nil
	end
end

local function disarm(npc)
	stop_ring(npc)
	npc.tifBomberArmed, npc.tifBomberArrive, npc.tifBomberTarget = nil, nil, nil
	set_state(npc, B.NW_ARMED)
end

function B.Detonate(npc)
	if not IsValid(npc) or npc.tifBomberBlown then return end

	npc.tifBomberBlown = true
	stop_ring(npc)

	local pos = npc:WorldSpaceCenter()
	local ed = EffectData()
	ed:SetOrigin(pos)
	ed:SetMagnitude(1)
	ed:SetScale(1)
	util.Effect("Explosion", ed, true, true)
	util.Effect("HelicopterMegaBomb", ed, true, true)
	util.ScreenShake(pos, 14, 160, 1.2, cvRadius:GetFloat() * 2.5)
	util.Decal("Scorch", pos + Vector(0, 0, 8), pos - Vector(0, 0, 64), npc)

	npc:SetNW2Bool("tif_bomber_phone", false)
	npc.tifGibbed = true
	B.Gib(npc, pos)
	util.BlastDamage(npc, npc, pos, cvRadius:GetFloat(), cvDamage:GetFloat())

	if IsValid(npc) and not npc.tifDead and npc:Health() > 0 then
		local d = DamageInfo()
		d:SetDamage(npc:Health() + 500)
		d:SetDamageType(DMG_BLAST)
		d:SetAttacker(npc)
		d:SetInflictor(npc)
		d:SetDamagePosition(pos)
		d:SetDamageForce(Vector(0, 0, 9000))
		npc:TakeDamageInfo(d)
	end

	if TIF.Event then
		TIF.Event("bomber", "detonated ", npc:EntIndex())
	end

	hook.Run("TIF_BomberDetonated", npc, pos)
end

function B.Gib(npc, pos)
	local model = B.GIBS[math.random(#B.GIBS)]
	local rag = util.IsValidRagdoll(model)
	local e = ents.Create(rag and "prop_ragdoll" or "prop_physics")
	if not IsValid(e) then return nil end

	e:SetModel(model)
	e:SetPos(npc:GetPos() + Vector(0, 0, 24))
	e:SetAngles(Angle(math.random(-30, 30), math.random(0, 359), math.random(-30, 30)))
	e:Spawn()
	e:Activate()
	e:SetCollisionGroup(COLLISION_GROUP_DEBRIS)

	local dir = VectorRand()
	dir.z = math.abs(dir.z) + 0.8
	dir:Normalize()
	local vel = dir * math.Rand(B.GIB_SPEED[1], B.GIB_SPEED[2])

	for i = 0, e:GetPhysicsObjectCount() - 1 do
		local ph = e:GetPhysicsObjectNum(i)
		if IsValid(ph) then
			ph:Wake()
			ph:SetVelocity(vel + VectorRand() * 60)
			ph:AddAngleVelocity(VectorRand() * 400)
		end
	end

	local ed = EffectData()
	ed:SetOrigin(pos)
	ed:SetScale(6)
	util.Effect("BloodImpact", ed, true, true)
	util.Decal("Blood", pos, pos - Vector(0, 0, 96), npc)

	local keep = GetConVar("tif_corpse_time")
	local t = keep and keep:GetFloat() or 60
	if t > 0 then
		SafeRemoveEntityDelayed(e, t)
	end

	return e
end

local dirTr = { mins = Vector(-12, -12, 20), maxs = Vector(12, 12, 60), mask = MASK_NPCSOLID }
local groundTr = { mask = MASK_NPCSOLID_BRUSHONLY }

function B.Straight(npc, target, pos)
	local from = npc:GetPos()
	local d = pos - from
	d.z = 0
	local len = d:Length()
	if len < 1 or len > B.DIRECT_MAX or math.abs(pos.z - from.z) > B.DIRECT_DZ * 2 then return false end

	dirTr.start, dirTr.endpos, dirTr.filter = from, Vector(pos.x, pos.y, from.z), { npc, target }
	if util.TraceHull(dirTr).Hit then return false end

	local n = math.max(1, math.ceil(len / B.DIRECT_STEP))
	local lastZ = from.z
	for i = 1, n do
		local k = i / n
		local p = Vector(from.x + d.x * k, from.y + d.y * k, lastZ)
		groundTr.start, groundTr.endpos = p + Vector(0, 0, 30), p - Vector(0, 0, B.DIRECT_DZ + 30)
		local tr = util.TraceLine(groundTr)
		if not tr.Hit or tr.StartSolid or tr.HitNormal.z < 0.7 or math.abs(tr.HitPos.z - lastZ) > B.DIRECT_DZ then
			return false
		end

		lastZ = tr.HitPos.z
	end

	return true
end

local function target_of(npc, c)
	if c and IsValid(c.ent) and TIF.IsLiveCombatant(c.ent) then
		return c.ent, (c.visible and c.ent:GetPos()) or c.pos
	end

	return nil, nil
end

local function start_ring(npc, now)
	npc.tifBomberRing = now
	npc:EmitSound(ring_of(npc).name)
	TIF.Say(npc, "contact", 0.5)

	if TIF.Event then
		TIF.Event("bomber", "ringing ", npc:EntIndex())
	end
end

local function try_arrive(npc, now, dist)
	if npc.tifBomberArrive or dist > B.ARRIVE_DIST then return end

	local left = ring_of(npc).blastAt - (now - npc.tifBomberRing)
	local names = {}

	for name, u in pairs(B.ARRIVE) do
		local clip = Act.Clip(npc, name)
		if clip and clip.dur * u <= left + 0.1 then
			names[#names + 1] = { name = name, lead = clip.dur * u }
		end
	end

	if #names == 0 then return end

	table.sort(names, function(a, b) return a.lead > b.lead end)
	local pick = names[1]
	if left - pick.lead > 0.15 then return end

	TIF.Move.Stop(npc)

	if Act.Play(npc, pick.name, { root = true, clear = true, lockOK = true }) then
		npc.tifBomberArrive = pick.name
	end
end

function B.Think(npc, c, now)
	if not B.Is(npc) then return false end

	setup(npc)

	if npc.tifBomberBlown then return true end

	npc.tifFire.want = false

	if not cvOn:GetBool() then
		if npc.tifBomberArmed then disarm(npc) end
		return false
	end

	if npc.tifBomberRing and now - npc.tifBomberRing >= ring_of(npc).blastAt then
		B.Detonate(npc)
		return true
	end

	local st = npc.tifAware or AW.UNAWARE
	local ent, pos = target_of(npc, c)

	if ent and (st == AW.ENGAGED or st == AW.ALERTED) then
		npc.tifBomberArmed = true
		npc.tifBomberTarget = ent
		npc.tifBomberSeen = now
	elseif npc.tifBomberArmed and not npc.tifBomberRing and now - (npc.tifBomberSeen or 0) > B.GIVE_UP then
		disarm(npc)
		return false
	end

	if not npc.tifBomberArmed then return false end

	if TIF.CoverBehave and TIF.CoverBehave.In(npc) then
		TIF.CoverBehave.Leave(npc, "bomber charge")
	end

	if TIF.ProneB and TIF.ProneB.Is(npc) then
		TIF.ProneB.GetUp(npc)
		return true
	end

	set_state(npc, B.NW_CHARGE)
	npc.tifMode = TIF.Anim.MODE_RELAXED
	npc.tifStance = TIF.Anim.STANCE_STAND or 0
	npc.tifFace = nil

	if npc.tifBomberArrive then
		if not (npc.tifAct and npc.tifAct.name == npc.tifBomberArrive) then
			npc.tifBomberArrive = nil
		else
			TIF.Move.Stop(npc)
			return true
		end
	end

	pos = pos or (IsValid(npc.tifBomberTarget) and npc.tifBomberTarget:GetPos())
	if not pos then return true end

	local dist = npc:GetPos():Distance(pos)

	if not npc.tifBomberRing and dist <= ring_of(npc).dist then
		start_ring(npc, now)
	end

	if npc.tifBomberRing then
		try_arrive(npc, now, dist)
		if npc.tifBomberArrive then return true end
	end

	if npc.tifAct then return true end

	if now >= (npc.tifBomberDirectT or 0) then
		npc.tifBomberDirectT = now + B.DIRECT_EVERY
		npc.tifBomberDirect = B.Straight(npc, npc.tifBomberTarget, pos)
	end

	if npc.tifBomberDirect or now >= (npc.tifBomberPath or 0) then
		npc.tifBomberPath = now + B.REPATH
		TIF.Move.SetGoal(npc, pos, "sprint", "bomber")
	end

	local m = npc.tifMove
	if m then
		m.direct = (npc.tifBomberDirect and m.goal) and pos or nil
	end

	return true
end

function B.Pain(npc, dmg)
	if not (npc.tifBomberArmed and npc.tifBomberState == B.NW_CHARGE) then return nil end

	local hg = npc.tifLastHitGroup or HITGROUP_GENERIC
	local region = (hg == HITGROUP_HEAD and "head") or ((hg == HITGROUP_LEFTLEG or hg == HITGROUP_RIGHTLEG) and "legs") or "torso"
	local list = {}

	for i = 1, 4 do
		local n = "mwbm_pain_" .. region .. "_" .. i
		if Act.Clip(npc, n) then
			list[#list + 1] = n
		end
	end

	return #list > 0 and list[math.random(#list)] or nil
end

function B.DeathSituation(npc)
	if npc.tifBomberArmed and npc.tifBomberState == B.NW_CHARGE and npc.loco:GetVelocity():Length2D() > 90 then
		return { "bomber", "run" }
	end

	return nil
end

hook.Add("TIF_SoldierKilled", "tif_bomber", function(npc)
	if npc.tifBomberSetup then
		stop_ring(npc)
		npc:SetNW2Bool("tif_bomber_phone", false)
	end
end)

hook.Add("EntityRemoved", "tif_bomber", function(ent)
	if ent.tifBomberRing and ent.tifBomberRingDef then
		ent:StopSound(ent.tifBomberRingDef.name)
	end
end)

hook.Add("OnEntityCreated", "tif_bomber", function(ent)
	timer.Simple(0, function()
		if IsValid(ent) and ent.TIFSoldier and not ent.tifDead and B.Is(ent) then
			setup(ent)
		end
	end)
end)
