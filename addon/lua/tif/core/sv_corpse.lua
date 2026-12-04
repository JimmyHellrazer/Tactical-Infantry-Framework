local TIF = TIF
TIF.Corpse = TIF.Corpse or {}
local CR = TIF.Corpse

local BONE_M = Matrix()
local cvTime = GetConVar("tif_corpse_time")

function CR.Pose(rag, src, map_bone, hitPos, set_velocity)
	local nearest, nearestD
	for i = 0, rag:GetPhysicsObjectCount() - 1 do
		local phys = rag:GetPhysicsObjectNum(i)
		local hb = map_bone(rag:TranslatePhysBoneToBone(i))
		local m = hb and TIF.CopyBone(src, hb, BONE_M)

		if IsValid(phys) and m then
			local pos = m:GetTranslation()
			phys:SetPos(pos)
			phys:SetAngles(m:GetAngles())
			set_velocity(phys, hb)

			local d = pos:DistToSqr(hitPos)
			if not nearestD or d < nearestD then
				nearest, nearestD = phys, d
			end
		end
	end

	return nearest
end

function CR.Finish(rag)
	TIF.Foley.CorpseSounds(rag)

	local t = cvTime:GetFloat()
	if t > 0 then
		SafeRemoveEntityDelayed(rag, t)
	end
end
