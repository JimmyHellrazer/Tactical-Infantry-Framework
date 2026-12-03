local TIF = TIF
TIF.Action = TIF.Action or {}
local Act = TIF.Action
TIF.Move = TIF.Move or {}
local Move = TIF.Move
TIF.Anim = TIF.Anim or {}
local A = TIF.Anim

TIF.React22 = TIF.React22 or {}
local R = TIF.React22

R.GRENADE_R = 300
R.DIVE_R = 140
R.SCAN_EVERY = 0.2
R.GRENADES = { npc_grenade_frag = true, grenade_ar2 = true, npc_contactgrenade = true, cw_grenade_thrown = true,
	m9k_thrown_m61 = true, tfa_mwb_frag = true, tif_grenade = true }
R.GRENADE_WORDS = { "grenade", "nade", "frag", "molotov", "semtex", "thr_", "thrown" }
R.NOT_GRENADE = { "weapon", "wep_", "ammo", "item", "launcher", "prop_", "env_", "info_", "pickup", "box", "crate",
	"spawner", "gib", "effect", "tracer", "viewmodel", "shell", "smoke" }
R.SHOCK_MIN, R.SHOCK_CHANCE = 45, 0.35
R.TOSS_R = 110
R.TOSS_DZ = 50
R.TOSS_MIN_FUSE = 1.1
R.TOSS_UNKNOWN_AGE = 1.6
R.TOSS_AWAY = 550
R.TOSS_CLIP = "mwg_throw_stand"
R.ASSESS_CHANCE = 0.8

local cvOn = CreateConVar("tif_react22", "1", FCVAR_ARCHIVE, "MW22 reactions: grenade dodges, pain shock, hit while unaware")

local function clip(npc, name)
	return npc.tifHomeHost and TIF.Rig.Clip(name, npc.tifHomeHost) or nil
end

local function free(npc)
	if not cvOn:GetBool() or npc.tifDead or npc.tifDying or npc.tifVeh or npc.tifDowned or npc.tifProne
		or npc.tifSurrendered or npc.tifCov or npc.tifReact or npc.tifBoard or npc.tifLeaving then
			return false
		end

	if not (TIF.HitsMW and TIF.HitsMW.Use(npc)) then return false end

	local a = npc.tifAct

	if a and not string.find(a.name or "", "^mw[tlxsrika]_") then
		return false
	end

	return true
end

R.Free = free

local function by_travel(npc, names, ang)
	local best, be
	for _, n in ipairs(names) do
		local c = clip(npc, n)
		if c and (c.move[1] ~= 0 or c.move[2] ~= 0) then
			local e = math.abs(math.AngleDifference(math.deg(math.atan2(c.move[2], c.move[1])), ang))
			if not be or e < be then
				best, be = n, e
			end
		end
	end

	return best, be
end

R.ByTravel = by_travel

local function hold(npc, now, d, label)
	npc.tifReact = { untilT = now + d }
	npc.tifAction = label
	npc.tifFire.want = false
end

local function play(npc, name, opts)
	Move.Stop(npc)
	npc.tifActivity, npc.tifLook, npc.tifPassiveBusy = nil, nil, nil
	return Act.Play(npc, name, opts or { root = true, clear = true })
end

local JUMPS = { "mwe_jump_2", "mwe_jump_4", "mwe_jump_6", "mwe_jump_8", "mwe_dodge_4", "mwe_dodge_6" }

function R.Dodge(npc, gpos, now)
	if not free(npc) then return false end

	local away = npc:GetPos() - gpos
	away.z = 0
	local dist = away:Length()

	if dist < 1 then
		away = -npc:GetForward()
	end

	local awayYaw = away:Angle().y
	if dist < R.DIVE_R and clip(npc, "mwe_dive_8") then
		npc:SetAngles(Angle(0, awayYaw, 0))
		local d1 = play(npc, "mwe_dive_8")
		if not d1 then return false end

		npc.tifReactChain = clip(npc, "mwe_dive_up_8") and { at = now + d1, name = "mwe_dive_up_8" } or nil
		local d2 = npc.tifReactChain and clip(npc, "mwe_dive_up_8").dur or 0
		hold(npc, now, d1 + d2, "diving from a grenade")
		return true
	end

	local rel = math.AngleDifference(awayYaw, npc:GetAngles().y)
	local name = by_travel(npc, JUMPS, rel)
	if not name then return false end

	local d = play(npc, name)
	if not d then return false end

	hold(npc, now, d, "jumping away from a grenade")
	return true
