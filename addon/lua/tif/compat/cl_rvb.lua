local TIF = TIF
local RTROVE, RANIM = rtxlib.trove, rtxlib.anim
local SequenceId = RANIM.SequenceId

TIF.RVBCl = TIF.RVBCl or {}
local RC = TIF.RVBCl
RC.Bodies = RC.Bodies or {}
RC.KNEEL = { "cidle_all", "cidle_ar2", "cidle_smg1", "crouch_idle", "crouchidle", "idle_all_01", "idle" }

local function clear(body)
	local rec = RC.Bodies[body]
	if not rec then return end

	rec.trove:Clean()
	RC.Bodies[body] = nil
end

local function build(body, str)
	clear(body)
	local trove = RTROVE.New()
	local rec = { str = str, ents = {}, trove = trove }
	RC.Bodies[body] = rec

	for piece in string.gmatch(str or "", "[^;]+") do
		local model, seed = string.match(piece, "^(.-)#(%d+)$")
		model = model or piece
		seed = tonumber(seed) or 0

		if not (TIF.Modular and TIF.Modular.NeedsRetarget and TIF.Modular.NeedsRetarget(model)) then
			local e = trove:Model(model, RENDERGROUP_OPAQUE)
			if IsValid(e) then
				e:SetSkin(seed % math.max(1, e:SkinCount()))
				e:SetParent(body)
				e:AddEffects(EF_BONEMERGE)
				e:AddEffects(EF_BONEMERGE_FASTCULL)
				e:SetNoDraw(true)
				rec.ents[#rec.ents + 1] = e
			end
		end
	end

	return rec
end

function RC.DrawParts(gun, gunner)
	local body = gun.EmpPlayerSeq and gun.EmpProxy or gun.EmpBody
	if not IsValid(body) then return end

	local str = gunner:GetNW2String("tif_parts", "")
	local rec = RC.Bodies[body]

	if str == "" then
		if rec then clear(body) end
		return
	end

	if not rec or rec.str ~= str then
		rec = build(body, str)
	end

	rec.seen = RealTime()

	for _, e in ipairs(rec.ents) do
		if IsValid(e) then
			if e:GetParent() ~= body then
				e:SetParent(body)
				e:AddEffects(EF_BONEMERGE)
			end

			e:DrawModel()
		end
	end
end

local function wrap(gun)
	if not IsValid(gun) or gun.tifRVBDraw or not isfunction(gun.DrawGunner) then return end

	local orig = gun.DrawGunner
	gun.tifRVBDraw = true
	gun.DrawGunner = function(self, ...)
		local pg = self.GetEmpGunner and self:GetEmpGunner()
		local p = self.EmpProxy
		local keep
		if self.EmpPlayerSeq and IsValid(pg) and pg.TIFRVBGunner and IsValid(p) and not SequenceId(p, self.EmpPlayerSeq) then
			for _, seq in ipairs(RC.KNEEL) do
				if SequenceId(p, seq) then
					keep = self.EmpPlayerSeq
					self.EmpPlayerSeq = seq
					break
				end
			end
		end

		orig(self, ...)

		if keep then
			self.EmpPlayerSeq = keep
		end

		local g = self.GetEmpGunner and self:GetEmpGunner()
		if IsValid(g) and g.TIFRVBGunner then
			RC.DrawParts(self, g)
		end
	end
end

RC.Wrap = wrap

hook.Add("Think", "tif_rvb_cl", function()
	local now = RealTime()
	if now < (RC.nextScan or 0) then return end

	RC.nextScan = now + 0.5

	for _, p in ipairs(ents.FindByClass("tif_rvb_gunner")) do
		local gun = p:GetParent()
		if IsValid(gun) and gun.IsEmplacement then
			wrap(gun)
		end
	end

	for body, rec in pairs(RC.Bodies) do
		if not IsValid(body) or now - (rec.seen or 0) > 2 then
			clear(body)
		end
	end
end)
