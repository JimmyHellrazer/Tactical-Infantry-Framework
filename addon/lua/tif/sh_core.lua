local TIF = TIF

local COLOR_TAG = Color(120, 200, 255)
local COLOR_WARN = Color(255, 190, 80)
local COLOR_ERR = Color(255, 90, 90)

function TIF.Log(...)
	MsgC(COLOR_TAG, "[TIF] ", color_white, table.concat({ ... }, ""), "\n")
end

function TIF.Warn(...)
	MsgC(COLOR_TAG, "[TIF] ", COLOR_WARN, table.concat({ ... }, ""), "\n")
end

function TIF.Error(...)
	MsgC(COLOR_TAG, "[TIF] ", COLOR_ERR, table.concat({ ... }, ""), "\n")
end

TIF.ConVars = TIF.ConVars or {}

function TIF.ConVar(name, ...)
	TIF.ConVars[name] = { client = false }
	return CreateConVar(name, ...)
end

function TIF.ClientConVar(name, ...)
	TIF.ConVars[name] = { client = true }
	return CreateClientConVar(name, ...)
end

function TIF.CanUseDev(ply)
	if not IsValid(ply) then return true end
	if game.SinglePlayer() or ply:IsListenServerHost() then return true end

	return ply:IsSuperAdmin()
end

TIF.Damage = TIF.Damage or { Handlers = { pre = {}, scale = {}, react = {}, notify = {} } }

