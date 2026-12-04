util.AddNetworkString("tif_rewards")
util.AddNetworkString("tif_rewards_set")
util.AddNetworkString("tif_reward_cue")

TIF.Rewards = TIF.Rewards or {}
local RW = TIF.Rewards

RW.FILE = "tif/rewards.json"
RW.MAX = 64
RW.MAX_SPAWN = 20
RW.List = RW.List or {}

local KINDS = { health = true, health_pct = true, armor = true, armor_pct = true, ammo = true, give = true, entity = true, command = true }
local NEED_TARGET = { give = true, entity = true, command = true }
local NO_TARGET = { health = true, health_pct = true, armor = true, armor_pct = true }
local PERCENT = { health_pct = true, armor_pct = true }

local function admin(ply)
	return IsValid(ply) and (ply:IsSuperAdmin() or game.SinglePlayer() or ply:IsListenServerHost())
end

local function send_to(ply)
	local list = RW.List
	local full = admin(ply)
	net.Start("tif_rewards")
	net.WriteUInt(#list, 7)

	for _, item in ipairs(list) do
		net.WriteBool(item.mode == "every")
		net.WriteUInt(item.wave, 10)
		net.WriteString(item.kind)
		net.WriteString((full or item.kind ~= "command") and item.target or "")
		net.WriteUInt(item.amount, 14)
	end

	net.Send(ply)
end

local function send(ply)
	if ply then
		send_to(ply)
		return
	end

	for _, p in player.Iterator() do
		send_to(p)
	end
end

local function sanitize(list)
	local clean = {}

	for _, raw in ipairs(list) do
		if #clean >= RW.MAX then break end

		local kind = istable(raw) and tostring(raw.kind or "") or ""
		if KINDS[kind] then
			local target = NO_TARGET[kind] and "" or string.sub(string.Trim(tostring(raw.target or "")), 1, 256)
			local amount = kind == "command" and 1 or math.Clamp(math.floor(tonumber(raw.amount) or 1), 1, PERCENT[kind] and 100 or 10000)

			if not NEED_TARGET[kind] or target ~= "" then
				clean[#clean + 1] = {
					mode = raw.mode == "exact" and "exact" or "every",
					wave = math.Clamp(math.floor(tonumber(raw.wave) or 1), 1, 999),
					kind = kind, target = target, amount = amount,
				}
			end
		end
	end

	RW.List = clean
end

local function spawn_near(ply, class)
	local ent = ents.Create(class)
	if not IsValid(ent) then return end

	local origin = ply:GetPos() + Vector(0, 0, 24)
	local fwd = ply:GetForward()
	fwd.z = 0
	fwd:Normalize()

	local tr = util.TraceHull({ start = origin, endpos = origin + fwd * 48, mins = Vector(-12, -12, -12), maxs = Vector(12, 12, 12),
		filter = ply, mask = MASK_SOLID })

	ent:SetPos(tr.HitPos)
	ent:Spawn()
	ent:Activate()
end

local function give_clips(ply, clips)
	local given = {}

	for _, wep in ipairs(ply:GetWeapons()) do
		local ammo = IsValid(wep) and wep:GetPrimaryAmmoType() or -1
		if ammo >= 0 and not given[ammo] then
			given[ammo] = true
			local clip = wep:GetMaxClip1()
			ply:GiveAmmo((clip > 0 and clip or 1) * clips, ammo, false)
		end
	end
end

local function fill(current, max, add)
	if max <= 0 then max = 100 end
	if current >= max then return nil end

	return math.min(current + add, max)
end

local function percent_of(max, pct)
	if max <= 0 then max = 100 end
	return math.max(1, math.Round(max * pct / 100))
end

local function sub(str, token, value)
	return (string.gsub(str, token, (string.gsub(value, "%%", "%%%%"))))
end

RW.NAME_MAX = 32

function RW.SafeName(ply)
	local name = string.gsub(ply:Nick(), "[^%w _%-%.]", "")
	name = string.Trim(string.sub(name, 1, RW.NAME_MAX))
	return name ~= "" and name or ("player" .. ply:UserID())
end

local PLAYER_TOKENS = { "{name}", "{steamid}", "{steamid64}", "{userid}" }

local function format_command(cmd, wave, ply)
	local out = sub(cmd, "{wave}", tostring(wave))
	if not ply then return out end

	out = sub(out, "{name}", RW.SafeName(ply))
	out = sub(out, "{steamid}", ply:SteamID())
	out = sub(out, "{steamid64}", ply:SteamID64() or "")
	return sub(out, "{userid}", tostring(ply:UserID()))
end

local function per_player(cmd)
	for _, t in ipairs(PLAYER_TOKENS) do
		if string.find(cmd, t, 1, true) then return true end
	end

	return false
end

local function grant(item, alive, wave)
	local kind, amount, target = item.kind, item.amount, item.target

	if kind == "command" then
		if per_player(target) then
			for _, ply in ipairs(alive) do
				game.ConsoleCommand(format_command(target, wave, ply) .. "\n")
			end
		else
			game.ConsoleCommand(format_command(target, wave) .. "\n")
		end

		return
	end

	for _, ply in ipairs(alive) do
		if IsValid(ply) and ply:Alive() then
			if kind == "health" or kind == "health_pct" then
				local add = kind == "health" and amount or percent_of(ply:GetMaxHealth(), amount)
				local hp = fill(ply:Health(), ply:GetMaxHealth(), add)
				if hp then ply:SetHealth(hp) end
			elseif kind == "armor" or kind == "armor_pct" then
				local add = kind == "armor" and amount or percent_of(ply:GetMaxArmor(), amount)
				local ap = fill(ply:Armor(), ply:GetMaxArmor(), add)
				if ap then ply:SetArmor(ap) end
			elseif kind == "ammo" then
				if target ~= "" then
					ply:GiveAmmo(amount, target, false)
				else
					give_clips(ply, amount)
				end
			elseif kind == "give" then
				for _ = 1, math.min(amount, RW.MAX_SPAWN) do
					ply:Give(target)
				end
			elseif kind == "entity" then
				for _ = 1, math.min(amount, RW.MAX_SPAWN) do
					spawn_near(ply, target)
				end
			end
		end
	end
end

function RW.GiveWave(wave)
	local cv = GetConVar("tif_surv_rewards")
	if not (cv and cv:GetBool()) or #RW.List == 0 then return end

	local alive = {}
	for _, ply in player.Iterator() do
		if ply:Alive() then
			alive[#alive + 1] = ply
		end
	end

	if #alive == 0 then return end

	local granted = false
	for _, item in ipairs(RW.List) do
		if (item.mode == "every" and wave % item.wave == 0) or (item.mode == "exact" and wave == item.wave) then
			grant(item, alive, wave)
			granted = true
		end
	end

	if granted then
		net.Start("tif_reward_cue")
		net.Send(alive)
	end
end

function RW.Load()
	local saved = util.JSONToTable(file.Read(RW.FILE, "DATA") or "")
	if istable(saved) then
		sanitize(saved)
	end
end

net.Receive("tif_rewards", function(_, ply)
	send(ply)
end)

net.Receive("tif_rewards_set", function(_, ply)
	if not admin(ply) then
		if IsValid(ply) then
			ply:ChatPrint("[TIF] Rewards not saved: only superadmins can change them on this server")
		end

		return
	end

	local list = {}
	for i = 1, math.min(net.ReadUInt(7), RW.MAX) do
		list[i] = { mode = net.ReadBool() and "every" or "exact", wave = net.ReadUInt(10), kind = net.ReadString(),
			target = net.ReadString(), amount = net.ReadUInt(14) }
	end

	sanitize(list)
	file.CreateDir("tif")
	file.Write(RW.FILE, util.TableToJSON(RW.List))
	send()
end)

hook.Add("InitPostEntity", "tif_rewards", RW.Load)

if IsValid(game.GetWorld()) then
	RW.Load()
end
