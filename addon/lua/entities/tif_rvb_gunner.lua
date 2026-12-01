AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "TIF emplacement gunner"
ENT.Spawnable = false
ENT.TIFRVBGunner = true
ENT.DoNotDuplicate = true

function ENT:SetupDataTables()
	self:NetworkVar("Entity", 0, "Soldier")
end

function ENT:Alive()
	if CLIENT then return true end

	local s = self:GetSoldier()
	return IsValid(s) and not s.tifDead and s:Health() > 0
end

function ENT:GetPlayerColor()
	return Vector(1, 1, 1)
end

function ENT:InVehicle()
	return false
end

function ENT:GetVehicle()
	return NULL
end

function ENT:KeyDown()
	return false
end

function ENT:GetInfoNum(_, def)
	return def or 0
end

function ENT:GetAimVector()
	return self:GetForward()
end

if SERVER then
	function ENT:Initialize()
		self:SetMoveType(MOVETYPE_NONE)
		self:SetSolid(SOLID_NONE)
		self:SetNotSolid(true)
		self:DrawShadow(false)
	end

	function ENT:OnTakeDamage(dmg)
		local s = self:GetSoldier()
		if not IsValid(s) or s.tifDead then return end

		local gun = self.tifGun
		local pts = IsValid(gun) and gun.GunnerPoints and gun:GunnerPoints()
		local head = pts and pts[#pts]
		s.tifLastHitGroup = (head and dmg:GetDamagePosition():DistToSqr(head) < 16) and HITGROUP_HEAD or HITGROUP_CHEST
		s:TakeDamageInfo(dmg)
	end
else
	function ENT:Draw()
	end
end
