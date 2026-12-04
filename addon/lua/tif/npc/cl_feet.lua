local TIF = TIF
TIF.Feet = TIF.Feet or {}
local Feet = TIF.Feet
TIF.Body = TIF.Body or {}
local Body = TIF.Body

local RMATH, REASE, RBONE, RIK = rtxlib.math, rtxlib.ease, rtxlib.bone, rtxlib.ik
local Clamp01, TurnMatrix, Damp = RMATH.Clamp01, RMATH.TurnMatrix, REASE.Damp
local BoneId, BoneChildren, SolveIK = RBONE.Id, RBONE.Children, RIK.Solve

local cvIK = CreateClientConVar("tif_foot_ik", "1", true, false, "Soldiers' feet stand on the real ground (slopes, steps, kerbs)", 0, 1)
local cvRange = CreateClientConVar("tif_foot_ik_range", "1200", true, false, "No foot IK on soldiers further than this", 100, 6000)
local cvMax = CreateClientConVar("tif_foot_ik_max", "8", true, false, "At most this many soldiers get foot IK per frame", 0, 64)
local cvLean = CreateClientConVar("tif_turn_lean", "1", true, false, "Running soldiers lean into turns", 0, 1)

Feet.UP = Vector(0, 0, 1)
Feet.SPEED_FULL, Feet.SPEED_OFF = 60, 170
Feet.OFF_MAX, Feet.DROP_MAX = 18, 16
Feet.LEAN_MAX, Feet.LEAN_K, Feet.LEAN_SPEED = 9, 0.035, 120
Feet.ACTS = { mwt_ = true, mwc_ = true, mwk_ = true }

Feet.Picked = Feet.Picked or {}
local order = {}

local function by_dist(a, b)
	return a.d < b.d
end

function Feet.Frame(states)
	local eye = EyePos()
	local range = cvRange:GetFloat()
	local range2 = range * range
	local n = 0

	for ent in pairs(states) do
		if IsValid(ent) and not ent:IsDormant() then
			local d = ent:GetPos():DistToSqr(eye)
			if d < range2 then
				n = n + 1
				local o = order[n] or {}
				order[n] = o
				o.ent, o.d = ent, d
			end
		end
	end

	for i = #order, n + 1, -1 do
		order[i] = nil
	end

	table.sort(order, by_dist)

	local picked, max = Feet.Picked, cvMax:GetInt()
	for k in pairs(picked) do
		picked[k] = nil
	end

	for i = 1, math.min(n, max) do
		picked[order[i].ent] = true
	end
end

local legRigCache = {}
local function get_leg_rig(ent)
	local model = ent:GetModel()
	local rig = legRigCache[model]
	if rig ~= nil then return rig or nil end

	rig = false
	local pelvis = BoneId(ent, "ValveBiped.Bip01_Pelvis")

	if pelvis then
		local lThigh = BoneId(ent, "ValveBiped.Bip01_L_Thigh")
		local lCalf = BoneId(ent, "ValveBiped.Bip01_L_Calf")
		local lFoot = BoneId(ent, "ValveBiped.Bip01_L_Foot")
		local rThigh = BoneId(ent, "ValveBiped.Bip01_R_Thigh")
		local rCalf = BoneId(ent, "ValveBiped.Bip01_R_Calf")
		local rFoot = BoneId(ent, "ValveBiped.Bip01_R_Foot")

		if lThigh and lCalf and lFoot and rThigh and rCalf and rFoot then
			local sub = { pelvis }
			local children = BoneChildren(ent, pelvis)
			for i = 1, #children do
				sub[i + 1] = children[i]
			end

			rig = {
				pelvis = pelvis,
				sub = sub,
				sides = {
					{ u = lThigh, f = lCalf, h = lFoot },
					{ u = rThigh, f = rCalf, h = rFoot },
				},
			}
		end
	end

	legRigCache[model] = rig
	return rig or nil
end

local function is_action_allowed(actName)
	if not actName or actName == "" then return true end

	return Feet.ACTS[string.sub(actName, 1, 4)] == true
end

local traceStart, traceEnd, traceOut = Vector(), Vector(), {}
local traceInput = { start = traceStart, endpos = traceEnd, mask = MASK_PLAYERSOLID_BRUSHONLY, output = traceOut }
local function sample_ground(ent, footPos, baseZ)
	traceStart.x, traceStart.y, traceStart.z = footPos.x, footPos.y, baseZ + 22
	traceEnd.x, traceEnd.y, traceEnd.z = footPos.x, footPos.y, baseZ - 26
	traceInput.filter = ent
	local tr = util.TraceLine(traceInput)
	if not tr.Hit or tr.StartSolid or tr.HitNormal.z < 0.5 then return 0 end

	return math.Clamp(tr.HitPos.z - baseZ, -Feet.OFF_MAX, Feet.OFF_MAX)
end

