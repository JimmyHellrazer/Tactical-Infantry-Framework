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

if CLIENT and CreateClientConVar then
	local cvFast = CreateClientConVar("tif_fast_bones", "1", true, false,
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

local cvNoBlankBg = CreateConVar("tif_no_blank_bodygroups", "1", bit.bor(FCVAR_ARCHIVE, FCVAR_REPLICATED),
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
