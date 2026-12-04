AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "TIF Grenade"
ENT.Spawnable = false

local MODELS = {
	frag = { "models/weapons/sandswep/throwables/w_sand_m67.mdl", "models/weapons/w_grenade.mdl" },
	flash = { "models/weapons/sandswep/throwables/w_sand_m84.mdl", "models/weapons/w_grenade.mdl" },
}

function ENT:SetupDataTables()
	self:NetworkVar("String", 0, "Kind")
end

if SERVER then
	util.AddNetworkString("tif_flash_light")
	local cvDamage = GetConVar("tif_grenade_damage")
	local cvRadius = GetConVar("tif_grenade_radius")
	local FLASH_R = 780

	local function model_for(kind)
		for _, m in ipairs(MODELS[kind] or MODELS.frag) do
			if util.IsValidModel(m) then return m end
		end

		return "models/weapons/w_grenade.mdl"
	end

	function ENT:Initialize()
		local kind = self:GetKind()
		if kind == "" then
			kind = "frag"
			self:SetKind(kind)
		end

		self:SetModel(model_for(kind))
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetCollisionGroup(COLLISION_GROUP_WEAPON)
		local ph = self:GetPhysicsObject()

		if IsValid(ph) then
			ph:Wake()
			ph:EnableDrag(false)
			ph:SetDamping(0, 1.5)
		end

		self.tifFuseAt = self.tifFuseAt or (CurTime() + 3)

		self.tifDodgeable = kind == "frag"
	end

	function ENT:SetFuse(t)
		self.tifFuseAt = CurTime() + t
	end

	function ENT:PhysicsCollide(data)
		local hit = data.HitEntity
		local GR = TIF and TIF.GrenadeMW

		if GR and GR.IsGlass and GR.IsGlass(hit) and data.Speed > 150 then
			if hit:GetClass() == "func_breakable_surf" then
				hit:Fire("Shatter", "0.5 0.5 0")
			else
				hit:Fire("Break")
			end

			local old = data.OurOldVelocity
			timer.Simple(0, function()
				if not IsValid(self) then return end
				local ph = self:GetPhysicsObject()
				if IsValid(ph) then ph:SetVelocity(old * 0.85) end
			end)
		end

		if data.Speed > 60 and CurTime() - (self.tifLastBounce or 0) > 0.15 then
			self.tifLastBounce = CurTime()
			self:EmitSound("physics/metal/metal_grenade_impact_hard" .. math.random(1, 3) .. ".wav", 70, math.random(95, 110),
				math.Clamp(data.Speed / 400, 0.2, 1))
		end
	end

	local IN_ROOM = 24
	local function depth(f, pos)
		return (pos - f.door):Dot(f.inward)
	end

	function ENT:GuideThink()
		local f = self.tifForce
		if not f then return end

		local d = depth(f, self:GetPos())
		local ph = self:GetPhysicsObject()

		if d > IN_ROOM then
			f.wasIn = true
		elseif f.wasIn and IsValid(ph) then
			local v = ph:GetVelocity()
			local out = v:Dot(f.inward)

			if out < 0 then
				ph:SetVelocity(v - f.inward * (2 * out))
			end
		end
	end

	function ENT:Think()
		if self.tifDone then return end

		if self.tifForce then
			self:GuideThink()
		end

		if CurTime() >= (self.tifFuseAt or 0) then
			self.tifDone = true
			local f = self.tifForce

			if f and depth(f, self:GetPos()) < IN_ROOM then
				self:SetPos(f.pos + Vector(0, 0, 6))
				self.tifForced = true
			end

			if self:GetKind() == "flash" then
				self:Flash()
			else
				self:Frag()
			end

			SafeRemoveEntityDelayed(self, 0)
			return
		end

		self:NextThink(CurTime() + 0.05)
		return true
	end

	function ENT:Frag()
		local pos = self:GetPos() + Vector(0, 0, 4)
		local owner = IsValid(self:GetOwner()) and self:GetOwner() or self
		local ed = EffectData()
		ed:SetOrigin(pos)
		ed:SetMagnitude(1)
		ed:SetScale(1)
		util.Effect("Explosion", ed, true, true)
		util.Decal("Scorch", pos + Vector(0, 0, 8), pos - Vector(0, 0, 32), self)
		local radius = math.max(1, cvRadius:GetFloat())
		local sm = self.tifSmotherer
		local R = TIF and TIF.React22

		if R and R.SmotherBlast and IsValid(sm) and sm.TIFSoldier and not sm.tifDead and sm:GetPos():DistToSqr(pos) < 90 * 90 then
			R.SmotherBlast(self, sm, owner, pos, radius, math.max(0, cvDamage:GetFloat()))
			return
		end

		local GR = TIF and TIF.GrenadeMW
		local own = GR and GR.OwnSide and GR.OwnSide(self, owner, pos, radius)
		util.BlastDamage(self, owner, pos, radius, math.max(0, cvDamage:GetFloat()))

		if own and #own > 0 then
			GR.Tally(self, owner, own)
		end
		util.ScreenShake(pos, 6, 120, 0.8, 900)
	end

	local FLASH_MASK = bit.band(MASK_SOLID, bit.bnot(CONTENTS_GRATE))
	local flashOut = {}
	local flashTr = { mask = FLASH_MASK, filter = {}, output = flashOut }

	function ENT:Flash()
		local pos = self:GetPos() + Vector(0, 0, 6)
		self:EmitSound("BaseExplosionEffect.Sound", 100, 150)
		local ed = EffectData()
		ed:SetOrigin(pos)
		util.Effect("cball_explode", ed, true, true)
		net.Start("tif_flash_light")
		net.WriteVector(pos)
		net.SendPVS(pos)

		local thrower = IsValid(self:GetOwner()) and self:GetOwner() or nil
		if TIF and TIF.FlashAt then
			TIF.FlashAt(pos, FLASH_R, self, thrower)
		end

		flashTr.start = pos
		flashTr.filter[1] = self

		for _, ply in player.Iterator() do
			if ply:Alive() then
				local s = TIF and TIF.FlashScale and TIF.FlashScale(thrower, ply) or 1
				local R = FLASH_R * s
				local eye = ply:EyePos()
				local d = eye:Distance(pos)

				if s > 0 and d < R then
					flashTr.endpos = eye
					flashTr.filter[2] = ply

					if not util.TraceLine(flashTr).Hit then
						local facing = ply:GetAimVector():Dot((pos - eye):GetNormalized())
						local k = (1 - d / R) * Lerp((facing + 1) / 2, 0.35, 1)
						ply:ScreenFade(SCREENFADE.IN, color_white, (0.6 + 3.5 * k) * s, (0.2 + 2.5 * k) * s)

						if k > 0.25 and s >= 0.5 then
							ply:SetDSP(37, false)
						end
					end
				end
			end
		end
	end
else
	local lightId = 0

	net.Receive("tif_flash_light", function()
		local pos = net.ReadVector()
		lightId = (lightId + 1) % 16
		local dl = DynamicLight(8192 + lightId)
		if not dl then return end

		dl.pos = pos
		dl.r, dl.g, dl.b = 255, 255, 255
		dl.brightness = 8
		dl.size = 600
		dl.decay = 4000
		dl.dietime = CurTime() + 0.15
	end)
end