end

R.SMOTHER_R = 260
R.SMOTHER_DZ = 60
R.SMOTHER_CHEST = 28
R.SMOTHER_BLAST = 0.85
R.SMOTHER_GRENADES = { tif_grenade = true, npc_grenade_frag = true }
R.SMOTHER_KILL = 300
R.SMOTHER_LEAK_R = 0.35
R.SMOTHER_LEAK_DMG = 0.2
R.SmotherStats = R.SmotherStats or { dives = 0, blasts = 0 }

local cvSmother = CreateConVar("tif_grenade_smother", "75", FCVAR_ARCHIVE,
	"1 in N chance a soldier throws himself on a grenade that would hit his squadmates (0 = never)")

local function blast_radius()
	local cv = GetConVar("tif_grenade_radius")
	return cv and cv:GetFloat() or R.GRENADE_R
end

local function mates_near(npc, gp, r2)
	local sq = npc.tifSquad
	if not sq then return 0 end

	local n = 0

	for _, m in ipairs(sq.members) do
		if IsValid(m) and m ~= npc and not m.tifDead and m:GetPos():DistToSqr(gp) < r2 then
			n = n + 1
		end
	end

	return n
end

R.MatesNear = mates_near

local function thrower_of(g)
	local o = g:GetOwner()
	if IsValid(o) then return o end

	local t = g.GetSaveTable and g:GetSaveTable()
	return t and IsValid(t.m_hThrower) and t.m_hThrower or nil
end

function R.SmotherCandidate(g)
	if not R.SMOTHER_GRENADES[g:GetClass()] then return nil end
	if g.GetKind and g:GetKind() ~= "" and g:GetKind() ~= "frag" then return nil end

	local gp = g:GetPos()
	local owner = thrower_of(g)
	local rb = blast_radius()
	local best, bd

	for _, s in ipairs(TIF.Soldiers) do
		if IsValid(s) and s ~= owner and not (s.tifArch and s.tifArch.bomber) and free(s) and clip(s, "mwe_dive_8") then
			local p = s:GetPos()
			local d2 = p:DistToSqr(gp)

			if d2 < R.SMOTHER_R * R.SMOTHER_R and math.abs(p.z - gp.z) < R.SMOTHER_DZ
				and mates_near(s, gp, rb * rb) > 0 and (not bd or d2 < bd) then
				best, bd = s, d2
			end
		end
	end

	return best
end

local function smother_grenade(g, npc, fuse)
	if g:GetClass() == "tif_grenade" then
		g:SetFuse(fuse)
		g.tifSmotherer = npc
		return g
	end

	local n = ents.Create("tif_grenade")
	if not IsValid(n) then return nil end

	n:SetKind("frag")
	n:SetPos(g:GetPos())
	n:SetAngles(g:GetAngles())

	local owner = thrower_of(g)
	if IsValid(owner) then
		n:SetOwner(owner)
	end

	n:Spawn()
	n:Activate()
	n:SetFuse(fuse)
	n.tifSmotherer = npc
	n.tifDodged = true
	g:Remove()
	return n
end

function R.Smother(npc, g, now)
	local gp = g:GetPos()
	local to = gp - npc:GetPos()
	to.z = 0
	local dist = to:Length()
	if dist < 1 then
		to = npc:GetForward()
	else
		to:Mul(1 / dist)
	end

	local yaw = to:Angle().y
	local land = gp - to * R.SMOTHER_CHEST
	land.z = npc:GetPos().z
	npc:SetAngles(Angle(0, yaw, 0))

	local d = play(npc, "mwe_dive_8", { root = true, clear = true, to = { pos = land, yaw = yaw } })
	if not d then return nil end

	local ng = smother_grenade(g, npc, d * R.SMOTHER_BLAST)
	if not ng then return nil end

	local ph = ng:GetPhysicsObject()
	if IsValid(ph) then
		ph:EnableMotion(false)
	end

	local before = npc.tifNoDeathClip
	npc.tifSmother = ng
	npc.tifNoDeathClip = true
	hold(npc, now, d + 0.2, "on a grenade")

	timer.Simple(d + 0.5, function()
		if IsValid(npc) and not npc.tifDead and npc.tifSmother == ng then
			npc.tifSmother = nil
			npc.tifNoDeathClip = before
		end
	end)
	TIF.Say(npc, "grenade_incoming", 1)
	R.SmotherStats.dives = R.SmotherStats.dives + 1

	if TIF.Event then
		TIF.Event("grenade", "soldier ", npc:EntIndex(), " threw himself on a grenade, ", mates_near(npc, gp, blast_radius() ^ 2), " squadmates near")
	end

	return ng
