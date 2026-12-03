local TIF = TIF
TIF.Projectiles = TIF.Projectiles or {}
local P = TIF.Projectiles

P.ANY = "*"
P.Classes = P.Classes or {}

local warned = {}

local function problem(class)
	local stored = scripted_ents.GetStored(class)
	local t = stored and stored.t
	if not t then return "no scripted entity named " .. class end
	if type(t.TIFRadius) ~= "number" then return class .. " needs ENT.TIFRadius (number)" end
	if type(t.TIFAntiTank) ~= "boolean" then return class .. " needs ENT.TIFAntiTank (true or false)" end
	if type(t.TIFLaunch) ~= "function" then return class .. " needs ENT:TIFLaunch(dir, shooter, params)" end
	return nil, t
end

function P.Set(launcher, class)
	if type(launcher) ~= "string" then
		error("TIF projectile: pass a launcher weapon class or \"*\" for all launchers", 2)
	end

	if class ~= nil and type(class) ~= "string" then
		error("TIF projectile: pass an entity class name or nil", 2)
	end

	local old = P.Classes[launcher]
	if old and class and old ~= class then
		TIF.Warn("projectile for ", launcher, " replaced: ", old, " -> ", class)
	end

	P.Classes[launcher] = class
	warned[launcher] = nil
end

function P.Def(launcher)
	local key = launcher and P.Classes[launcher] and launcher or P.ANY
	local class = P.Classes[key]
	if not class then return nil end

	local err, t = problem(class)
	if err then
		if not warned[key] then
			warned[key] = true
			TIF.Warn("projectile override for ", key, " ignored: ", err)
		end

		return nil
	end

	return t, class
end

function P.Radius(launcher, fallback)
	local t = P.Def(launcher)
	return t and math.max(0, t.TIFRadius) or fallback
end

function P.AntiTank(launcher)
	local t = P.Def(launcher)
	if not t then return true end
	return t.TIFAntiTank
end

function P.Launch(npc, launcher, params, pos, dir)
	local _, class = P.Def(launcher)
	if not class then return nil end

	local e = ents.Create(class)
	if not IsValid(e) then return nil end

	e:SetPos(pos)
	e:SetAngles(dir:Angle())
	e:SetOwner(npc)
	e:Spawn()
	e:Activate()

	local ok, err = pcall(e.TIFLaunch, e, dir, npc, params)
	if not ok then
		TIF.Error("projectile ", class, " TIFLaunch: ", tostring(err))
		SafeRemoveEntity(e)
		return nil
	end

	return e
end
