local TIF = TIF
TIF.GrenadeTypes = TIF.GrenadeTypes or {}
local GT = TIF.GrenadeTypes

GT.KINDS = { frag = true, flash = true }
GT.DANGEROUS = { frag = true, flash = false }
GT.Classes = GT.Classes or {}
GT.Live = GT.Live or {}
GT.IN_ROOM = 24

local warned = {}

local function problem(class)
	local stored = scripted_ents.GetStored(class)
	local t = stored and stored.t
	if not t then return "no scripted entity named " .. class end
	if type(t.TIFRadius) ~= "number" then return class .. " needs ENT.TIFRadius (number)" end
	if type(t.TIFDetonate) ~= "function" then return class .. " needs ENT:TIFDetonate(pos, thrower)" end
	if t.TIFDangerous ~= nil and type(t.TIFDangerous) ~= "boolean" then return class .. ": ENT.TIFDangerous must be true or false" end
	if t.TIFStuns ~= nil and type(t.TIFStuns) ~= "boolean" then return class .. ": ENT.TIFStuns must be true or false" end
	return nil, t
end

function GT.Set(kind, class)
	if not GT.KINDS[kind] then
		error("TIF grenade: unknown kind '" .. tostring(kind) .. "' (frag or flash)", 2)
	end

	if class ~= nil and type(class) ~= "string" then
		error("TIF grenade: pass an entity class name or nil", 2)
	end

	local old = GT.Classes[kind]
	if old and class and old ~= class then
		TIF.Warn("grenade ", kind, " replaced: ", old, " -> ", class)
	end

	GT.Classes[kind] = class
	warned[kind] = nil
end

function GT.Def(kind)
	local class = GT.Classes[kind]
	if not class then return nil end

	local err, t = problem(class)
	if err then
		if not warned[kind] then
			warned[kind] = true
			TIF.Warn("grenade ", kind, " override ignored: ", err)
		end

		return nil
	end

	return t, class
end

function GT.Radius(kind, fallback)
	local t = GT.Def(kind)
	return t and math.max(0, t.TIFRadius) or fallback
end

function GT.Dangerous(kind)
	local t = GT.Def(kind)
	if t and t.TIFDangerous ~= nil then return t.TIFDangerous end
	return GT.DANGEROUS[kind]
end

function GT.Stuns(kind)
	local t = GT.Def(kind)
	if not t or t.TIFStuns == nil then return kind == "flash" end
	return t.TIFStuns
end

function GT.Create(kind)
	local _, class = GT.Def(kind)
	if not class then return nil end

	local g = ents.Create(class)
	if not IsValid(g) then return nil end

	g.tifKind = kind
	return g
end

function GT.Arm(g, fuse, force)
	g.tifFuseAt = CurTime() + fuse
	g.tifForce = force
	g.tifDodgeable = GT.Dangerous(g.tifKind)

	local ph = g:GetPhysicsObject()
	if IsValid(ph) then
		ph:EnableDrag(false)
		ph:SetDamping(0, 1.5)
	end

	GT.Live[g] = true
end

local function detonate(g)
	GT.Live[g] = nil

	local f = g.tifForce
	if f and (g:GetPos() - f.door):Dot(f.inward) < GT.IN_ROOM then
		g:SetPos(f.pos + Vector(0, 0, 6))
	end

	local thrower = IsValid(g:GetOwner()) and g:GetOwner() or nil
	local ok, err = pcall(g.TIFDetonate, g, g:GetPos(), thrower)
	if not ok then
		TIF.Error("grenade ", g:GetClass(), " TIFDetonate: ", tostring(err))
	end

	SafeRemoveEntityDelayed(g, 0)
end

hook.Add("Tick", "tif_grenade_types", function()
	if not next(GT.Live) then return end

	local now = CurTime()
	for g in pairs(GT.Live) do
		if not IsValid(g) then
			GT.Live[g] = nil
		elseif now >= g.tifFuseAt then
			detonate(g)
		end
	end
end)
