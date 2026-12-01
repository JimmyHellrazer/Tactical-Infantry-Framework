local TIF = TIF
local AW = TIF.AWARE

TIF.RVB = TIF.RVB or {}
local R = TIF.RVB

R.CLAIM_DIST = 900
R.CHANCE = 0.7
R.SCAN_EVERY = 2
R.COOLDOWN = 20
R.GIVE_UP = 12
R.MOUNT_DIST = 40
R.REPATH = 0.5
R.MIN_RANGE = 250
R.RANGE = 5000
R.RANGE_INDIRECT = 15000
R.FLANK_DIST = 600
R.OUT_OF_ARC = 6
R.QUIET_LEAVE = 25
R.SUPPRESS_FOR = 4
R.AIM_TOL = 3
R.SPREAD = 1.2
R.JITTER_EVERY = 0.35
R.BURST = { 0.6, 1.6 }
R.PAUSE = { 0.5, 1.2 }
R.SINGLE_RPM = 120
R.SHOT_PAUSE = { 1.4, 2.6 }
R.UPRIGHT = 0.5
R.ALLY_R = 40
R.ALLY_IMPACT = 300
R.SPARES = 3
R.POST_DIST = 600
R.POST_SCAN = 1

local cvOn = CreateConVar("tif_rvb", "1", FCVAR_ARCHIVE + FCVAR_NOTIFY,
	"TIF soldiers man RVB emplacement guns (Realistic Animated Emplacement Weapons), 1/0")
local cvAmmo = CreateConVar("tif_rvb_ammo", "1", FCVAR_ARCHIVE,
	"TIF gunners on RVB emplacements never run out of spare belts (1) or leave the gun when they do (0)")

function R.On()
	return cvOn:GetBool() and R.Available()
end

function R.Available()
	return istable(RVB) and isfunction(RVB.GetWeapons) and isfunction(RVB.WeaponState)
		and isfunction(RVB.MountSolve) and isfunction(RVB.TurretClamp) and istable(REmp) and istable(REmp.Active)
end

local function weapon(gun)
	return RVB.GetWeapons(gun)[1]
end

local function state(gun)
	return RVB.WeaponState(gun, 1)
end

local function seat_local(gun, w, yaw)
	local cfg = gun.Seats and gun.Seats[gun.GunnerSeat or 1]
	local lp = cfg and cfg.pos

	if not lp and gun.AttachmentLocal then
		lp = gun:AttachmentLocal((cfg and cfg.attachment) or "seat_gunner")
	end

	lp = lp or Vector(-35, 0, 8)
	return RVB.TurretPoint and RVB.TurretPoint(w, lp, yaw) or lp
end

R.SeatLocal = seat_local

local function projectile(gun)
	if not gun.EmpProjectileCfg then return nil end

	local ok, pc = pcall(gun.EmpProjectileCfg, gun)
	return ok and pc or nil
end

local function indirect(gun, w)
	local pc = projectile(gun)
	return (w and w.elevationSpeed == 0) or (pc and pc.mode == "indirect") or false
end

local function lobbed(gun)
	local pc = projectile(gun)
	return pc ~= nil and (pc.mode == "lob" or pc.mode == "indirect")
end

function R.InArc(gun, w, pos)
	local s = state(gun)
	local ty, tp = RVB.MountSolve(gun, w, gun:WorldToLocal(pos), s.yaw or 0)
	local cy, cp = RVB.TurretClamp(w, ty, tp)
	local yawOk = math.abs(math.AngleDifference(ty, cy)) < 1
	local pitchOk = indirect(gun, w) or lobbed(gun) or math.abs(tp - cp) < 2
	return yawOk and pitchOk, ty, tp
end

local function upright(gun)
	return gun:GetUp().z > R.UPRIGHT
end

function R.GunFree(gun, npc)
	if not (IsValid(gun) and gun.IsEmplacement) then return false end
	if gun.GetDestroyed and gun:GetDestroyed() then return false end
	if not upright(gun) then return false end
	if IsValid(gun:GetEmpGunner()) or IsValid(gun.NPCOccupant) or IsValid(gun.tifGunner) then return false end

	local claim = gun.tifClaim
	if IsValid(claim) and claim ~= npc and claim.tifRVBGo and claim.tifRVBGo.gun == gun then return false end

	return weapon(gun) ~= nil
end

