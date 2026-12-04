local TIF = TIF
TIF.Ping = TIF.Ping or {}
local Ping = TIF.Ping
TIF.Orders = TIF.Orders or {}
local Orders = TIF.Orders
TIF.Perception = TIF.Perception or {}
local Perception = TIF.Perception
TIF.GrenadeMW = TIF.GrenadeMW or {}
local GR = TIF.GrenadeMW
TIF.API = TIF.API or {}
local API = TIF.API
TIF.Action = TIF.Action or {}
local Act = TIF.Action
TIF.TransMW = TIF.TransMW or {}
local Trans = TIF.TransMW

Ping.RADIUS = 2500
Ping.RANGE = 8000
Ping.COOLDOWN = 0.6
Ping.SNAP = 250
Ping.GRENADIERS = 4
Ping.FACE_TOL = 25
Ping.TURN_MAX = 2.5
Ping.throwers = Ping.throwers or {}
Ping.turning = Ping.turning or {}

util.AddNetworkString("tif_ping")

local function allies_near(ply)
	local out, r2, at = {}, Ping.RADIUS * Ping.RADIUS, ply:GetPos()
	for _, s in ipairs(TIF.Soldiers) do
		if IsValid(s) and not s.tifDead and TIF.Relation(s, ply) == TIF.REL_ALLY and s:GetPos():DistToSqr(at) < r2 then
			out[#out + 1] = s
		end
	end

	table.sort(out, function(a, b) return a:GetPos():DistToSqr(at) < b:GetPos():DistToSqr(at) end)
	return out
end

local function hostile(ply, e)
	return IsValid(e) and e ~= ply and TIF.IsLiveCombatant(e) and TIF.FactionRelation(TIF.FactionOf(e), TIF.FactionOf(ply)) == TIF.REL_HOSTILE
end

local function enemy_at(ply, tr)
	if hostile(ply, tr.Entity) then return tr.Entity end

	local best, bestD
	for _, e in ipairs(ents.FindInSphere(tr.HitPos, Ping.SNAP)) do
		local d = e:GetPos():DistToSqr(tr.HitPos)
		if hostile(ply, e) and (not bestD or d < bestD) then
			best, bestD = e, d
		end
	end

	return best
end

local function broadcast(ply, kind, pos)
	local fac = TIF.FactionOf(ply)
	local to = {}
	for _, p in player.Iterator() do
		if p == ply or TIF.FactionRelation(TIF.FactionOf(p), fac) == TIF.REL_ALLY then
			to[#to + 1] = p
		end
	end

	net.Start("tif_ping")
	net.WriteString(kind)
	net.WriteVector(pos)
	net.WriteEntity(ply)
	net.Send(to)
end

local function ack(list, ok)
	if list[1] then
		TIF.Say(list[1], ok and "affirmative" or "negative", 0.9)
	end
end

local HANDLERS = {}

function HANDLERS.enemy(ply, tr, allies)
	local e = enemy_at(ply, tr)
	if not e then
		Orders.Tell(ply, "No enemy there")
		return nil
	end

	local pos = e:GetPos()
	for _, s in ipairs(allies) do
		Perception.Told(s, e, pos)
	end

	if allies[1] then
		TIF.Say(allies[1], TIF.Chatter.ContactEvent(e), 0.9)
	end

	return pos, #allies .. " told about the enemy"
end

local function facing(npc, pos)
	local want = (pos - npc:GetPos()):Angle().y
	return math.abs(math.AngleDifference(want, npc:GetAngles().y)) <= Ping.FACE_TOL, want
end

local function begin_throw(npc, pos, now)
	local ok, plan, st, name, cl = GR.CanCommandThrow(npc, pos, now)
	if not ok then return false, plan end

	local faced, want = facing(npc, pos)
	if not faced and Trans.Turn(npc, want) then
		Ping.turning[npc] = { pos = pos, untilT = now + Ping.TURN_MAX }
		return true
	end

	if not GR.CommandThrow(npc, pos, now, { plan = plan, st = st, name = name, cl = cl }) then return false, "busy" end

	Ping.throwers[npc] = true
	return true
end

function HANDLERS.grenade(ply, tr, allies)
	local now, why = CurTime(), "no one can throw there"
	for i = 1, math.min(#allies, Ping.GRENADIERS) do
		local ok, reason = begin_throw(allies[i], tr.HitPos, now)
		if ok then
			TIF.Say(allies[i], "affirmative", 0.9)
			return tr.HitPos, "Grenade going in"
		end

		why = reason or why
	end

	ack(allies, false)
	Orders.Tell(ply, "No grenade: " .. why)
	return nil
end

function HANDLERS.search(ply, tr, allies)
	local squads, n = {}, 0
	for _, s in ipairs(allies) do
		local sq = s.tifSquad
		if sq and not squads[sq] and not (IsValid(sq.leader) and sq.leader:IsPlayer() and sq.leader ~= ply) then
			squads[sq] = true
			n = n + 1
			API.SquadSearch(sq, tr.HitPos, (tr.HitPos - s:GetPos()):GetNormalized())
		end
	end

	ack(allies, n > 0)
	if n == 0 then
		Orders.Tell(ply, "No squad nearby to send")
		return nil
	end

	return tr.HitPos, n .. " squad(s) checking it out"
end

function HANDLERS.look(ply, tr, allies)
	ack(allies, true)
	return tr.HitPos, nil
end

function Ping.Do(ply, kind)
	local now = CurTime()
	if now < (ply.tifNextPing or 0) then return end
	ply.tifNextPing = now + Ping.COOLDOWN

	local start = ply:EyePos()
	local tr = util.TraceLine({ start = start, endpos = start + ply:GetAimVector() * Ping.RANGE, filter = ply, mask = MASK_SHOT })
	if not tr.Hit then return end

	if kind == "auto" then
		kind = enemy_at(ply, tr) and "enemy" or "look"
	end

	local handler = HANDLERS[kind]
	if not handler then return end

	local pos, text = handler(ply, tr, allies_near(ply))
	if not pos then return end

	broadcast(ply, kind, pos)
	if text then
		Orders.Tell(ply, text)
	end
end

local function finish_turns(now)
	for npc, t in pairs(Ping.turning) do
		if not IsValid(npc) or npc.tifDead then
			Ping.turning[npc] = nil
		elseif not npc.tifAct or now >= t.untilT then
			Ping.turning[npc] = nil

			if npc.tifAct then
				Act.Clear(npc)
			end

			if GR.CommandThrow(npc, t.pos, now) then
				Ping.throwers[npc] = true
			else
				TIF.Say(npc, "negative", 0.9)
			end
		end
	end
end

hook.Add("Tick", "tif_ping_throwers", function()
	if not next(Ping.throwers) and not next(Ping.turning) then return end

	local now = CurTime()
	finish_turns(now)

	for npc in pairs(Ping.throwers) do
		if not IsValid(npc) or npc.tifDead or not GR.OpenThink(npc, now) then
			Ping.throwers[npc] = nil
		end
	end
end)

concommand.Add("tif_ping", function(ply, cmd, args)
	if IsValid(ply) and ply:Alive() then
		Ping.Do(ply, args[1] or "auto")
	end
end, nil, "tif_ping [auto|enemy|grenade|search|look]: ping your crosshair for nearby allied soldiers")
