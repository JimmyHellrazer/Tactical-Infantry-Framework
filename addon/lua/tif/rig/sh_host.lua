local TIF = TIF
TIF.Rig = TIF.Rig or {}
local Rig = TIF.Rig

Rig.MW_HOST = "mw_male"

function Rig.Stored(class)
	if not isstring(class) then return nil end

	return Rig.Weapons[class] or weapons.GetStored(class)
end

function Rig.Character(id)
	return Rig.Characters[id or Rig.MW_HOST]
end

function Rig.HostModel(id)
	local c = Rig.Character(id)
	return c and c.model or nil
end

function Rig.Clips(id)
	local c = Rig.Character(id)
	return c and Rig.Packs[c.clips] or nil
end

function Rig.Clip(name, id)
	local clips = Rig.Clips(id)
	return clips and clips[name] or nil
end

local cvSeatDrop = CreateConVar("tif_mw_seat_drop", "34", bit.bor(FCVAR_ARCHIVE, FCVAR_REPLICATED),
	"Units the generic MW seat pose sits below a Glide vehicle's seat (vehicles without TIF seat data)")
local GENERIC_SEAT = { "mwck_s0_idle", "mwck_s1_idle", "mwck_s2_idle", "mwck_s3_idle" }

function Rig.SeatPose(veh, n, hostId)
	local pod = istable(veh.seats) and veh.seats[n]
	if not IsValid(pod) then return nil end

	local clips = Rig.Clips(hostId)
	if not clips then return nil end

	local name = GENERIC_SEAT[n] or GENERIC_SEAT[(n % 2 == 1) and 3 or 4]
	if not clips[name] then return nil end

	local lp = veh:WorldToLocal(pod:GetPos()) - Vector(0, 0, cvSeatDrop:GetFloat())
	local lyaw = veh:WorldToLocalAngles(pod:GetAngles()).y + 90
	return { lp = lp, yaw = lyaw, clip = name, driver = n == 1, exact = true }
end

if SERVER then
	function Rig.SetDoor(veh, index, ratio)
		veh:SetNW2Float("tif_door" .. index, math.Clamp(ratio, 0, 1))
		veh.tifHasDoors = true
		veh:SetNW2Bool("tif_doors", true)
	end

	function Rig.Launch(npc, def, class, pos, dir)
		local p = def and def.projectile
		if not p then return nil end

		if TIF.Projectiles.Def(class) then
			return TIF.Projectiles.Launch(npc, class, p, pos, dir)
		end

		local e = ents.Create(p.entity or "tif_rocket")
		if not IsValid(e) then return nil end

		e:SetPos(pos)
		e:SetAngles(dir:Angle())

		if e.Setup then
			e:Setup(p, dir, npc)
		end

		e:Spawn()
		e:Activate()
		return e
	end
end

function Rig.WeaponDef(class)
	local stored = Rig.Stored(class)
	return stored and istable(stored.TIFDef) and stored.TIFDef or nil
end

local KIND = { pistol = "pistol", pump = "shotgun", rpg = "rpg", mg = "lmg", smg = "smg" }

function Rig.WeaponKind(class)
	local def = class and Rig.WeaponDef(class)
	return KIND[string.lower(def and tostring(def.hold or "") or "")] or "rifle"
end

function Rig.WeaponClasses()
	local out = {}
	for class, w in pairs(Rig.Weapons) do
		if istable(w.TIFDef) and w.Primary and (w.Primary.ClipSize or 0) > 0 then
			out[#out + 1] = class
		end
	end

	table.sort(out)
	return out
end

Rig.FrameForPhase = Rig.ClipFrameForPhase

function Rig.StrideRate(clip)
	return clip.stride_rate or clip.phase_rate or 1 / math.max(0.1, clip.dur)
end

function Rig.Skeleton(model)
	return Rig.PMS.Skeleton(model)
end

function Rig.MapFor(hostModel, visualModel)
	return Rig.PMS.MapFor(hostModel, visualModel)
end

if CLIENT then
	function Rig.Solve(ent, map)
		Rig.PMS.Solve(ent, map, nil, nil)
	end
end