local function soldier_free(npc)
	if npc.tifDead or npc.tifDying or npc.tifRVB or npc.tifRVBGo then return false end
	if npc.tifVeh or npc.tifHeli or npc.tifBoard or npc.tifLeaving or npc.tifProne or npc.tifDowned
		or npc.tifSurrendered or npc.tifShield or npc.tifMelee or npc.tifThrow or npc.tifBipod or npc.tifCQB
		or npc.tifLaunch or npc.tifMedic or npc.tifKnock then
		return false
	end

	local arch = npc.tifArch
	if arch and (arch.bomber or arch.id == "leader") then return false end

	local sq = npc.tifSquad
	if sq and sq.order and sq.order.kind == "follow" then return false end

	return npc.tifMoraleState ~= "broken"
end

R.SoldierFree = soldier_free

function R.Consider(npc, c, now)
	if npc.tifRVBPost then return R.GoPost(npc, now) end
	if not R.On() or not c or not c.pos then return false end
	if now < (npc.tifRVBNext or 0) or now < (npc.tifRVBScan or 0) then return false end

	npc.tifRVBScan = now + R.SCAN_EVERY

	if not soldier_free(npc) then return false end
	if math.random() > R.CHANCE then return false end

	local pos = npc:GetPos()
	local best, bd

	for gun in pairs(REmp.Active) do
		if IsValid(gun) and R.GunFree(gun, npc) then
			local d2 = gun:GetPos():DistToSqr(pos)

			if d2 <= R.CLAIM_DIST * R.CLAIM_DIST and (not bd or d2 < bd) then
				local w = weapon(gun)
				local range = gun:GetPos():Distance(c.pos)
				local maxR = indirect(gun, w) and R.RANGE_INDIRECT or R.RANGE

				if range >= R.MIN_RANGE and range <= maxR and R.InArc(gun, w, c.pos + Vector(0, 0, 40)) then
					best, bd = gun, d2
				end
			end
		end
	end

	if not best then return false end

	npc.tifRVBGo = { gun = best, t0 = now }
	best.tifClaim = npc

	if TIF.CoverBehave and TIF.CoverBehave.In(npc) then
		TIF.CoverBehave.Leave(npc, "to the gun")
	end

	if TIF.Event then
		TIF.Event("rvb", "going for ", best:GetClass(), " ", best:EntIndex(), ": ", npc:EntIndex())
	end

	return true
end

local function posted_free(npc)
	if npc.tifDead or npc.tifDying or npc.tifRVB or npc.tifRVBGo then return false end
	if npc.tifVeh or npc.tifHeli or npc.tifBoard or npc.tifLeaving or npc.tifProne or npc.tifDowned or npc.tifSurrendered
		or npc.tifShield or npc.tifMelee or npc.tifThrow or npc.tifBipod or npc.tifCQB or npc.tifLaunch or npc.tifKnock then
		return false
	end

	return npc.tifMoraleState ~= "broken"
end

function R.PostGun(npc)
	local gun = npc.tifRVBPost
	if gun == nil then return nil end

	if not (IsValid(gun) and gun.IsEmplacement) then
		npc.tifRVBPost = nil
		return nil
	end

	return gun
end

function R.FindGun(pos, radius)
	if not R.Available() then return nil end

	local best, bd
	local r2 = (radius or R.POST_DIST) ^ 2

	for gun in pairs(REmp.Active) do
		if IsValid(gun) and gun.IsEmplacement and upright(gun) and not (gun.GetDestroyed and gun:GetDestroyed()) then
			local d2 = gun:GetPos():DistToSqr(pos)

			if d2 <= r2 and (not bd or d2 < bd) then
				best, bd = gun, d2
			end
		end
	end

	return best
end

function R.GoPost(npc, now)
	local gun = R.PostGun(npc)
	if not gun or not R.On() then return false end
	if now < (npc.tifRVBNext or 0) or now < (npc.tifRVBScan or 0) then return false end

	npc.tifRVBScan = now + R.POST_SCAN

	if not posted_free(npc) or not R.GunFree(gun, npc) then return false end

	local c = npc.tifPrimaryC
	if c and c.visible and IsValid(c.ent) and c.ent:GetPos():DistToSqr(gun:GetPos()) < R.FLANK_DIST * R.FLANK_DIST
		and not R.InArc(gun, weapon(gun), c.ent:WorldSpaceCenter()) then
		return false
	end

	npc.tifRVBGo = { gun = gun, t0 = now, posted = true }
	gun.tifClaim = npc

	if TIF.CoverBehave and TIF.CoverBehave.In(npc) then
		TIF.CoverBehave.Leave(npc, "to the posted gun")
	end

	if TIF.Event then
		TIF.Event("rvb", "posted gunner going to ", gun:GetClass(), " ", gun:EntIndex(), ": ", npc:EntIndex())
	end

	return true