function TIF.Damage.Add(stage, name, fn)
	local list = TIF.Damage.Handlers[stage]
	for _, h in ipairs(list) do
		if h.name == name then
			h.fn = fn
			return
		end
	end

	list[#list + 1] = { name = name, fn = fn }
end

function TIF.Flat(v)
	local f = Vector(v.x, v.y, 0)
	f:Normalize()
	return f
end

function TIF.YawDir(yaw)
	local r = math.rad(yaw)
	return Vector(math.cos(r), math.sin(r), 0)
end

function TIF.Centroid(list)
	local c = Vector()
	for i = 1, #list do
		c:Add(list[i]:GetPos())
	end

	return c / math.max(1, #list)
end

function TIF.ShortOf(npc, target, keep)
	local pos = npc:GetPos()
	local ux, uy, _, len = rtxlib.math.Unit(pos.x - target.x, pos.y - target.y, 0)
	if len <= keep + 1 then return pos end

	return Vector(target.x + ux * keep, target.y + uy * keep, target.z)
end

function TIF.Numpad(npc, pos)
	if not pos then return 8 end

	local d = math.AngleDifference((pos - npc:GetPos()):Angle().y, npc:GetAngles().y)
	if math.abs(d) <= 45 then return 8 end
	if math.abs(d) >= 135 then return 2 end

	return d > 0 and 4 or 6
end

local lookInfo = {}

local function blank_set(submodels)
	local blank = {}
	for k, sm in pairs(submodels or {}) do
		if not isstring(sm) or sm == "" or string.lower(sm) == "blank" then
			blank[k] = true
		end
	end

	return blank
end

local function look_from_entity(info, e)
	info.skins = math.max(1, e:SkinCount())
	for i, bg in ipairs(e:GetBodyGroups() or {}) do
		info.groups[i] = { name = bg.name, num = bg.num, blank = blank_set(bg.submodels) }
	end
end

function TIF.ModelLook(model, ent)
	local key = string.lower(model or "")
	local info = lookInfo[key]
	if info then return info end

	info = { skins = 1, groups = {} }
	local mdl = rtxlib.mdl.Read(model)

	if istable(mdl) and istable(mdl.bodygroups) and isnumber(mdl.bodygroups.count) then
		info.skins = math.max(1, mdl.skins or 1)
		for i = 0, mdl.bodygroups.count - 1 do
			local bg = mdl.bodygroups[i]
			info.groups[i + 1] = bg and { name = bg.name, num = bg.num, blank = bg.blank } or { name = "", num = 1, blank = {} }
		end
	else
		local temp = not IsValid(ent) and SERVER and ents.Create("prop_dynamic")
		if temp then
			temp:SetModel(model)
		end

		local e = temp or ent
		if IsValid(e) then
			look_from_entity(info, e)
		end

		if IsValid(temp) then
			temp:Remove()
		end
	end

	lookInfo[key] = info
	return info
end

TIF.BUSY_FLAGS = {
	"tifDead", "tifDying", "tifVeh", "tifHeli", "tifBoard", "tifBoarding", "tifLeaving", "tifProne", "tifCov",
	"tifDowned", "tifSurrendered", "tifKnock", "tifMelee", "tifThrow", "tifBipod", "tifShield", "tifCQB",
	"tifLaunch", "tifMedic", "tifRVB", "tifRVBGo", "tifReact", "tifAct",
}

function TIF.BusyWith(npc, allow)
	local flags = TIF.BUSY_FLAGS
	for i = 1, #flags do
		local f = flags[i]
		if npc[f] and not (allow and allow[f]) then return f end
	end

	return nil
end

function TIF.IsFree(npc, allow)
	return TIF.BusyWith(npc, allow) == nil
end

local worldTr, worldSkip = {}

local function world_filter(x)
	return x ~= worldSkip and not (x:IsNPC() or x:IsNextBot() or x:IsPlayer())
end

function TIF.TraceWorld(a, b, skip, mask)
	worldSkip = skip
	worldTr.start, worldTr.endpos, worldTr.mask, worldTr.filter = a, b, mask, world_filter
	return util.TraceLine(worldTr)
end

function TIF.RequireDev(ply, what)
	if TIF.CanUseDev(ply) then return true end

	ply:ChatPrint("[TIF] " .. what .. " is for superadmins only")
	return false
end

local Report = {}
Report.__index = Report

function TIF.NewReport(name, title)
	local r = setmetatable({ name = name, lines = {}, fails = 0, warns = 0 }, Report)
	r:Line("# ", title or name)
	r:Line("TIF ", TIF.Version, " | map ", game.GetMap(), " | ", os.date("%Y-%m-%d %H:%M:%S"),
		" | ", SERVER and "server" or "client")
	r:Line("")
	return r
end

function Report:Line(...)
	self.lines[#self.lines + 1] = table.concat({ ... }, "")
end

function Report:Section(title)
	self:Line("")
	self:Line("## ", title)
end

function Report:Pass(label, detail)
	self:Line("[PASS] ", label, detail and ("  -- " .. detail) or "")
end

function Report:Fail(label, detail)
	self.fails = self.fails + 1
	self:Line("[FAIL] ", label, detail and ("  -- " .. detail) or "")
end

function Report:Warn(label, detail)
	self.warns = self.warns + 1
	self:Line("[WARN] ", label, detail and ("  -- " .. detail) or "")
end

function Report:Info(label, detail)
	self:Line("[INFO] ", label, detail and ("  -- " .. detail) or "")
end

function Report:Check(ok, label, detail)
	if ok then
		self:Pass(label, detail)
	else
		self:Fail(label, detail)
	end

	return ok
end

function Report:Save()
	self:Line("")
	self:Line("Summary: ", self.fails, " fail(s), ", self.warns, " warning(s)")
	local text = table.concat(self.lines, "\n") .. "\n"
	file.CreateDir("tif")
	file.CreateDir("tif/reports")
	local fname = (CLIENT and "cl_" or "") .. self.name .. ".txt"
	file.Write("tif/reports/" .. fname, text)

	for _, l in ipairs(self.lines) do
		if string.sub(l, 1, 6) == "[FAIL]" then
			TIF.Error(l)
		elseif string.sub(l, 1, 6) == "[WARN]" then
			TIF.Warn(l)
		else
			MsgN(l)
		end
	end

	TIF.Log("Report written to garrysmod/data/tif/reports/", fname)
	return fname
end

function TIF.Fmt(n, dec)
	return string.format("%." .. (dec or 2) .. "f", n or 0)
end

local ENTITY = FindMetaTable and FindMetaTable("Entity")
local CopyBoneMatrix = ENTITY and ENTITY.CopyBoneMatrix
local CopyBone = rtxlib and rtxlib.bone and rtxlib.bone.Copy

TIF.FAST_BONE_COPY = false

if CLIENT then
	local cvFast = TIF.ClientConVar("tif_fast_bones", "1", true, false,
		"Read soldier bones into reused matrices instead of new ones (less garbage, 0/1)", 0, 1)
	TIF.FAST_BONE_COPY = cvFast:GetBool()
	cvars.AddChangeCallback("tif_fast_bones", function(_, _, new)
		TIF.FAST_BONE_COPY = tonumber(new) == 1
	end, "tif_fast_bones")
end

function TIF.CopyBone(ent, bone, out)
	if not bone then return nil end

	if CopyBoneMatrix and TIF.FAST_BONE_COPY and CopyBone then
		local m = CopyBone(ent, bone, out)
		if not m then
			if TIF.Prof then
				TIF.Prof.Count("cl_bone_rejects")
			end

			return nil
		end

		return m
	end

	return ent:GetBoneMatrix(bone)
end

local cvNoBlankBg = TIF.ConVar("tif_no_blank_bodygroups", "1", bit.bor(FCVAR_ARCHIVE, FCVAR_REPLICATED),
	"Avoid blank/empty bodygroups when randomizing NPC appearances (reads .mdl files, 1/0)", 0, 1)

function TIF.NoBlankBodygroups()
	return cvNoBlankBg:GetBool()
end

function TIF.SpotInFront(ply, dist)
	local start = ply:EyePos()
	local fwd = ply:GetAimVector()
	fwd.z = 0
	fwd:Normalize()
	local tr = util.TraceLine({ start = start, endpos = start + fwd * (dist or 200), filter = ply, mask = MASK_SOLID })
	local p = tr.HitPos - fwd * 32
	local down = util.TraceLine({ start = p + Vector(0, 0, 16), endpos = p - Vector(0, 0, 256), mask = MASK_SOLID })
	return down.HitPos, Angle(0, fwd:Angle().y, 0)
end

function TIF.Bonemerge(child, parent)
	child:SetParent(nil)
	child:SetParent(parent)
	child:RemoveEffects(EF_BONEMERGE)
	child:AddEffects(EF_BONEMERGE)
	child:AddEffects(EF_BONEMERGE_FASTCULL)
	child:SetLocalPos(vector_origin)
	child:SetLocalAngles(angle_zero)
end