end

function R.TrySmother(g, now)
	local n = cvSmother:GetInt()
	if n <= 0 then return nil end

	local s = R.SmotherCandidate(g)
	if not s or math.random(n) ~= 1 then return nil end

	return R.Smother(s, g, now), s
end

function R.SmotherBlast(g, sm, owner, pos, radius, damage)
	local att = IsValid(owner) and owner or g
	local d = DamageInfo()
	d:SetDamage(sm:Health() + R.SMOTHER_KILL)
	d:SetDamageType(DMG_BLAST)
	d:SetAttacker(att)
	d:SetInflictor(g)
	d:SetDamagePosition(pos)
	d:SetDamageForce(Vector(0, 0, 6000))
	sm:TakeDamageInfo(d)

	util.BlastDamage(g, att, pos, radius * R.SMOTHER_LEAK_R, damage * R.SMOTHER_LEAK_DMG)
	util.ScreenShake(pos, 3, 120, 0.5, 500)

	local ed = EffectData()
	ed:SetOrigin(pos)
	ed:SetScale(8)
	util.Effect("BloodImpact", ed, true, true)
	R.SmotherStats.blasts = R.SmotherStats.blasts + 1

	local sq = sm.tifSquad
	for _, m in ipairs(sq and sq.members or {}) do
		if IsValid(m) and m ~= sm and not m.tifDead then
			TIF.Say(m, "man_down", 0.8)
			break
		end
	end

	if TIF.Event then
		TIF.Event("grenade", "smothered by soldier ", sm:EntIndex())
	end
end

local classIsGrenade = {}

function R.IsGrenade(ent)
	if not IsValid(ent) then return false end
	if ent.tifGrenade ~= nil then return ent.tifGrenade == true end

	local cls = ent:GetClass()
	if R.GRENADES[cls] then return true end
	if ent:IsWeapon() or ent:IsPlayer() or ent:IsNPC() or ent:IsVehicle() then return false end

	local known = classIsGrenade[cls]
	if known ~= nil then return known end

	local low = string.lower(cls)
	local is = false

	for _, w in ipairs(R.GRENADE_WORDS) do
		if string.find(low, w, 1, true) then
			is = true
			break
		end
	end

	if is then
		for _, w in ipairs(R.NOT_GRENADE) do
			if string.find(low, w, 1, true) then
				is = false
				break
			end
		end
	end

	classIsGrenade[cls] = is
	return is
end

local tracked = {}

local function track(ent)
	if R.IsGrenade(ent) then
		tracked[ent] = CurTime()
	end
end

local cvToss = CreateConVar("tif_grenade_throwback", "0.45", FCVAR_ARCHIVE,
	"Chance a soldier next to an enemy grenade picks it up and throws it back (0 = never)", 0, 1)

local function toss_time_ok(g, now)
	if g.tifFuseAt then return g.tifFuseAt - now > R.TOSS_MIN_FUSE end

	local born = tracked[g]
	return type(born) == "number" and now - born < R.TOSS_UNKNOWN_AGE
end

local function toss_target(npc, gp)
	local GR = TIF.GrenadeMW
	local c = npc.tifPrimaryC
	local pos = npc:GetPos()

	if c and c.pos and GR and pos:Distance(c.pos) >= GR.SafeMin() and pos:Distance(c.pos) <= GR.MAX then
		return c.pos
	end

	local away = pos - gp
	local sq = npc.tifSquad
	if sq and sq.members then
		local cx, cy, n = 0, 0, 0
		for _, m in ipairs(sq.members) do
			if IsValid(m) and m ~= npc and not m.tifDead then
				local mp = m:GetPos()
				cx, cy, n = cx + mp.x, cy + mp.y, n + 1
			end
		end
		if n > 0 then
			away = pos - Vector(cx / n, cy / n, pos.z)
		end
	end

	away.z = 0
	if away:LengthSqr() < 1 then away = npc:GetForward() end
	away:Normalize()

	local raw = pos + away * R.TOSS_AWAY
	return (Move.Snap and Move.Snap(raw)) or raw
end

