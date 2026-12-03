TIF.Rewards = TIF.Rewards or {}
local RW = TIF.Rewards

RW.MAX = 64
RW.SOUND = "buttons/bell1.wav"
RW.List = RW.List or {}

local cvSound = CreateClientConVar("tif_reward_sound", "1", true, false, "Chime when a survival wave reward is given")
util.PrecacheSound(RW.SOUND)

net.Receive("tif_reward_cue", function()
	if cvSound:GetBool() then
		surface.PlaySound(RW.SOUND)
	end
end)

net.Receive("tif_rewards", function()
	local list = {}
	for i = 1, math.min(net.ReadUInt(7), RW.MAX) do
		list[i] = { mode = net.ReadBool() and "every" or "exact", wave = net.ReadUInt(10), kind = net.ReadString(),
			target = net.ReadString(), amount = net.ReadUInt(14) }
	end

	RW.List = list
	hook.Run("TIF_RewardsUpdated")
end)

function RW.Request()
	net.Start("tif_rewards")
	net.SendToServer()
end

function RW.Send(list)
	local count = math.min(#list, RW.MAX)
	net.Start("tif_rewards_set")
	net.WriteUInt(count, 7)

	for i = 1, count do
		local item = list[i]
		net.WriteBool(item.mode == "every")
		net.WriteUInt(math.Clamp(math.floor(tonumber(item.wave) or 1), 1, 999), 10)
		net.WriteString(tostring(item.kind or "health"))
		net.WriteString(tostring(item.target or ""))
		net.WriteUInt(math.Clamp(math.floor(tonumber(item.amount) or 1), 1, 10000), 14)
	end

	net.SendToServer()
end

local function copy()
	local out = {}
	for i, item in ipairs(RW.List) do
		out[i] = item
	end

	return out
end

function RW.Add(entry)
	local list = copy()
	if #list >= RW.MAX then return end

	list[#list + 1] = entry
	RW.Send(list)
end

function RW.Remove(index)
	local list = copy()
	table.remove(list, index)
	RW.Send(list)
end

function RW.Clear()
	RW.Send({})
end

hook.Add("InitPostEntity", "tif_rewards", RW.Request)

if IsValid(LocalPlayer()) then
	RW.Request()
end
