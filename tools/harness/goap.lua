-- Offline test for experimental F.E.A.R.-style GOAP AI (rtxlib.goap + tif/ai/*_goap*.lua)
local pass, fail = 0, 0
local function check(c, what)
	if c then pass = pass + 1 else fail = fail + 1 print("FAIL: " .. what) end
end

local V = {}
V.__index = V
function Vector(x, y, z)
	if type(x) == "table" then return setmetatable({ x = x.x, y = x.y, z = x.z }, V) end
	return setmetatable({ x = x or 0, y = y or 0, z = z or 0 }, V)
end
V.__add = function(a, b) return Vector(a.x + b.x, a.y + b.y, a.z + b.z) end
V.__sub = function(a, b) return Vector(a.x - b.x, a.y - b.y, a.z - b.z) end
V.__mul = function(a, b) if type(a) == "number" then a, b = b, a end return Vector(a.x * b, a.y * b, a.z * b) end
V.__div = function(a, b) return Vector(a.x / b, a.y / b, a.z / b) end
function V:Add(o) self.x, self.y, self.z = self.x + o.x, self.y + o.y, self.z + o.z end
function V:Length() return math.sqrt(self.x ^ 2 + self.y ^ 2 + self.z ^ 2) end
function V:LengthSqr() return self.x ^ 2 + self.y ^ 2 + self.z ^ 2 end
function V:Distance(o) return (self - o):Length() end
function V:DistToSqr(o) return (self - o):LengthSqr() end
vector_origin = Vector(0, 0, 0)

FCVAR_ARCHIVE, FCVAR_REPLICATED, MASK_SOLID_BRUSHONLY, ACT_VM_RELOAD = 1, 2, 4, 183
function IsValid(x) return x ~= nil and x ~= false and not (type(x) == "table" and x.removed) end
math.Rand = function(a, b) return (a + b) * 0.5 end

local now = 100
function CurTime() return now end

local cvarsMap = {}
function CreateConVar(name, def)
	local c = { v = def }
	c.GetBool = function() return tonumber(c.v) ~= 0 end
	c.GetFloat = function() return tonumber(c.v) end
	c.GetDefault = function() return def end
	cvarsMap[name] = c
	return c
end

local hooks = {}
hook = { Add = function(ev, id, fn) hooks[ev .. ":" .. id] = fn end }

local walls = {} -- list of { x0, x1, y0, y1 } blocking LOS
util = {
	TraceLine = function(t)
		local hit = false
		for _, w in ipairs(walls) do
			for k = 1, 10 do
				local u = k / 10
				local x = t.start.x + (t.endpos.x - t.start.x) * u
				local y = t.start.y + (t.endpos.y - t.start.y) * u
				if x >= w[1] and x <= w[2] and y >= w[3] and y <= w[4] then
					hit = true
					break
				end
			end
			if hit then break end
		end
		if t.output then t.output.Hit = hit return t.output end
		return { Hit = hit }
	end,
}

rtxlib = { math = {}, ds = {}, goap = {} }
assert(loadfile(ROOT .. "tif/vendor/rtxlib/math.lua"))()
assert(loadfile(ROOT .. "tif/vendor/rtxlib/ds.lua"))()
assert(loadfile(ROOT .. "tif/vendor/rtxlib/goap.lua"))()

local moveGoals, reloads, coverSeeks, barks = {}, 0, 0, {}
TIF = {
	AWARE = { UNAWARE = 0, SUSPICIOUS = 1, ALERTED = 2, SEARCHING = 3, ENGAGED = 4 },
	Anim = { STANCE_STAND = 0, STANCE_CROUCH = 1, MODE_RELAXED = 0, MODE_AIM = 1 },
	Prof = { Begin = function() end, End = function() end },
	Move = {
		Snap = function(p) return Vector(p) end,
		SetGoal = function(npc, p, sp, tag) moveGoals[npc] = { pos = p, speed = sp, tag = tag } return true end,
		Stop = function(npc) moveGoals[npc] = nil end,
		Moving = function(npc) return moveGoals[npc] ~= nil end,
		CombatGait = function() return "sprint" end,
	},
	Weapon = {
		Reloading = function(npc) return npc.tifWep and npc.tifWep.reloadEnd > now end,
		StartReload = function(npc)
			reloads = reloads + 1
			npc.tifWep.reloadEnd = now + 2
		end,
	},
	Cover = {
		StillGood = function(pt) return pt.valid ~= false end,
	},
	CoverBehave = {
		In = function(npc) return npc.tifCov ~= nil end,
		Leave = function(npc) npc.tifCov = nil end,
		Seek = function(npc, threat)
			coverSeeks = coverSeeks + 1
			if npc._noCover then
				npc.tifCoverSearchFailed = true
				npc.tifNextCoverSearch = now + 5
				return false
			end
			npc.tifCov = { phase = "move", origin = npc:GetPos() + Vector(30, 0, 0), pt = { valid = true } }
			return true
		end,
		Update = function(npc)
			if npc.tifCov and npc.tifCov.phase == "move" then
				npc.tifCov.phase = "idle"
			end
			return true
		end,
	},
	GrenadeMW = {
		OpenThrow = function(npc) npc.tifThrow = { t = now } return true end,
		OpenThink = function(npc) return npc.tifThrow ~= nil end,
	},
	Squad = {
		Members = function(sq) return sq.members end,
	},
	FactionOf = function(e) return e.faction or "usmc" end,
	IsLiveCombatant = function(e) return IsValid(e) and not e.dead end,
	Say = function(npc, ev) barks[#barks + 1] = ev end,
}

assert(loadfile(ROOT .. "tif/ai/sh_goap.lua"))()
assert(loadfile(ROOT .. "tif/ai/sv_goap_world.lua"))()
assert(loadfile(ROOT .. "tif/ai/sv_goap_actions.lua"))()
assert(loadfile(ROOT .. "tif/ai/sv_goap_brain.lua"))()

local G = TIF.GOAP

-- 1. Defaults: off by default!
check(cvarsMap.tif_exp_goap.v == "0", "tif_exp_goap defaults to 0 (off)")
check(G.Enabled() == false and G.SquadEnabled() == false and G.KillzonesEnabled() == false, "all GOAP features disabled when master toggle is 0")

cvarsMap.tif_exp_goap.v = "1"
check(G.Enabled() == true and G.SquadEnabled() == true and G.KillzonesEnabled() == true, "turning on tif_exp_goap enables subfeatures")

-- 2. Generic rtxlib.goap multi-step chaining
do
	local planner = rtxlib.goap.Planner({
		rtxlib.goap.Action({ name = "TakeCover", eff = { atCover = true }, cost = 2 }),
		rtxlib.goap.Action({ name = "Reload", pre = { atCover = true }, eff = { hasAmmo = true }, cost = 1 }),
		rtxlib.goap.Action({ name = "Shoot", pre = { hasAmmo = true }, eff = { dead = true }, cost = 1 }),
	})
	local plan, cost = planner:Plan({ atCover = false, hasAmmo = false, dead = false }, { dead = true })
	check(plan and #plan == 3 and plan[1].name == "TakeCover" and plan[2].name == "Reload" and plan[3].name == "Shoot" and cost == 4,
		"rtxlib.goap regressive A* chains TakeCover -> Reload -> Shoot")
end

local function make_soldier(pos, opts)
	opts = opts or {}
	local s = {
		TIFSoldier = true,
		faction = opts.faction or "usmc",
		pos = Vector(pos),
		hp = opts.hp or 100,
		maxHp = 100,
		tifArch = { aggression = opts.agg or 0.5, coverUse = opts.coverUse or 0.7, prefRange = { 180, 900 }, headshotChance = 0.1 },
		tifArchId = opts.archId or "rifleman",
		tifWep = { ammo = opts.ammo ~= nil and opts.ammo or 30, clip = 30, reloadEnd = 0 },
		tifFire = { want = false },
		tifSupp = opts.supp or 0,
		tifGrenades = opts.grenades or 0,
		tifAware = TIF.AWARE.ENGAGED,
		nw = {},
	}
	function s:GetPos() return self.pos end
	function s:GetForward() return Vector(1, 0, 0) end
	function s:Health() return self.hp end
	function s:GetMaxHealth() return self.maxHp end
	function s:WorldSpaceCenter() return self.pos + Vector(0, 0, 36) end
	function s:SetNW2String(k, v) self.nw[k] = v end
	function s:GetNW2String(k, d) return self.nw[k] or d end
	function s:SetNW2Vector(k, v) self.nw[k] = v end
	function s:GetNW2Vector(k, d) return self.nw[k] or d end
	return s
end

local function make_enemy(pos, opts)
	opts = opts or {}
	local e = {
		pos = Vector(pos),
		aim = Vector(opts.aim or Vector(-1, 0, 0)),
		hp = opts.hp or 100,
		maxHp = 100,
		clip = opts.clip ~= nil and opts.clip or 30,
	}
	function e:IsPlayer() return true end
	function e:GetPos() return self.pos end
	function e:EyePos() return self.pos + Vector(0, 0, 56) end
	function e:WorldSpaceCenter() return self.pos + Vector(0, 0, 36) end
	function e:GetAimVector() return self.aim end
	function e:GetForward() return self.aim end
	function e:Health() return self.hp end
	function e:GetMaxHealth() return self.maxHp end
	function e:Crouching() return opts.crouch == true end
	function e:GetActiveWeapon()
		return { GetMaxClip1 = function() return 30 end, Clip1 = function() return e.clip end, GetActivity = function() return 0 end }
	end
	return e
end

-- 3. Dry in the open -> plans TakeCover -> ReloadInCover
do
	local s = make_soldier(Vector(0, 0, 0), { ammo = 0 })
	local enemy = make_enemy(Vector(600, 0, 0))
	local c = { ent = enemy, pos = enemy.pos, visible = true, seenAt = now, heardAt = now }
	local w = G.BuildWorld(s, c, now)
	local goal, plan = rtxlib.goap.Choose(G.Planner, G.Goals, w, s)
	check(goal and goal.name == "ReloadSafely", "empty mag chooses ReloadSafely")
	check(plan and #plan == 2 and plan[1].name == "TakeCover" and plan[2].name == "ReloadInCover",
		"empty mag in open chains TakeCover -> ReloadInCover (got " .. (plan and #plan or 0) .. " steps)")

	-- No cover available -> falls back to ReloadExposed
	s._noCover = true
	s.tifCoverSearchFailed = true
	s.tifNextCoverSearch = now + 10
	local w2 = G.BuildWorld(s, c, now)
	local g2, p2 = rtxlib.goap.Choose(G.Planner, G.Goals, w2, s)
	check(g2 and g2.name == "ReloadSafely" and p2 and #p2 == 1 and p2[1].name == "ReloadExposed",
		"empty mag with no cover falls back to ReloadExposed")
end

-- 4. Killzone avoidance & EscapeDanger
do
	G.ClearKillzones()
	local deadAlly = make_soldier(Vector(10, 0, 0))
	hooks["TIF_SoldierKilled:tif_goap_killzones"](deadAlly, nil)
	local inKZ, heat = G.InKillzone("usmc", Vector(40, 0, 0), now)
	check(inKZ and heat > 0.5, "fresh ally death creates killzone")
	check(G.KillzonePenalty("usmc", Vector(40, 0, 0), now) < -1.5, "killzone penalizes nearby cover/flank points")

	local s = make_soldier(Vector(40, 0, 0))
	local enemy = make_enemy(Vector(600, 0, 0))
	local c = { ent = enemy, pos = enemy.pos, visible = true, seenAt = now, heardAt = now }
	local w = G.BuildWorld(s, c, now)
	local goal, plan = rtxlib.goap.Choose(G.Planner, G.Goals, w, s)
	check(goal and goal.name == "EscapeDanger" and plan and plan[1].name == "TakeCover", "standing in fresh killzone triggers EscapeDanger")

	-- After TTL expires, killzone clears
	check(G.InKillzone("usmc", Vector(40, 0, 0), now + G.KILLZONE_TTL + 1) == false, "killzone expires after TTL")
	G.ClearKillzones()
end

-- 5. Enemy state reading: entrenched -> FlushEnemy (grenade), reloading -> ExploitPush, aiming at exposed -> EscapeDanger
do
	local enemy = make_enemy(Vector(550, 0, 0), { crouch = true })
	local s = make_soldier(Vector(0, 0, 0), { grenades = 2 })
	local c = { ent = enemy, pos = enemy.pos, visible = false, seenAt = now - 2, heardAt = now - 1 }
	G.ReadEnemy(enemy, s, c, now)
	now = now + 5
	c.seenAt = now - 2
	c.heardAt = now - 1
	local w = G.BuildWorld(s, c, now)
	check(w.targetInCover == true, "enemy staying in place behind cover detected as entrenched")
	local goal, plan = rtxlib.goap.Choose(G.Planner, G.Goals, w, s)
	check(goal and goal.name == "FlushEnemy" and plan and plan[1].name == "ThrowGrenadeFlush",
		"entrenched enemy + grenade triggers FlushEnemy -> ThrowGrenadeFlush")

	-- Enemy reloading -> ExploitPush
	local enemy2 = make_enemy(Vector(500, 0, 0), { clip = 0, aim = Vector(0, 1, 0) })
	local s2 = make_soldier(Vector(0, 0, 0), { agg = 0.7 })
	local c2 = { ent = enemy2, pos = enemy2.pos, visible = true, seenAt = now, heardAt = now }
	local w2 = G.BuildWorld(s2, c2, now)
	check(w2.targetVulnerable == true, "reloading enemy detected as vulnerable")
	local g2, p2 = rtxlib.goap.Choose(G.Planner, G.Goals, w2, s2)
	check(g2 and g2.name == "ExploitPush" and p2 and p2[1].name == "PushAttack", "reloading enemy triggers ExploitPush -> PushAttack")

	-- Enemy aiming straight at exposed & hurt soldier -> EscapeDanger
	local enemy3 = make_enemy(Vector(500, 0, 0), { aim = Vector(-1, 0, 0) })
	local s3 = make_soldier(Vector(0, 0, 0), { hp = 55 })
	local c3 = { ent = enemy3, pos = enemy3.pos, visible = true, seenAt = now, heardAt = now }
	local w3 = G.BuildWorld(s3, c3, now)
	check(w3.aimedAt == true, "direct enemy aim at exposed soldier detected")
	local g3 = rtxlib.goap.Choose(G.Planner, G.Goals, w3, s3)
	check(g3 and g3.name == "EscapeDanger", "exposed wounded soldier under enemy crosshair triggers EscapeDanger")
end

-- 6. Concealed flank route preference & Squad Blackboard handshake
do
	-- Wall blocking the +Y approach midpoint, open on -Y: concealed flanker should pick +Y!
	walls = { { 150, 350, 150, 380 } }
	local enemy = make_enemy(Vector(600, 0, 0), { aim = Vector(-1, 0, 0), crouch = true })
	local fp = G.FindFlankPoint(Vector(0, 0, 0), enemy.pos, enemy, "usmc", now)
	check(fp ~= nil and fp.y > 0, "concealed flank evaluator prefers blocked approach (+Y) over open crosshair")

	local m1 = make_soldier(Vector(0, -40, 0), { archId = "support" })
	local m2 = make_soldier(Vector(0, 40, 0), { archId = "assault" })
	local sq = {
		id = 1, faction = "usmc", members = { m1, m2 }, order = { kind = "free" },
		knowledge = { [enemy] = { pos = enemy.pos, time = now } },
	}
	m1.tifSquad, m2.tifSquad = sq, sq
	-- Prime entrenchment for enemy
	G.ReadEnemy(enemy, m1, { pos = enemy.pos, visible = false, seenAt = now, heardAt = now }, now)
	now = now + 5
	sq.knowledge[enemy].time = now
	G.PlanSquad(sq, now)
	local d1, d2 = G.DirectiveOf(m1), G.DirectiveOf(m2)
	check(sq.tactic and sq.tactic.kind == "flank", "squad blackboard coordinates suppress-and-flank on entrenched enemy")
	check(d1 and d1.order == "suppress" and d2 and d2.order == "flank" and d2.goal ~= nil,
		"support assigned base-of-fire suppress, assault assigned concealed flank")
	walls = {}
end

-- 7. End-to-end GOAP.Think multi-step plan execution (TakeCover -> ReloadInCover)
do
	local s = make_soldier(Vector(0, 0, 0), { ammo = 0 })
	local enemy = make_enemy(Vector(700, 0, 0))
	local c = { ent = enemy, pos = enemy.pos, visible = true, seenAt = now, heardAt = now }
	cvarsMap.tif_exp_goap_debug.v = "1"
	local reloadsBefore = reloads

	-- Tick 1: starts TakeCover (CoverBehave.Seek -> phase moves to idle -> TakeCover completes -> advances to ReloadInCover!)
	G.Think(s, c, TIF.AWARE.ENGAGED, now)
	check(s.tifGoap and s.tifGoap.goal and s.tifGoap.goal.name == "ReloadSafely", "Think selected ReloadSafely")
	check(reloads == reloadsBefore + 1, "TakeCover completed and chained directly into ReloadInCover")
	check(s.nw.tif_goap_dbg ~= nil and s.nw.tif_goap_dbg:find("ReloadSafely", 1, true) ~= nil, "debug overlay NW2 string published")

	-- Finish reload -> next tick replans into PeekAttack!
	now = now + 3
	s.tifWep.ammo, s.tifWep.reloadEnd = 30, 0
	G.Think(s, c, TIF.AWARE.ENGAGED, now)
	check(s.tifGoap.goal.name == "EliminateTarget" and s.tifGoap.action.name == "PeekAttack",
		"after reload finishes in cover, transitions cleanly to PeekAttack")
end

-- 8. Anti-wall-suppression, suppression fatigue, and corner push escalation
do
	-- Wall directly in front of the soldier at x = 60..80 (indoor hallway corner)
	walls = { { 60, 80, -200, 200 } }
	local enemy = make_enemy(Vector(400, 0, 0))
	local s = make_soldier(Vector(0, 0, 0), { agg = 0.6 })
	local sq = {
		id = 2, faction = "usmc", members = { s }, order = { kind = "free" },
		goap = { directives = { [s] = { order = "suppress", reason = "test" } } },
	}
	s.tifSquad = sq
	local c = { ent = enemy, pos = enemy.pos, visible = false, seenAt = now - 4, heardAt = now - 3 }
	local w = G.BuildWorld(s, c, now)
	check(w.hasFireLane == false, "wall directly in front blocks hasFireLane")
	local goal, plan = rtxlib.goap.Choose(G.Planner, G.Goals, w, s)
	check(goal and goal.name == "ExploitPush" and plan and plan[1].name == "PushAttack",
		"soldier with sq:suppress behind a wall pushes up instead of shooting drywall (got " .. tostring(goal and goal.name) .. ")")

	-- Even with a fresh sightline, SuppressOpen runs once then fatigues out so they push up instead of suppressing forever
	walls = {}
	local cVis = { ent = enemy, pos = enemy.pos, visible = true, seenAt = now, heardAt = now }
	local s2 = make_soldier(Vector(0, 0, 0), { agg = 0.6 })
	s2._noCover = true
	s2.tifCoverSearchFailed = true
	s2.tifNextCoverSearch = now + 10
	s2.tifSquad = {
		id = 3, faction = "usmc", members = { s2 }, order = { kind = "free" },
		goap = { directives = { [s2] = { order = "suppress", reason = "test" } } },
	}
	G.Think(s2, cVis, TIF.AWARE.ENGAGED, now)
	check(s2.tifGoap.goal.name == "SuppressEnemy" and s2.tifGoap.action.name == "SuppressOpen",
		"with clear fire lane, starts SuppressOpen")
	now = now + 2.5
	cVis.seenAt, cVis.heardAt = now, now
	G.Think(s2, cVis, TIF.AWARE.ENGAGED, now) -- completes SuppressOpen, sets fatigue + cooldown
	now = now + 0.8
	cVis.seenAt, cVis.heardAt = now, now
	G.Think(s2, cVis, TIF.AWARE.ENGAGED, now)
	check(s2.tifGoap.goal.name ~= "SuppressEnemy",
		"after suppression burst finishes, fatigue switches away from SuppressEnemy (got " .. tostring(s2.tifGoap.goal and s2.tifGoap.goal.name) .. ")")
end

-- 9. Settings UI check: dedicated experimental Spawnmenu category exists
do
	local uiSrc = io.open(ROOT .. "tif/ui/cl_settings.lua"):read("*a")
	check(uiSrc:find('spawnmenu.AddToolCategory("Options", CATEGORY_EXP, "Tactical Infantry (Experimental)")', 1, true) ~= nil,
		"dedicated Experimental category added in Spawnmenu Options")
	check(uiSrc:find('"tif_exp_goap"', 1, true) ~= nil, "tif_exp_goap toggle exposed in Experimental panel")
end

print(string.format("passed %d, failed %d", pass, fail))
if fail > 0 then os.exit(1) end