local function release(g, npc, plan, target)
	if not IsValid(g) then return end

	local GR = TIF.GrenadeMW
	local alive = IsValid(npc) and not npc.tifDead
	local src = alive and (plan and plan.src or (npc:GetPos() + Vector(0, 0, 64) + npc:GetForward() * 24)) or g:GetPos()
	local vel = plan and plan.vel

	if alive and not vel and GR then
		vel = GR.Velocity(src, target, GR.BaseT(src, target))
	end

	g:SetPos(src)
	g:SetNoDraw(false)

	if alive and g:GetClass() == "tif_grenade" then
		g:SetOwner(npc)
	end

	local ph = g:GetPhysicsObject()
	if IsValid(ph) then
		ph:EnableMotion(true)
		ph:Wake()
		ph:SetVelocity(alive and vel or Vector())
	end

	g.tifDodged = nil
end

function R.TryToss(g, now)
	local chance = cvToss:GetFloat()
	if chance <= 0 or g.tifTossed or not toss_time_ok(g, now) then return nil end

	local GR = TIF.GrenadeMW
	if not GR then return nil end

	local gp = g:GetPos()
	local owner = thrower_of(g)
	local best, bd

	for _, s in ipairs(TIF.Soldiers) do
		if IsValid(s) and s ~= owner and free(s) and not s.tifThrow and clip(s, R.TOSS_CLIP)
			and not (IsValid(owner) and TIF.Relation(s, owner) == TIF.REL_ALLY) then
			local p = s:GetPos()
			local d2 = p:DistToSqr(gp)

			if d2 < R.TOSS_R * R.TOSS_R and math.abs(p.z - gp.z) < R.TOSS_DZ and (not bd or d2 < bd) then
				best, bd = s, d2
			end
		end
	end

	if not best or math.random() > chance then return nil end

	local target = toss_target(best, gp)
	local yaw = (target - best:GetPos()):Angle().y
	local d = play(best, R.TOSS_CLIP, { to = { pos = best:GetPos(), yaw = yaw }, clear = true })
	if not d then return nil end

	g.tifTossed, g.tifDodged = true, true
	local ph = g:GetPhysicsObject()
	if IsValid(ph) then
		ph:EnableMotion(false)
	end
	g:SetNoDraw(true)
	g:SetPos(best:GetPos() + Vector(0, 0, 40))

	local plan = GR.Plan(best, target, GR.Srcs(best, target, 64))
	local at = d * GR.ReleaseU(clip(best, R.TOSS_CLIP))

	hold(best, now, d * 0.85, "throwing a grenade back")
	TIF.Say(best, "grenade_incoming", 1)
	timer.Simple(at, function() release(g, best, plan, target) end)

	if TIF.Event then
		TIF.Event("grenade", "soldier ", best:EntIndex(), " threw back a ", g:GetClass())
	end

	return best
end

hook.Add("OnEntityCreated", "tif_react22_grenades", function(ent)
	timer.Simple(0, function()
		if IsValid(ent) then track(ent) end
	end)
end)

timer.Simple(0, function()
	for _, ent in ipairs(ents.GetAll()) do
		track(ent)
	end
end)

local nextScan = 0
hook.Add("Think", "tif_react22_grenades", function()
	local now = CurTime()
	if now < nextScan or TIF.AIDisabled() then return end

	nextScan = now + R.SCAN_EVERY

	do
		for g in pairs(tracked) do
			if not IsValid(g) then
				tracked[g] = nil
			elseif not g.tifDodged and g.tifDodgeable ~= false and not IsValid(g:GetParent())
				and g:GetVelocity():LengthSqr() < 250 * 250 then
				local gp = g:GetPos()
				local any = false
				local hero

				if not g.tifTossRolled then
					g.tifTossRolled = true
					hero = R.TryToss(g, now)
				end

				if not hero and not g.tifSmotherRolled then
					g.tifSmotherRolled = true
					local ng
					ng, hero = R.TrySmother(g, now)

					if ng and ng ~= g then
						g = ng
					end
				end

				for _, s in ipairs(TIF.Soldiers) do
					if IsValid(s) and s ~= hero and not s.tifDead and s:GetPos():DistToSqr(gp) < R.GRENADE_R * R.GRENADE_R
						and math.abs(s:GetPos().z - gp.z) < 80 then
						any = true

						if R.Dodge(s, gp, now) then
							TIF.Say(s, "grenade_incoming", 0.7)
						end
					end
				end

				if any then
					g.tifDodged = true
				end
			end
		end
	end
end)

R.VEH_SPEED, R.VEH_TIME, R.VEH_LANE = 220, 1.3, 70