end

local function place(npc, rec)
	local gun = rec.gun
	local w = weapon(gun)
	local yaw = state(gun).yaw or 0
	npc:SetLocalPos(seat_local(gun, w, yaw))
	npc:SetLocalAngles(Angle(0, yaw, 0))
end

local function wrap_operator()
	if R.opWrapped or not isfunction(RVB.WeaponOperator) then return end

	R.opWrapped = true
	local orig = RVB.WeaponOperator
	RVB.WeaponOperator = function(ent, w)
		if IsValid(ent) and ent.IsEmplacement and IsValid(ent.tifGunner) then
			return ent.GunnerSeat or 2, ent.tifGunner
		end

		return orig(ent, w)
	end
end

local function wrap_gun(gun)
	local F = gun.tifRVBFns

	if not F then
		F = {}
		gun.tifRVBFns = F

		F.think = function(self, dt)
			if IsValid(self.tifGunner) and IsValid(self.tifPuppet) then
				if self:GetEmpGunner() ~= self.tifPuppet then
					self:SetEmpGunner(self.tifPuppet)
				end

				if self.EmpIndirectThink then
					self:EmpIndirectThink(dt)
				end

				local sh = self.EmpShieldEnt
				if IsValid(sh) then
					local s = state(self)
					sh:Follow(self, s.yaw or 0, s.pitch or 0)
				end

				return
			end

			if F.prevThink then
				return F.prevThink(self, dt)
			end
		end

		F.aim = function(self, ctl, op, w)
			if IsValid(self.tifGunner) and op == self.tifGunner then
				return self.tifAim or (self:GetPos() + self:GetForward() * 2000)
			end

			if F.prevAim then
				return F.prevAim(self, ctl, op, w)
			end
		end

		F.trigger = function(self, ctl, op, w)
			if IsValid(self.tifGunner) and op == self.tifGunner then
				return self.tifTrigger == true
			end

			if F.prevTrigger then
				return F.prevTrigger(self, ctl, op, w)
			end

			if IsValid(op) and op:IsPlayer() then
				return op:KeyDown(IN_ATTACK) and RVB.WeaponForSeat(self, ctl) == w
			end

			return false
		end

		F.point = function(self, w)
			if IsValid(self.tifGunner) and self.tifAim then
				return self.tifAim, false
			end

			if F.prevPoint then
				return F.prevPoint(self, w)
			end
		end
	end

	if gun.VehicleThink ~= F.think then
		F.prevThink = gun.VehicleThink
		gun.VehicleThink = F.think
	end

	if gun.RVBWeaponAimPos ~= F.aim then
		F.prevAim = gun.RVBWeaponAimPos
		gun.RVBWeaponAimPos = F.aim
	end

	if gun.RVBWeaponTrigger ~= F.trigger then
		F.prevTrigger = gun.RVBWeaponTrigger
		gun.RVBWeaponTrigger = F.trigger
	end

	if gun.EmpAimPoint ~= F.point then
		F.prevPoint = gun.EmpAimPoint
		gun.EmpAimPoint = F.point
	end
end