local BONE_MAT, FOOT_TARGET = Matrix(), Vector()
local CopyBone = TIF.CopyBone or RBONE.Copy

local function on_build_bones(ent)
	local state = Body.State and Body.State(ent)
	if not state or not state.feetOn or state.writeFrame ~= FrameNumber() then
		return
	end

	local footWeight, leanWeight = state.footW or 0, state.leanW or 0
	local rig = get_leg_rig(ent)
	if not rig then return end

	local startTime = SysTime()
	local drop = 0

	if footWeight > 0.01 and state.footOff then
		drop = math.Clamp(math.min(state.footOff[1], state.footOff[2], 0), -Feet.DROP_MAX, 0) * footWeight
	end

	if drop > -0.05 then
		drop = 0
	end

	if math.abs(leanWeight) < 0.05 then
		leanWeight = 0
	end

	if drop ~= 0 or leanWeight ~= 0 then
		local axis, cosA, sinA, pivot
		local ok = true

		if leanWeight ~= 0 then
			local pelvisMat = CopyBone(ent, rig.pelvis, BONE_MAT)
			if not pelvisMat then
				ok = false
			else
				axis = ent:GetForward()
				pivot = pelvisMat:GetTranslation() - Feet.UP * 30
				local rad = math.rad(leanWeight)
				cosA, sinA = math.cos(rad), math.sin(rad)
			end
		end

		if ok then
			local subBones = rig.sub
			for i = 1, #subBones do
				local bone = subBones[i]
				local mat = CopyBone(ent, bone, BONE_MAT)

				if mat then
					if axis then
						TurnMatrix(mat, axis, cosA, sinA, pivot)
					end

					if drop ~= 0 then
						mat:SetField(3, 4, mat:GetField(3, 4) + drop)
					end

					ent:SetBoneMatrix(bone, mat)
				end
			end
		end
	end

	if footWeight > 0.01 and state.footOff then
		local sides = rig.sides
		for i = 1, #sides do
			local leg = sides[i]
			local offset = state.footOff[i] * footWeight

			if math.abs(offset - drop) > 0.05 then
				local footMat = CopyBone(ent, leg.h, BONE_MAT)
				if footMat then
					local fp = footMat:GetTranslation()
					FOOT_TARGET.x, FOOT_TARGET.y, FOOT_TARGET.z = fp.x, fp.y, fp.z + (offset - drop)
					SolveIK(ent, leg.u, leg.f, leg.h, FOOT_TARGET)
				end
			end
		end
	end

	local prof = TIF.Prof
	if prof then
		prof.Count("cl_feet_us", (SysTime() - startTime) * 1e6)
		prof.Count("cl_feet_n", 1)
	end
end

function Feet.Prepare(ent, state, now, dt)
	if not ent.tifFeetCb then
		ent.tifFeetCb = ent:AddCallback("BuildBonePositions", on_build_bones)
	end

	local speed = state.speed2d or 0
	local allowed = Feet.Picked[ent] and not state.vbProne and is_action_allowed(state.actName)
	local wantFoot = (allowed and cvIK:GetBool()) and Clamp01(1 - (speed - Feet.SPEED_FULL) / (Feet.SPEED_OFF - Feet.SPEED_FULL)) or 0
	state.footW = math.Approach(state.footW or 0, wantFoot, dt * 6)
	local yaw = ent:GetAngles().y
	local yawRate = state.leanYaw and math.AngleDifference(yaw, state.leanYaw) / math.max(dt, 0.001) or 0
	state.leanYaw = yaw
	local targetLean = 0

	if allowed and cvLean:GetBool() and speed > Feet.LEAN_SPEED then
		targetLean = math.Clamp(-yawRate * speed * Feet.LEAN_K / 100, -Feet.LEAN_MAX, Feet.LEAN_MAX)
	end

	state.leanW = Damp(state.leanW or 0, targetLean, 5, dt)
	state.feetOn = state.footW > 0.01 or math.abs(state.leanW) >= 0.05
	if not state.feetOn then return end

	if state.footW > 0.01 then
		state.footOff = state.footOff or { 0, 0 }
		state.footTick = (state.footTick or 0) + 1

		if state.footTick % 2 == 0 then
			local rig = get_leg_rig(ent)
			if rig then
				local baseZ = ent:GetPos().z
				state.footTgt = state.footTgt or { 0, 0 }
				local sides = rig.sides

				for i = 1, #sides do
					local footMat = CopyBone(ent, sides[i].h, BONE_MAT)
					if footMat then
						state.footTgt[i] = sample_ground(ent, footMat:GetTranslation(), baseZ)
					end
				end
			end
		end

		if state.footTgt then
			state.footOff[1] = Damp(state.footOff[1], state.footTgt[1], 12, dt)
			state.footOff[2] = Damp(state.footOff[2], state.footTgt[2], 12, dt)
		end
	end
end