local function is_vehicle(e)
	if e:IsVehicle() then return true end

	local c = e:GetClass()
	return string.find(c, "glide", 1, true) ~= nil or string.find(c, "fphysics", 1, true) ~= nil or e.IsGlideVehicle == true
end

function R.VehicleDodge(npc, veh, now)
	if not free(npc) or npc.tifVeh then return false end

	local v = veh:GetVelocity()
	v.z = 0
	local speed = v:Length()
	local dir = v / math.max(1, speed)
	local rel = npc:GetPos() - veh:GetPos()
	rel.z = 0
	local along = rel:Dot(dir)
	local lateral = rel:Dot(Vector(-dir.y, dir.x, 0))

	if along < 0 or along / speed > R.VEH_TIME or math.abs(lateral) > R.VEH_LANE then
		return false
	end

	local awayW = Vector(-dir.y, dir.x, 0) * (lateral >= 0 and 1 or -1)
	local ang = math.AngleDifference(awayW:Angle().y, npc:GetAngles().y)
	local close = along / speed < 0.6
	local names = {}

	for _, n in ipairs({ "2", "4", "6", "8" }) do
		names[#names + 1] = (close and "mwz_vdodge_short_" or "mwz_vdodge_") .. n
	end

	local name = by_travel(npc, names, ang) or by_travel(npc, { "mwz_vdodge_2", "mwz_vdodge_4", "mwz_vdodge_6", "mwz_vdodge_8" }, ang)
	if not name then return false end

	local d = play(npc, name)
	if not d then return false end

	hold(npc, now, d * 0.7, "dodging a vehicle")
	TIF.Say(npc, "swear", 0.8)
	return true
end

local nextVeh, nextList, vehList = 0, 0, {}
hook.Add("Think", "tif_react22_vehicles", function()
	local now = CurTime()
	if now < nextVeh or TIF.AIDisabled() or not cvOn:GetBool() then return end

	nextVeh = now + R.SCAN_EVERY

	if now >= nextList then
		nextList = now + 2
		vehList = {}

		for _, e in ipairs(ents.GetAll()) do
			if IsValid(e) and is_vehicle(e) then
				vehList[#vehList + 1] = e
			end
		end
	end

	for _, veh in ipairs(vehList) do
		if IsValid(veh) and is_vehicle(veh) and veh:GetVelocity():Length2DSqr() > R.VEH_SPEED * R.VEH_SPEED then
			local vp = veh:GetPos()
			for _, s in ipairs(TIF.Soldiers) do
				if IsValid(s) and not s.tifDead and not s.tifVeh and s:GetPos():DistToSqr(vp) < 600 * 600 then
					R.VehicleDodge(s, veh, now)
				end
			end
		end
	end
end)

function R.Shock(npc, dmg, now)
	if not free(npc) or dmg:GetDamage() < R.SHOCK_MIN or math.random() > R.SHOCK_CHANCE then
		return false
	end

	local st = npc:GetTIFStance() == A.STANCE_CROUCH and "crouch" or "stand"
	local d1 = play(npc, "mwe_shock_" .. st)
	if not d1 then return false end

	local rec = "mwe_shock_" .. st .. "_rec"
	npc.tifReactChain = clip(npc, rec) and { at = now + d1, name = rec } or nil
	hold(npc, now, d1 + (npc.tifReactChain and clip(npc, rec).dur or 0), "in shock")
	return true
end

function R.Assess(npc, dmg, now)
	if not free(npc) or npc.tifAware ~= TIF.AWARE.UNAWARE or math.random() > R.ASSESS_CHANCE then
		return false
	end

	local att = dmg:GetAttacker()
	local from = IsValid(att) and att:GetPos() or (npc:GetPos() - dmg:GetDamageForce())
	local want = math.AngleDifference((from - npc:GetPos()):Angle().y, npc:GetAngles().y)
	local best, be

	for _, n in ipairs({ "mwe_assess_2", "mwe_assess_4", "mwe_assess_6", "mwe_assess_8" }) do
		local c = clip(npc, n)
		if c then
			local e = math.abs(math.AngleDifference(c.move[3] or 0, want))
			if not be or e < be then
				best, be = n, e
			end
		end
	end

	local d = best and play(npc, best)
	if not d then return false end

	hold(npc, now, d * 0.85, "hit: where from?")
	return true
end

function R.Think(npc, now)
	local ch = npc.tifReactChain
	if ch and now >= ch.at then
		npc.tifReactChain = nil
		Act.Play(npc, ch.name, { root = true, clear = true })
	end
end