local function parse_groups(str)
	local out = {}
	for n in string.gmatch(str or "", "%d+") do
		out[#out + 1] = tonumber(n)
	end

	return out
end

local function make_puppet(npc, gun)
	local p = ents.Create("tif_rvb_gunner")
	if not IsValid(p) then return nil end

	local vis = npc.GetTIFVisual and npc:GetTIFVisual() or ""
	if vis == "" or not util.IsValidModel(vis) then
		vis = npc:GetModel()
	end

	p:SetModel(vis)
	p:SetPos(gun:GetPos())
	p:SetAngles(gun:GetAngles())
	p:Spawn()
	p:SetParent(gun)
	p:SetSoldier(npc)
	p.tifGun = gun

	if npc.GetTIFSkin then
		p:SetSkin(npc:GetTIFSkin() or 0)
	end

	for i, v in ipairs(parse_groups(npc.GetTIFBodygroups and npc:GetTIFBodygroups() or "")) do
		p:SetBodygroup(i - 1, v)
	end

	p:SetNW2String("tif_parts", npc:GetNW2String("tif_parts", ""))
	return p
end

function R.Mount(npc, gun)
	if not R.GunFree(gun, npc) then return false end

	local now = CurTime()
	local puppet = make_puppet(npc, gun)
	if not puppet then return false end

	wrap_operator()
	wrap_gun(gun)

	gun.tifGunner, gun.tifPuppet, gun.tifClaim = npc, puppet, nil
	gun.tifAim, gun.tifTrigger = nil, false
	gun:SetEmpGunner(puppet)

	local rec = { gun = gun, puppet = puppet, since = now, lastAim = now, burstEnd = 0, nextBurst = now + 0.8,
		oldColl = npc:GetCollisionGroup(), oldNoDeathClip = npc.tifNoDeathClip }
	npc.tifRVB, npc.tifRVBGo = rec, nil

	TIF.Move.Stop(npc)
	if TIF.CoverBehave and TIF.CoverBehave.In(npc) then
		TIF.CoverBehave.Leave(npc, "on the gun")
	end

	if TIF.Action then
		TIF.Action.Clear(npc, true)
	end

	npc.tifNoDeathClip = true
	npc.tifFire.want = false
	npc:SetMoveType(MOVETYPE_NONE)
	npc:SetParent(gun)
	place(npc, rec)
	npc:SetCollisionGroup(COLLISION_GROUP_IN_VEHICLE)
	npc:SetNotSolid(true)
	npc:SetNW2Bool("tif_rvb", true)
	npc:SetNW2Entity("tif_rvb_gun", gun)

	if TIF.Event then
		TIF.Event("rvb", "mounted ", gun:GetClass(), " ", gun:EntIndex(), ": ", npc:EntIndex())
	end

	hook.Run("TIF_RVBMount", npc, gun)
	return true
end

local groundTr = { mask = MASK_NPCSOLID_BRUSHONLY }

function R.Dismount(npc, why)
	local rec = npc.tifRVB
	if not rec then return end

	npc.tifRVB = nil
	local gun = rec.gun

	if IsValid(gun) then
		if gun.tifGunner == npc then
			gun.tifGunner, gun.tifPuppet, gun.tifAim, gun.tifTrigger = nil, nil, nil, false
		end

		if gun:GetEmpGunner() == rec.puppet then
			gun:SetEmpGunner(NULL)
		end
	end

	if IsValid(rec.puppet) then
		rec.puppet:Remove()
	end

	if IsValid(npc) then
		local pos = npc:GetPos()
		local yaw = npc:GetAngles().y
		npc:SetParent(nil)
		npc:SetMoveType(MOVETYPE_CUSTOM)
		npc:SetNotSolid(false)
		npc:SetCollisionGroup(rec.oldColl or COLLISION_GROUP_NPC)

		groundTr.start, groundTr.endpos, groundTr.filter = pos + Vector(0, 0, 24), pos - Vector(0, 0, 72), { npc, gun }
		local tr = util.TraceLine(groundTr)
		npc:SetPos(tr.Hit and tr.HitPos or pos)
		npc:SetAngles(Angle(0, yaw, 0))

		if npc.loco then
			npc.loco:SetVelocity(vector_origin)
		end

		npc.tifNoDeathClip = rec.oldNoDeathClip
		npc:SetNW2Bool("tif_rvb", false)
		npc:SetNW2Entity("tif_rvb_gun", NULL)
		npc.tifRVBNext = CurTime() + R.COOLDOWN
	end

	if TIF.Event then
		TIF.Event("rvb", "dismounted (", why or "?", "): ", IsValid(npc) and npc:EntIndex() or "-")
	end

	hook.Run("TIF_RVBDismount", npc, gun, why)
end

local function release_claim(npc, now, why)
	local go = npc.tifRVBGo
	npc.tifRVBGo = nil
	npc.tifRVBNext = now + 5

	if go and IsValid(go.gun) and go.gun.tifClaim == npc then
		go.gun.tifClaim = nil
	end

	if TIF.Event then
		TIF.Event("rvb", "gave up on the gun (", why, "): ", npc:EntIndex())
	end
end

local function approach_think(npc, now)
	local go = npc.tifRVBGo
	local gun = go.gun

	if not R.On() or not R.GunFree(gun, npc) then
		release_claim(npc, now, "gun taken")
		return false
	end

	if now - go.t0 > R.GIVE_UP or npc.tifDowned or npc.tifSurrendered or npc.tifMoraleState == "broken" then
		release_claim(npc, now, "too long")
		return false
	end

	local m = npc.tifMove
	if m and m.result == "fail" and go.asked then
		release_claim(npc, now, "no path")
		return false
	end

	local w = weapon(gun)
	local seat = gun:LocalToWorld(seat_local(gun, w, state(gun).yaw or 0))
	local d = npc:GetPos() - seat
	local dz = math.abs(d.z)
	d.z = 0

	if d:Length() <= R.MOUNT_DIST and dz < 48 then
		if not R.Mount(npc, gun) then
			release_claim(npc, now, "mount failed")
			return false
		end

		npc.tifRVB.posted = go.posted
		return true
	end

	npc.tifFire.want = false
	npc.tifFace = nil
	npc.tifMode = TIF.Anim.MODE_RELAXED
	npc.tifStance = TIF.Anim.STANCE_STAND
	npc.tifAction = "running to the gun"

	if now >= (go.repath or 0) then
		go.repath = now + R.REPATH
		go.asked = TIF.Move.SetGoal(npc, seat, "run", "rvb") or go.asked
	end

	return true
end

local function ally_in_line(npc, src, aim, indirectFire)
	local function ally(e)
		return e ~= npc and TIF.IsLiveCombatant(e) and TIF.Relation(npc, e) == TIF.REL_ALLY
	end

	local function check(e)
		local p = e:WorldSpaceCenter()

		if indirectFire then
			return p:DistToSqr(aim) < R.ALLY_IMPACT * R.ALLY_IMPACT
		end

		local dir = aim - src
		local len = dir:Length()
		if len < 1 then return false end

		dir:Mul(1 / len)
		local t = (p - src):Dot(dir)
		if t < 30 or t > len + 60 then return false end

		local r = R.ALLY_R + t * 0.02
		return (src + dir * t):DistToSqr(p) < r * r
	end

	for _, s in ipairs(TIF.Soldiers or {}) do
		if IsValid(s) and ally(s) and check(s) then return true end
	end

	for _, p in player.Iterator() do
		if ally(p) and check(p) then return true end
	end

	return false
end

R.AllyInLine = ally_in_line

local function top_up(gun, s)
	if not s.spares then return end

	local topped = false

	for t, n in pairs(s.spares) do
		if n < 1 then
			s.spares[t] = R.SPARES
			topped = true
		end
	end

	if topped then
		local cur = gun:GetNW2Int("rvbt_at1", 1)
		gun:SetNW2Int("rvbt_s1", s.spares[cur] or R.SPARES)
	end
end

local function out_of_ammo(s)
	if s.reloadEnd and s.reloadEnd > 0 then return false end

	for t, n in pairs(s.rounds or {}) do
		if n > 0 or (s.spares[t] or 0) > 0 then return false end
	end

	return true
end

local function rand(r)
	return math.Rand(r[1], r[2])
end

local function mounted_think(npc, c, now)
	local rec = npc.tifRVB
	local gun = rec.gun

	if not IsValid(gun) or not IsValid(rec.puppet) then
		R.Dismount(npc, "gun gone")
		return false
	end

	if not R.On() then
		R.Dismount(npc, "turned off")
		return false
	end

	if npc.tifDowned or npc.tifSurrendered or npc.tifMoraleState == "broken" then
		R.Dismount(npc, "broken")
		return false
	end

	if (gun.GetDestroyed and gun:GetDestroyed()) or not upright(gun) then
		R.Dismount(npc, "gun wrecked")
		return false
	end

	if gun:GetEmpGunner() ~= rec.puppet then
		gun:SetEmpGunner(rec.puppet)
	end

	npc.tifFire.want = false
	npc.tifFace = nil
	npc.tifMode = TIF.Anim.MODE_AIM
	npc.tifAction = "on the gun"
	place(npc, rec)

	local w = weapon(gun)
	local s = state(gun)

	if cvAmmo:GetBool() then
		top_up(gun, s)
	elseif out_of_ammo(s) then
		R.Dismount(npc, "out of ammo")
		return false
	end

	local aimPos, seen, target

	if c and IsValid(c.ent) and TIF.IsLiveCombatant(c.ent) then
		target = c.ent

		if c.visible then
			aimPos, seen = c.ent:WorldSpaceCenter(), true
		elseif now - (c.seenAt or 0) < R.SUPPRESS_FOR and c.pos then
			aimPos = c.pos + Vector(0, 0, 40)
		end
	end

	local ind = indirect(gun, w)

	if aimPos then
		local d = gun:GetPos():Distance(aimPos)
		if d > (ind and R.RANGE_INDIRECT or R.RANGE) then
			aimPos = nil
		else
			local ok, ty, tp = R.InArc(gun, w, aimPos)

			if not ok then
				if seen and d < R.FLANK_DIST then
					R.Dismount(npc, "flanked")
					return false
				end

				rec.outSince = rec.outSince or now
				if now - rec.outSince > R.OUT_OF_ARC and not rec.posted then
					R.Dismount(npc, "target out of the arc")
					return false
				end

				aimPos = nil
			else
				rec.outSince = nil
				rec.ty, rec.tp = ty, tp
			end
		end
	end

	if not aimPos then
		gun.tifTrigger = false

		if now - rec.lastAim > R.QUIET_LEAVE and not rec.posted then
			R.Dismount(npc, "quiet")
			return false
		end

		return true
	end

	local d = gun:GetPos():Distance(aimPos)

	if now >= (rec.jitterT or 0) then
		rec.jitterT = now + R.JITTER_EVERY
		local arch = npc.tifArch
		local deg = R.SPREAD * ((arch and arch.spread or 2.2) / 2.2) * (1 + (npc.tifSupp or 0)) * (seen and 1 or 2.5)
		rec.jitter = VectorRand() * (d * math.tan(math.rad(deg)))
	end

	local lead = vector_origin
	if seen and IsValid(target) and not ind then
		local pc = projectile(gun)
		local speed = (pc and (pc.speed or pc.maxSpeed)) or 30000
		lead = target:GetVelocity() * (d / math.max(1000, speed))
	end

	gun.tifAim = aimPos + rec.jitter + lead
	rec.lastAim = now

	local tol = R.AIM_TOL
	local aligned = math.abs(math.AngleDifference(s.yaw or 0, rec.ty)) < tol
		and (ind or lobbed(gun) or math.abs((s.pitch or 0) - rec.tp) < tol * 1.5)

	local src = gun:LocalToWorld((w.pitchPivot or w.yawPivot or vector_origin))
	local clear = not ally_in_line(npc, src, gun.tifAim, ind or lobbed(gun))
	local single = (w.rpm or 600) < R.SINGLE_RPM

	local fire = false
	if now < rec.burstEnd then
		fire = aligned and clear
	elseif now >= rec.nextBurst and aligned and clear then
		if single then
			rec.burstEnd = now + 0.1
			rec.nextBurst = now + rand(R.SHOT_PAUSE)
		else
			local len = rand(R.BURST) * (seen and 1 or 0.6)
			rec.burstEnd = now + len
			rec.nextBurst = rec.burstEnd + rand(R.PAUSE)
		end

		fire = true
	end

	gun.tifTrigger = fire
	return true
end

function R.Think(npc, c, now)
	if npc.tifRVB then
		return mounted_think(npc, c, now)
	end

	if npc.tifRVBGo then
		return approach_think(npc, now)
	end

	return false
end

hook.Add("TIF_SoldierKilled", "tif_rvb", function(npc)
	if npc.tifRVBGo then
		release_claim(npc, CurTime(), "killed")
	end

	if npc.tifRVB then
		R.Dismount(npc, "killed")
		npc.tifNoDeathClip = true
	end
end)

hook.Add("EntityRemoved", "tif_rvb", function(ent)
	if ent.tifRVB then
		R.Dismount(ent, "removed")
	elseif ent.IsEmplacement and IsValid(ent.tifGunner) then
		R.Dismount(ent.tifGunner, "gun removed")
	end
end)

hook.Add("PlayerUse", "tif_rvb", function(ply, ent)
	if not (IsValid(ent) and ent.IsEmplacement and IsValid(ent.tifGunner)) then return end

	local g = ent.tifGunner
	if TIF.Relation(g, ply) == TIF.REL_ALLY and (ply.tifRVBUseT or 0) < CurTime() then
		ply.tifRVBUseT = CurTime() + 1
		R.Dismount(g, "player took the gun")
	end
end)

hook.Add("EntityTakeDamage", "tif_rvb_npcff", function(target, dmg)
	if not (IsValid(target) and target.TIFSoldier) then return end

	local att = dmg:GetAttacker()
	if IsValid(att) and att:IsNPC() and IsValid(att.MountedRVBGun) and TIF.Relation(target, att) == TIF.REL_ALLY then
		return true
	end
end)
