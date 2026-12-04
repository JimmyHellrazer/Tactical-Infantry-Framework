local TIF = TIF
TIF.Rig = TIF.Rig or {}
local Rig = TIF.Rig

TIF.BomberCl = TIF.BomberCl or {}
local BC = TIF.BomberCl

BC.MODEL = "models/tif_mw/props/ied_phone.mdl"
BC.HAND = "ValveBiped.Bip01_R_Hand"
BC.CHARGE = { "mwbm_charge1", "mwbm_charge2", "mwbm_charge3" }

local cvOfs = CreateClientConVar("tif_bomber_phone_grip", "4.10 -1.97 -1.51 43.6 -166.6 -152.4", true, false,
	"Phone in the bomber's right hand: x y z pitch yaw roll from the hand bone")

local function parse()
	local v = {}
	for n in string.gmatch(cvOfs:GetString(), "%S+") do
		v[#v + 1] = tonumber(n) or 0
	end

	for i = 1, 6 do
		v[i] = v[i] or 0
	end

	return v
end

local function register()
	TIF.PropClips = TIF.PropClips or {}
	TIF.PropClips.mwbm_phone = { model = BC.MODEL, bones = { BC.HAND, BC.HAND }, stow = parse(), frames = {} }

	TIF.Props = TIF.Props or {}
	TIF.Props.CARRY = TIF.Props.CARRY or {}
	TIF.Props.CARRY.tif_bomber_phone = "mwbm_phone"
end

register()
cvars.AddChangeCallback("tif_bomber_phone_grip", register, "tif_bomber")

function BC.Legs(ent, st, speed)
	local state = ent:GetNW2Int("tif_bomber", 0)
	if state == 0 then return nil end

	local host = st.hostId

	if state == 2 then
		local name = BC.CHARGE[(st.idleVar or 0) % #BC.CHARGE + 1]
		local clip = Rig.Clip(name, host) or Rig.Clip(BC.CHARGE[1], host)
		if not clip then return nil end

		return { [clip] = 1 }
	end

	if speed < 10 and ent:GetTIFStance() ~= 1 then
		local idle = Rig.Clip("mwbm_idle", host)
		if idle then
			return { [idle] = 1 }
		end
	end

	return nil
end
