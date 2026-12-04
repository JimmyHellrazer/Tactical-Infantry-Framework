local TIF = TIF
TIF.Modular = TIF.Modular or {}
local M = TIF.Modular

M.Retarget = M.Retarget or {}

if M.ForearmPalm == nil then
	M.ForearmPalm = false
end

function M.NeedsRetarget(model)
	return isstring(model) and M.Retarget[string.lower(model)] == true
end

do
	local PMS = TIF.Rig and TIF.Rig.PMS

	if PMS and istable(PMS.Required) then
		for i = #PMS.Required, 1, -1 do
			if PMS.Required[i] == "valvebiped.bip01_spine" then
				table.remove(PMS.Required, i)
			end
		end
	end
end

local function prep_follower(sk)
	local PMS = TIF.Rig.PMS
	if not sk or sk.tifAllBones then return sk end

	sk.tifAllBones = true

	for i = 0, sk.n - 1 do
		sk.weighted[i] = true

		sk.proc[i] = 99
	end

	return sk
end

do
	local PMS = TIF.Rig and TIF.Rig.PMS

	if PMS and PMS.MapFor and not PMS.tifAllBonesWrapped then
		PMS.tifAllBonesWrapped = true
		local mapFor = PMS.MapFor
		PMS.MapFor = function(leader, follower)
			if not (M.NeedsRetarget(follower) and PMS.Skeleton) then
				return mapFor(leader, follower)
			end

			prep_follower(PMS.Skeleton(follower))

			local palm, saved = PMS.Palm, {}
			if M.ForearmPalm == false and palm then
				for _, s in ipairs({ "l", "r" }) do
					local k = "valvebiped.bip01_" .. s .. "_forearm"
					saved[k], palm[k] = palm[k], nil
				end
			end

			local aim, savedAim = PMS.Aim, {}
			if aim then
				for _, s in ipairs({ "l", "r" }) do
					local pre = "valvebiped.bip01_" .. s .. "_"
					for bone, child in pairs({ upperarm = "forearm", forearm = "hand" }) do
						savedAim[pre .. bone] = { aim[pre .. bone] }
						aim[pre .. bone] = pre .. child
					end
				end
			end

			local map = mapFor(leader, follower)
			for k, v in pairs(saved) do
				palm[k] = v
			end

			for k, v in pairs(savedAim) do
				aim[k] = v[1]
			end

			return map
		end
	end
end

local physNames, corpseMaps = {}, {}
local function phys_bones(model)
	local key = string.lower(model)
	if physNames[key] ~= nil then return physNames[key] or nil end

	local text = file.Read(string.gsub(key, "%.mdl$", ".phy"), "GAME")
	local set = {}

	for name in string.gmatch(text or "", '"name"%s*"([^"]+)"') do
		set[string.lower(name)] = true
	end

	if next(set) == nil then
		physNames[key] = false
		return nil
	end

	set["valvebiped.bip01_head1"], set["valvebiped.bip01_neck1"] = true, true
	physNames[key] = set
	return set
end

function M.CorpseMap(leaderModel, model)
	local key = string.lower(leaderModel) .. "|" .. string.lower(model)
	if corpseMaps[key] ~= nil then return corpseMaps[key] or nil end

	local PMS = TIF.Rig and TIF.Rig.PMS
	local trusted = phys_bones(leaderModel)
	local lsk, fsk = PMS and PMS.Skeleton(leaderModel), PMS and prep_follower(PMS.Skeleton(model))

	if not (trusted and lsk and fsk) then
		corpseMaps[key] = false
		return nil
	end

	local only = setmetatable({}, { __index = lsk })
	only.index = {}

	for name, i in pairs(lsk.index) do
		if trusted[name] then
			only.index[name] = i
		end
	end

	local ok, map = pcall(PMS.BuildMap, only, fsk, 1)
	map = ok and map or nil

	if map then
		for _, m in ipairs(map.MAN) do
			m.angle, m.vector = Angle(m.ang[1], m.ang[2], m.ang[3]), Vector(m.pos[1], m.pos[2], m.pos[3])
		end
	end

	corpseMaps[key] = map or false
	return map
end

function M.Prepare(def)
	local mod = def and def.modular
	if not istable(mod) or not istable(mod.slots) then return def end

	mod.main = mod.main or "body"

	if not istable(def.models) or #def.models == 0 then
		def.models = table.Copy(mod.slots[mod.main] or {})
	end

	if mod.retarget then
		for _, list in pairs(mod.slots) do
			for _, m in ipairs(list) do
				M.Retarget[string.lower(m)] = true
			end
		end
	end

	return def
end

local function combos_of(mod)
	if mod.tifCombos ~= nil then return mod.tifCombos or nil end

	if not istable(mod.combos) or #mod.combos == 0 then
		mod.tifCombos = false
		return nil
	end

	local seen, out = {}, {}
	for _, c in ipairs(mod.combos) do
		local keys = {}
		for k in pairs(c) do
			if k ~= "arch" then
				keys[#keys + 1] = k
			end
		end

		table.sort(keys)
		local arch = istable(c.arch) and c.arch or nil
		local archKey = arch and table.concat(arch, "+") or ""
		local function walk(i, cur)
			if i > #keys then
				local id = {}
				for _, k in ipairs(keys) do
					id[#id + 1] = k .. "=" .. cur[k]
				end

				id = archKey .. ":" .. table.concat(id, ",")

				if not seen[id] then
					seen[id] = true
					local e = table.Copy(cur)

					if arch then
						e.tifArch = {}

						for _, a in ipairs(arch) do
							e.tifArch[a] = true
						end
					end

					out[#out + 1] = e
				end

				return
			end

			for _, v in ipairs(c[keys[i]]) do
				cur[keys[i]] = v
				walk(i + 1, cur)
			end

			cur[keys[i]] = nil
		end

		walk(1, {})
	end

	mod.tifCombos = out
	return out
end

if SERVER then
	local precached = {}

	function M.Pick(def, archId)
		local mod = def and def.modular
		if not istable(mod) or not istable(mod.slots) then return nil end

		local main = mod.main or "body"
		if not precached[mod] then
			precached[mod] = true

			for _, list in pairs(mod.slots) do
				for _, m in ipairs(list) do
					util.PrecacheModel(m)
				end
			end
		end

		local pick = {}
		local list = combos_of(mod)

		if list and #list > 0 then
			local fit, free = {}, {}
			for _, e in ipairs(list) do
				if e.tifArch then
					if archId and e.tifArch[archId] then
						fit[#fit + 1] = e
					end
				else
					free[#free + 1] = e
				end
			end

			local use = #fit > 0 and fit or (#free > 0 and free or list)
			local combo = (TIF.VarietyPick and TIF.VarietyPick(def.id, "combo", use)) or use[math.random(#use)]

			for k, v in pairs(combo) do
				if k ~= "tifArch" then
					pick[k] = v
				end
			end
		end

		local chance = istable(mod.chance) and mod.chance or {}
		local slots = {}

		for slot in pairs(mod.slots) do
			slots[#slots + 1] = slot
		end

		table.sort(slots)
		local model, parts = nil, {}

		for _, slot in ipairs(slots) do
			local l = mod.slots[slot]
			if #l > 0 then
				local i = pick[slot]
				if not i then
					local idx = {}
					for x = 1, #l do
						idx[x] = x
					end

					i = (TIF.VarietyPick and TIF.VarietyPick(def.id, "slot#" .. slot, idx)) or math.random(#l)
				end

				local worn = slot == main or pick[slot] ~= nil or math.random() < (chance[slot] or 1)
				local m = i > 0 and l[i] or nil

				if m and worn then
					local seed = mod.skins == false and 0 or math.random(0, 9999)
					if slot == main then
						model = m
					else
						parts[#parts + 1] = m .. "#" .. seed
					end
				end
			end
		end

		if not model then return nil end

		return model, table.concat(parts, ";")
	end
end

if CLIENT then
	M.TwistShares = M.TwistShares or { forearm = 0.3, wrist = 0.8, shoulder = 0.78 }

	local RMATH, REASE, RQUAT, RBONE, RANIM = rtxlib.math, rtxlib.ease, rtxlib.quat, rtxlib.bone, rtxlib.anim
	local Unit, DampFactor = RMATH.Unit, REASE.DampFactor
	local QuatAxisAngle, QuatFromBasis, QuatSwingTwist, QuatFromTo, QuatToRotation =
		RQUAT.AxisAngle, RQUAT.FromBasis, RQUAT.SwingTwist, RQUAT.FromTo, RQUAT.ToRotation
	local BoneId, SequenceId = RBONE.Id, RANIM.SequenceId
	local SET_MAT = Matrix()

	local function mul(a, b)
		return {
			a[1] * b[1] + a[2] * b[4] + a[3] * b[7], a[1] * b[2] + a[2] * b[5] + a[3] * b[8], a[1] * b[3] + a[2] * b[6] + a[3] * b[9],
			a[4] * b[1] + a[5] * b[4] + a[6] * b[7], a[4] * b[2] + a[5] * b[5] + a[6] * b[8], a[4] * b[3] + a[5] * b[6] + a[6] * b[9],
			a[7] * b[1] + a[8] * b[4] + a[9] * b[7], a[7] * b[2] + a[8] * b[5] + a[9] * b[8], a[7] * b[3] + a[8] * b[6] + a[9] * b[9] }
	end

	local function tr(a)
		return { a[1], a[4], a[7], a[2], a[5], a[8], a[3], a[6], a[9] }
	end

	local function twist(d, a)
		local qx, qy, qz, qw = QuatFromBasis(d[1], d[2], d[3], d[4], d[5], d[6], d[7], d[8], d[9])
		local _, _, _, _, tx, ty, tz, tw = QuatSwingTwist(qx, qy, qz, qw, a[1], a[2], a[3])
		return 2 * math.atan2(tx * a[1] + ty * a[2] + tz * a[3], tw)
	end

	local function unit(v)
		local x, y, z, len = Unit(v[1], v[2], v[3])
		return len > 0 and { x, y, z } or { 1, 0, 0 }
	end

	local function rows_into(m, R)
		local r1, r2, r3, tx, r4, r5, r6, ty, r7, r8, r9, tz = m:Unpack()
		R[1], R[2], R[3], R[4], R[5], R[6], R[7], R[8], R[9] = r1, r2, r3, r4, r5, r6, r7, r8, r9
		return tx, ty, tz
	end

	local function mul_into(out, a, b)
		local a1, a2, a3, a4, a5, a6, a7, a8, a9 = a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8], a[9]
		local b1, b2, b3, b4, b5, b6, b7, b8, b9 = b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8], b[9]
		out[1], out[2], out[3] = a1 * b1 + a2 * b4 + a3 * b7, a1 * b2 + a2 * b5 + a3 * b8, a1 * b3 + a2 * b6 + a3 * b9
		out[4], out[5], out[6] = a4 * b1 + a5 * b4 + a6 * b7, a4 * b2 + a5 * b5 + a6 * b8, a4 * b3 + a5 * b6 + a6 * b9
		out[7], out[8], out[9] = a7 * b1 + a8 * b4 + a9 * b7, a7 * b2 + a8 * b5 + a9 * b8, a7 * b3 + a8 * b6 + a9 * b9
		return out
	end

	local function tr_into(out, a)
		out[1], out[2], out[3], out[4], out[5], out[6], out[7], out[8], out[9] = a[1], a[4], a[7], a[2], a[5], a[8], a[3], a[6], a[9]
		return out
	end

	local function axis_rot_into(out, a, ang)
		out[1], out[2], out[3], out[4], out[5], out[6], out[7], out[8], out[9] = QuatToRotation(QuatAxisAngle(a[1], a[2], a[3], ang))
		return out
	end

	local function unit_into(out, x, y, z)
		local ux, uy, uz, len = Unit(x, y, z)
		if len > 0 then
			out[1], out[2], out[3] = ux, uy, uz
		else
			out[1], out[2], out[3] = 1, 0, 0
		end

		return out
	end

	local function set_at(ent, i, R, px, py, pz)
		SET_MAT:SetUnpacked(R[1], R[2], R[3], px, R[4], R[5], R[6], py, R[7], R[8], R[9], pz, 0, 0, 0, 1)
		ent:SetBoneMatrix(i, SET_MAT)
	end

	local function arm_rest(a)
		local R, k = a.uRest, a.uAxis
		a.hRestT, a.uRestT = tr(a.hRest), tr(R)
		a.uTwist = unit({ R[1] * k[1] + R[2] * k[2] + R[3] * k[3], R[4] * k[1] + R[5] * k[2] + R[6] * k[3],
			R[7] * k[1] + R[8] * k[2] + R[9] * k[3] })
		return a
	end

	local twistData = {}
	local function twist_data(model)
		local key = string.lower(model)
		if twistData[key] ~= nil then return twistData[key] or nil end

		local PMS = TIF.Rig and TIF.Rig.PMS
		local sk = PMS and PMS.Skeleton(model)
		local out = {}

		for _, side in ipairs({ "l", "r" }) do
			local function ix(n)
				return sk and sk.index["valvebiped.bip01_" .. side .. "_" .. n]
			end

			local c, u, f, h, w, s = ix("clavicle"), ix("upperarm"), ix("forearm"), ix("hand"), ix("wrist"), ix("shoulder")
			if c and u and f and h then
				local function rel(a, b)
					return mul(tr(sk.R[a]), sk.R[b])
				end

				local function loc(a, b)
					local d = { sk.t[b][1] - sk.t[a][1], sk.t[b][2] - sk.t[a][2], sk.t[b][3] - sk.t[a][3] }
					local R = tr(sk.R[a])
					return Vector(R[1] * d[1] + R[2] * d[2] + R[3] * d[3], R[4] * d[1] + R[5] * d[2] + R[6] * d[3], R[7] * d[1] + R[8] * d[2] + R[9] * d[3])
				end

				local fl = loc(f, h)
				local ul = loc(u, f)

				local carry = {}
				for i = 0, sk.n - 1 do
					local p, skip = sk.parent[i], i == h or i == w
					local under = false

					while p and p >= 0 and not skip do
						if p == h then
							skip = true
							break
						end

						if p == f then
							under = true
							break
						end

						p = sk.parent[p]
					end

					if under and not skip then
						carry[#carry + 1] = i
					end
				end

				local carryU = {}
				for i = 0, sk.n - 1 do
					local p, skip = sk.parent[i], i == f or i == s
					local under = false

					while p and p >= 0 and not skip do
						if p == f then
							skip = true
							break
						end

						if p == u then
							under = true
							break
						end

						p = sk.parent[p]
					end

					if under and not skip then
						carryU[#carryU + 1] = i
					end
				end

				local fr = loc(u, h)
				local fd = unit({ fr.x - ul.x, fr.y - ul.y, fr.z - ul.z })
				local ua = unit({ ul.x, ul.y, ul.z })
				local hU = unit({ ua[2] * fd[3] - ua[3] * fd[2], ua[3] * fd[1] - ua[1] * fd[3], ua[1] * fd[2] - ua[2] * fd[1] })
				local Ruf = rel(u, f)
				local hF = { Ruf[1] * hU[1] + Ruf[4] * hU[2] + Ruf[7] * hU[3], Ruf[2] * hU[1] + Ruf[5] * hU[2] + Ruf[8] * hU[3],
					Ruf[3] * hU[1] + Ruf[6] * hU[2] + Ruf[9] * hU[3] }
				out[#out + 1] = arm_rest({
					carry = carry, carryU = carryU, hU = hU, hF = hF,
					c = c, u = u, f = f, h = h, w = w, s = s,
					fAxis = unit({ fl.x, fl.y, fl.z }), uAxis = unit({ ul.x, ul.y, ul.z }),
					hRest = rel(f, h), uRest = rel(c, u),
					wRest = w and rel(f, w), wPos = w and loc(f, w),
					sRest = s and rel(u, s), sPos = s and loc(u, s),
				})
			end
		end

		twistData[key] = #out > 0 and out or false
		return twistData[key] or nil
	end

	local function app(R, v)
		return { R[1] * v[1] + R[2] * v[2] + R[3] * v[3], R[4] * v[1] + R[5] * v[2] + R[6] * v[3], R[7] * v[1] + R[8] * v[2] + R[9] * v[3] }
	end

	local function dot(a, b)
		return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
	end

	local function app_into(out, R, v)
		local x, y, z = v[1], v[2], v[3]
		out[1], out[2], out[3] = R[1] * x + R[2] * y + R[3] * z, R[4] * x + R[5] * y + R[6] * z, R[7] * x + R[8] * y + R[9] * z
		return out
	end

	local function angle_about(a, b, k)
		local pa, pb = dot(a, k), dot(b, k)
		local ax, ay, az = a[1] - k[1] * pa, a[2] - k[2] * pa, a[3] - k[3] * pa
		local bx, by, bz = b[1] - k[1] * pb, b[2] - k[2] * pb, b[3] - k[3] * pb
		local cx, cy, cz = ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
		return math.atan2(k[1] * cx + k[2] * cy + k[3] * cz, ax * bx + ay * by + az * bz)
	end

	local MOD_M, MOD_MC, MOD_MU, MOD_MF, MOD_MH = Matrix(), Matrix(), Matrix(), Matrix(), Matrix()
	local CopyBone = TIF.CopyBone or RBONE.Copy

	local function turn_bones(ent, list, D, ox, oy, oz)
		local d1, d2, d3, d4, d5, d6, d7, d8, d9 = D[1], D[2], D[3], D[4], D[5], D[6], D[7], D[8], D[9]
		for idx = 1, #list do
			local i = list[idx]
			local m = CopyBone(ent, i, MOD_M)

			if m then
				local r1, r2, r3, px, r4, r5, r6, py, r7, r8, r9, pz = m:Unpack()
				local dx, dy, dz = px - ox, py - oy, pz - oz
				SET_MAT:SetUnpacked(
					d1 * r1 + d2 * r4 + d3 * r7, d1 * r2 + d2 * r5 + d3 * r8, d1 * r3 + d2 * r6 + d3 * r9, ox + d1 * dx + d2 * dy + d3 * dz,
					d4 * r1 + d5 * r4 + d6 * r7, d4 * r2 + d5 * r5 + d6 * r8, d4 * r3 + d5 * r6 + d6 * r9, oy + d4 * dx + d5 * dy + d6 * dz,
					d7 * r1 + d8 * r4 + d9 * r7, d7 * r2 + d8 * r5 + d9 * r8, d7 * r3 + d8 * r6 + d9 * r9, oz + d7 * dx + d8 * dy + d9 * dz,
					0, 0, 0, 1)
				ent:SetBoneMatrix(i, SET_MAT)
			end
		end
	end

	local sC, sU, sF, sH = {}, {}, {}, {}
	local sDU, sDF, sNB, sHU, sHF = {}, {}, {}, {}, {}
	local sR1, sR2, sR3, sR4 = {}, {}, {}, {}

	local function twist_upper(ent, a, wgt, pux, puy, puz)
		sNB[1], sNB[2], sNB[3] = sNB[1] / wgt.sb, sNB[2] / wgt.sb, sNB[3] / wgt.sb
		app_into(sHU, sU, a.hU)
		axis_rot_into(sR1, sDU, angle_about(sHU, sNB, sDU) * wgt.w)
		mul_into(sU, sR1, sU)
		set_at(ent, a.u, sU, pux, puy, puz)
		turn_bones(ent, a.carryU, sR1, pux, puy, puz)
	end

	local function twist_extras(ent, a, th, pfx, pfy, pfz, pux, puy, puz)
		local sh = M.TwistShares
		if a.w then
			mul_into(sR4, sR2, axis_rot_into(sR4, a.fAxis, th * (sh.wrist or 0)))
			mul_into(sR4, sR4, a.wRest)
			local o = a.wPos
			set_at(ent, a.w, sR4, pfx + sR2[1] * o.x + sR2[2] * o.y + sR2[3] * o.z,
				pfy + sR2[4] * o.x + sR2[5] * o.y + sR2[6] * o.z, pfz + sR2[7] * o.x + sR2[8] * o.y + sR2[9] * o.z)
		end

		if a.s then
			mul_into(sR4, tr_into(sR4, sC), sU)
			mul_into(sR4, sR4, a.uRestT)
			local tu = twist(sR4, a.uTwist)
			mul_into(sR3, sU, axis_rot_into(sR3, a.uAxis, -tu * (sh.shoulder or 0)))
			mul_into(sR3, sR3, a.sRest)
			local o = a.sPos
			set_at(ent, a.s, sR3, pux + sU[1] * o.x + sU[2] * o.y + sU[3] * o.z,
				puy + sU[4] * o.x + sU[5] * o.y + sU[6] * o.z, puz + sU[7] * o.x + sU[8] * o.y + sU[9] * o.z)
		end
	end

	local WGT = { w = 0, sb = 1 }

	local function twist_arm(ent, a, mc, mu, mf, mh)
		rows_into(mc, sC)
		local pux, puy, puz = rows_into(mu, sU)
		local pfx, pfy, pfz = rows_into(mf, sF)
		local phx, phy, phz = rows_into(mh, sH)
		unit_into(sDU, pfx - pux, pfy - puy, pfz - puz)
		unit_into(sDF, phx - pfx, phy - pfy, phz - pfz)
		sNB[1], sNB[2], sNB[3] = sDU[2] * sDF[3] - sDU[3] * sDF[2], sDU[3] * sDF[1] - sDU[1] * sDF[3], sDU[1] * sDF[2] - sDU[2] * sDF[1]
		local sb = math.sqrt(dot(sNB, sNB))
		local wgt = math.Clamp((math.deg(math.atan2(sb, dot(sDU, sDF))) - 4) / 12, 0, 1)

		if wgt > 0 then
			WGT.w, WGT.sb = wgt, sb
			twist_upper(ent, a, WGT, pux, puy, puz)
		end

		app_into(sHF, sF, a.hF)
		app_into(sHU, sU, a.hU)
		axis_rot_into(sR1, sDF, angle_about(sHF, sHU, sDF))
		mul_into(sR2, sR1, sF)
		mul_into(sR3, tr_into(sR3, sR2), sH)
		mul_into(sR3, sR3, a.hRestT)
		local th = twist(sR3, a.fAxis)
		mul_into(sR3, sR2, axis_rot_into(sR3, a.fAxis, th * (M.TwistShares.forearm or 0)))
		set_at(ent, a.f, sR3, pfx, pfy, pfz)
		mul_into(sR4, sR3, tr_into(sR4, sF))
		turn_bones(ent, a.carry, sR4, pfx, pfy, pfz)
		ent:SetBoneMatrix(a.h, mh)
		twist_extras(ent, a, th, pfx, pfy, pfz, pux, puy, puz)
	end

	function M.ArmTwist(ent)
		local data = twist_data(ent:GetModel() or "")
		if not data then return end

		for ai = 1, #data do
			local a = data[ai]
			local mc = CopyBone(ent, a.c, MOD_MC)
			local mu = CopyBone(ent, a.u, MOD_MU)
			local mf = CopyBone(ent, a.f, MOD_MF)
			local mh = CopyBone(ent, a.h, MOD_MH)

			if mc and mu and mf and mh then
				twist_arm(ent, a, mc, mu, mf, mh)
			end
		end
	end

	M.SwaySettings = M.SwaySettings or { gravity = 386, stiffness = 120, drag = 6, limit = 70, dist = 800, on = true }
	M.SwayModels = M.SwayModels or {}

	if CreateClientConVar then
		local function cv(name, key, def)
			local c = CreateClientConVar(name, tostring(def), true, false)
			local function apply()
				M.SwaySettings[key] = key == "on" and c:GetBool() or c:GetFloat()
			end

			apply()
			cvars.AddChangeCallback(name, apply, "tif_sway")
		end

		cv("tif_sway", "on", 1)
		cv("tif_sway_gravity", "gravity", 386)
		cv("tif_sway_stiffness", "stiffness", 120)
		cv("tif_sway_drag", "drag", 6)
		cv("tif_sway_limit", "limit", 70)
		cv("tif_sway_dist", "dist", 800)
	end

	local function swing_rot_into(out, ax, ay, az, bx, by, bz)
		local qx, qy, qz, qw = QuatFromTo(ax, ay, az, bx, by, bz)
		if qx * qx + qy * qy + qz * qz < 1e-12 then return nil end

		out[1], out[2], out[3], out[4], out[5], out[6], out[7], out[8], out[9] = QuatToRotation(qx, qy, qz, qw)
		return out
	end

	local swayMeta = setmetatable({}, { __mode = "k" })
	local SW_R, SW_D, SW_M = {}, {}, {}

	local function sway_settings(model, S)
		local over = M.SwayModels[string.lower(model)]
		if not istable(over) then return S end

		if not swayMeta[over] then
			swayMeta[over] = true
			setmetatable(over, { __index = M.SwaySettings })
		end

		return over
	end

	local function sway_near(ent, bone, dist)
		local m0 = CopyBone(ent, bone, MOD_M)
		if not m0 then return false end

		local _, _, _, x0, _, _, _, y0, _, _, _, z0 = m0:Unpack()
		local eye = EyePos()
		return (eye.x - x0) ^ 2 + (eye.y - y0) ^ 2 + (eye.z - z0) ^ 2 <= dist * dist
	end

	local swayData = {}
	local function sway_data(model)
		local key = string.lower(model)
		if swayData[key] ~= nil then return swayData[key] or nil end

		local PMS = TIF.Rig and TIF.Rig.PMS
		local sk = PMS and PMS.Skeleton(model)
		local out = {}

		if sk and M.SwayModels[key] ~= false then
			local kids = {}
			for i = 0, sk.n - 1 do
				local p = sk.parent[i]
				if p and p >= 0 then
					kids[p] = kids[p] or {}
					kids[p][#kids[p] + 1] = i
				end
			end

			local function cosmetic(i)
				return string.find(sk.name[i] or "", "j_cosmetic", 1, true) ~= nil
			end

			for i = 0, sk.n - 1 do
				if cosmetic(i) then
					local c
					for _, k in ipairs(kids[i] or {}) do
						if cosmetic(k) then
							c = k
							break
						end
					end

					if c then
						local d = { sk.t[c][1] - sk.t[i][1], sk.t[c][2] - sk.t[i][2], sk.t[c][3] - sk.t[i][3] }
						local len = math.sqrt(dot(d, d))

						local a = sk.parent[i]
						while a and a >= 0 and cosmetic(a) do
							a = sk.parent[a]
						end

						local an = a and a >= 0 and string.lower(sk.name[a] or "") or ""
						local cloth = an == "valvebiped.bip01_head1" or an == "valvebiped.bip01_neck1"

						if len > 0.3 and len <= 6 and (cloth or d[3] < -0.6 * len) then
							local R = tr(sk.R[i])
							local desc, stack = {}, { i }

							while #stack > 0 do
								local j = table.remove(stack)
								for _, k in ipairs(kids[j] or {}) do
									desc[#desc + 1] = k
									stack[#stack + 1] = k
								end
							end

							out[#out + 1] = { b = i, off = app(R, d), len = len, desc = desc,
								stiff = cloth and 4 or 1, limit = cloth and 0.5 or 1 }
						end
					end
				end
			end
		end

		table.sort(out, function(a, b) return a.b < b.b end)
		swayData[key] = #out > 0 and out or false
		return swayData[key] or nil
	end

	M.SwayChains = sway_data

	function M.Sway(ent)
		local S = M.SwaySettings
		if not S.on then return end

		local model = ent:GetModel() or ""
		local data = sway_data(model)
		if not data then return end

		S = sway_settings(model, S)

		local st = ent.tifSway
		if not sway_near(ent, data[1].b, S.dist) then
			ent.tifSway = nil
			return
		end

		local now, frame = RealTime(), FrameNumber()
		local step = true

		if st and st.frame == frame then
			step = false
		end

		local dt = st and (now - st.t) or 0
		local reset = not st or dt > 0.25 or dt < 0

		if reset then
			st = { p = {}, v = {}, o = {} }
			ent.tifSway = st
		end

		if step then
			st.frame, st.t = frame, now
		end

		local n = step and not reset and math.min(4, math.max(1, math.ceil(dt * 90))) or 0
		local h = n > 0 and dt / n or 0
		local K, drag, g = S.stiffness, S.drag, S.gravity
		local cosLim = math.cos(math.rad(S.limit))

		for k = 1, #data do
			local c = data[k]
			local kStiff, cosLim = K * c.stiff, math.cos(math.rad(S.limit * c.limit))
			local m = CopyBone(ent, c.b, MOD_M)

			if m then
				local R = SW_R
				local ox, oy, oz = rows_into(m, R)
				local coff = c.off
				local offX = R[1] * coff[1] + R[2] * coff[2] + R[3] * coff[3]
				local offY = R[4] * coff[1] + R[5] * coff[2] + R[6] * coff[3]
				local offZ = R[7] * coff[1] + R[8] * coff[2] + R[9] * coff[3]
				local tx, ty, tz = offX / c.len, offY / c.len, offZ / c.len
				local gx, gy, gz = ox + offX, oy + offY, oz + offZ
				local p, v, po = st.p[k], st.v[k], st.o[k]

				if not p or (p[1] - gx) ^ 2 + (p[2] - gy) ^ 2 + (p[3] - gz) ^ 2 > 400 then
					p, v, po = { gx, gy, gz }, { 0, 0, 0 }, { ox, oy, oz }
				end

				local vax, vay, vaz = 0, 0, 0
				if n > 0 and po then
					vax, vay, vaz = (ox - po[1]) / dt, (oy - po[2]) / dt, (oz - po[3]) / dt
					if vax * vax + vay * vay + vaz * vaz > 1000000 then
						vax, vay, vaz = 0, 0, 0
					end
				end

				local px, py, pz = p[1], p[2], p[3]
				local vx, vy, vz = v[1], v[2], v[3]
				local sinLim = math.sqrt(math.max(0, 1 - cosLim * cosLim))
				local damp = 1 - DampFactor(drag, h)

				for _ = 1, n do
					vx = vax + (vx + (gx - px) * kStiff * h - vax) * damp
					vy = vay + (vy + (gy - py) * kStiff * h - vay) * damp
					vz = vaz + (vz + ((gz - pz) * kStiff - g) * h - vaz) * damp
					px, py, pz = px + vx * h, py + vy * h, pz + vz * h

					local dx, dy, dz, len = Unit(px - ox, py - oy, pz - oz)
					if len == 0 then dx, dy, dz = tx, ty, tz end

					local cd = dx * tx + dy * ty + dz * tz
					if cd < cosLim then
						local ux, uy, uz, pl = Unit(dx - tx * cd, dy - ty * cd, dz - tz * cd)
						if pl > 0 then
							dx, dy, dz = tx * cosLim + ux * sinLim, ty * cosLim + uy * sinLim, tz * cosLim + uz * sinLim
						else
							dx, dy, dz = tx, ty, tz
						end
						vx, vy, vz = vx * 0.5, vy * 0.5, vz * 0.5
					end

					local vr = vx * dx + vy * dy + vz * dz
					vx, vy, vz = vx - dx * vr, vy - dy * vr, vz - dz * vr
					px, py, pz = ox + dx * c.len, oy + dy * c.len, oz + dz * c.len
				end

				p[1], p[2], p[3] = px, py, pz
				v[1], v[2], v[3] = vx, vy, vz
				st.p[k], st.v[k] = p, v

				if step then
					po[1], po[2], po[3] = ox, oy, oz
					st.o[k] = po
				end

				local ux, uy, uz, ulen = Unit(px - ox, py - oy, pz - oz)
				local D = ulen > 0 and swing_rot_into(SW_D, tx, ty, tz, ux, uy, uz) or nil

				if D then
					set_at(ent, c.b, mul_into(SW_M, D, R), ox, oy, oz)
					turn_bones(ent, c.desc, D, ox, oy, oz)
				end
			end
		end
	end

	local function arm_twist_cb(fe)
		M.ArmTwist(fe)
		M.Sway(fe)

		if M.CheckMerge then
			M.CheckMerge(fe)
		end
	end

	local EYE_R, EYE_W, EYE_T = {}, {}, Vector()
	local cvEyes = CreateClientConVar("tif_eyes", "1", true, false, "Modular faction heads: eyes look where the head points")
	local eyeData = {}
	local function eye_data(model)
		local key = string.lower(model)
		if eyeData[key] ~= nil then return eyeData[key] or nil end

		local sk = TIF.Rig and TIF.Rig.PMS and TIF.Rig.PMS.Skeleton(model)
		local h = sk and sk.index["valvebiped.bip01_head1"]
		eyeData[key] = h and { head = h, fwd = app(tr(sk.R[h]), { 1, 0, 0 }) } or false
		return eyeData[key] or nil
	end

	function M.Eyes(f)
		if not cvEyes:GetBool() then return end

		local d = eye_data(f:GetModel() or "")
		local m = d and CopyBone(f, d.head, MOD_M)
		if not m then return end

		local tx, ty, tz = rows_into(m, EYE_R)
		local w = app_into(EYE_W, EYE_R, d.fwd)
		local target = EYE_T
		target:SetUnpacked(tx + w[1] * 200, ty + w[2] * 200, tz + w[3] * 200)

		f.tifEyesAtt = f.tifEyesAtt or f:LookupAttachment("eyes") or 0
		local a = f.tifEyesAtt > 0 and f:GetAttachment(f.tifEyesAtt)

		if a then
			f:SetEyeTarget((WorldToLocal(target, angle_zero, a.Pos, a.Ang)))
		else
			f:SetEyeTarget(f:WorldToLocal(target))
		end
	end

	local Parts = {}
	M.Parts = Parts
	local AllParts = {}
	M.AllParts = AllParts

	local function blank_option(bg)
		for k, sm in pairs(bg.submodels or {}) do
			if not isstring(sm) or sm == "" or string.lower(sm) == "blank" then
				return k
			end
		end

		return math.max(0, (bg.num or 1) - 1)
	end

	local PELVIS = "ValveBiped.Bip01_Pelvis"
	local function check_merge(fe)
		local leader = fe:GetParent()
		if not IsValid(leader) then
			fe.tifBroken = (fe.tifBroken or 0) + 1
			return
		end

		local fePelvis, leaderPelvis = BoneId(fe, PELVIS), BoneId(leader, PELVIS)
		if not (fePelvis and leaderPelvis) then return end

		local a, b = CopyBone(fe, fePelvis, MOD_MC), CopyBone(leader, leaderPelvis, MOD_MU)
		if a and b and a:GetTranslation():DistToSqr(b:GetTranslation()) > 48 * 48 then
			fe.tifBroken = (fe.tifBroken or 0) + 1
		else
			fe.tifBroken = nil
		end
	end

	M.CheckMerge = check_merge

	local function solve_part(fe)
		if fe.tifMap and TIF.Rig.Solve then
			TIF.Rig.Solve(fe, fe.tifMap)
			M.ArmTwist(fe)
			M.Sway(fe)
			check_merge(fe)
		end
	end

	local function make_part(leader, model, seed)
		local map
		if M.NeedsRetarget(model) then
			if leader:GetClass() == "prop_ragdoll" and M.NeedsRetarget(leader:GetModel()) then
				map = M.CorpseMap(leader:GetModel(), model)
			else
				map = TIF.Rig.MapFor and TIF.Rig.MapFor(leader:GetModel(), model)
			end

			if not map then return nil end
		end

		local e = ClientsideModel(model, RENDERGROUP_OPAQUE)
		if not IsValid(e) then return nil end

		e:SetSkin(seed % math.max(1, e:SkinCount()))

		for _, bg in ipairs(e:GetBodyGroups() or {}) do
			e:SetBodygroup(bg.id, string.find(string.lower(bg.name), "placeholder", 1, true) and blank_option(bg) or 0)
		end

		if map then
			local seq = SequenceId(e, "reference")
			if seq then
				e:ResetSequence(seq)
			end

			e:SetCycle(0)
			e:SetPlaybackRate(0)

			for _, m in ipairs(map.MAN or {}) do
				e:ManipulateBoneAngles(m.b, m.angle)
				e:ManipulateBonePosition(m.b, m.vector)
			end

			e.tifMap = map
			e:AddCallback("BuildBonePositions", solve_part)
		end

		TIF.Bonemerge(e, leader)
		e:CreateShadow()
		AllParts[e] = true
		return e
	end

	local function clear(rec)
		for _, e in ipairs(rec.ents) do
			AllParts[e] = nil

			if IsValid(e) then
				e:Remove()
			end
		end

		rec.ents = {}
	end

	timer.Create("tif_modular_sweep", 2, 0, function()
		local owned = {}
		for _, rec in pairs(Parts) do
			for _, e in ipairs(rec.ents) do
				owned[e] = true
			end
		end

		for e in pairs(AllParts) do
			if not IsValid(e) then
				AllParts[e] = nil
			elseif not owned[e] then
				AllParts[e] = nil
				e:Remove()
				M.Swept = (M.Swept or 0) + 1
			end
		end
	end)

	hook.Add("PostCleanupMap", "tif_modular_cleanup", function()
		for owner, rec in pairs(Parts) do
			clear(rec)
			Parts[owner] = nil
		end

		for e in pairs(AllParts) do
			if IsValid(e) then
				e:Remove()
			end

			AllParts[e] = nil
		end
	end)

	function M.Ensure(owner, str, leader)
		leader = leader or owner
		if not (IsValid(owner) and IsValid(leader)) then return end

		local rec = Parts[owner]
		if rec and rec.str == str and rec.leader == leader then return rec end

		if rec then
			clear(rec)
		end

		rec = rec or { ents = {} }
		rec.str, rec.leader = str, leader
		Parts[owner] = rec

		for piece in string.gmatch(str or "", "[^;]+") do
			local model, seed = string.match(piece, "^(.-)#(%d+)$")
			local e = make_part(leader, model or piece, tonumber(seed) or 0)

			if e then
				rec.ents[#rec.ents + 1] = e
			end
		end

		return rec
	end

	local function reattach(owner, rec)
		local leader = IsValid(rec.leader) and rec.leader or owner
		for _, e in ipairs(rec.ents) do
			if IsValid(e) then
				TIF.Bonemerge(e, leader)
			end
		end
	end

	if TIF.Dev then
		concommand.Add("tif_modular_debug", function()
			local recs, parts, broken = 0, 0, 0
			for owner, rec in pairs(Parts) do
				recs = recs + 1

				for _, e in ipairs(rec.ents) do
					parts = parts + 1

					if IsValid(e) and (e.tifBroken or 0) > 0 then
						broken = broken + 1
					end
				end

				print(string.format("  owner %s  leader %s  parts %d  hidden %s", tostring(owner), tostring(rec.leader), #rec.ents, tostring(rec.hidden)))
			end

			local all = 0
			for _ in pairs(AllParts) do
				all = all + 1
			end

			print(string.format("tif_modular: %d records, %d parts (%d alive in total), %d off their leader now, %d re-attaches, %d strays swept",
				recs, parts, all, broken, M.Healed or 0, M.Swept or 0))
		end)
	end

	local corpses = {}
	hook.Add("OnEntityCreated", "tif_modular_corpse", function(ent)
		if IsValid(ent) and ent:GetClass() == "prop_ragdoll" then
			corpses[ent] = RealTime() + 4
		end
	end)

	hook.Add("Think", "tif_modular_parts", function()
		local Bd = TIF.Body

		for ent, st in pairs(Bd and Bd.States or {}) do
			if IsValid(st.follower) and not st.follower.tifArmTwist and st.follower.tifMap
				and M.NeedsRetarget(st.follower:GetModel()) then
				st.follower.tifArmTwist = true
				st.follower:AddCallback("BuildBonePositions", arm_twist_cb)
			end

			if IsValid(ent) and IsValid(st.follower) then
				local f = st.follower

				if (f.tifBroken or 0) >= 3 and not ent:IsDormant() and ent:GetNW2Int("tif_prone", 0) == 0 then
					f.tifBroken = nil
					TIF.Bonemerge(f, ent)
					f:InvalidateBoneCache()
					M.Healed = (M.Healed or 0) + 1
				end

				if f.tifMap and M.NeedsRetarget(f:GetModel()) and not ent:IsDormant() and not f.tifEyesByBody then
					M.Eyes(f)
				end

				local str = ent:GetNW2String("tif_parts", "")
				if str ~= "" or Parts[st.follower] then
					local rec = M.Ensure(st.follower, str, ent)
					if rec then
						local noShadow = ent:GetNW2Bool("tif_noshadow", false)
						if rec.noShadow ~= noShadow then
							rec.noShadow = noShadow

							for _, e in ipairs(rec.ents) do
								if IsValid(e) then
									e:DrawShadow(not noShadow)
								end
							end
						end
					end
				end
			end
		end

		local now = RealTime()
		for rag, deadline in pairs(corpses) do
			if not IsValid(rag) then
				corpses[rag] = nil
			else
				local str = rag:GetNW2String("tif_parts", "")
				local owner

				if rag:GetNW2String("tif_vis", "") == "" then
					owner = rag
				else
					for _, r in ipairs(Bd and Bd.Rags or {}) do
						if r.rag == rag and IsValid(r.ent) then
							owner = r.ent
							break
						end
					end
				end

				if str ~= "" and owner then
					if owner == rag and not rag.tifSwayCb and M.NeedsRetarget(rag:GetModel()) then
						rag.tifSwayCb = true
						rag:AddCallback("BuildBonePositions", function(e) M.Sway(e) end)
					end

					M.Ensure(owner, str, rag)
					corpses[rag] = nil
				elseif now > deadline then
					corpses[rag] = nil
				end
			end
		end

		for owner, rec in pairs(Parts) do
			local leader = rec.leader
			if not IsValid(owner) or (leader ~= nil and not IsValid(leader)) then
				clear(rec)
				Parts[owner] = nil
			else
				local hidden = owner:GetNoDraw() or (owner:EntIndex() > 0 and owner:IsDormant())
					or (leader ~= owner and (leader:GetNoDraw() or (leader:EntIndex() > 0 and leader:IsDormant())))

				if hidden ~= rec.hidden then
					if rec.hidden and not hidden then
						reattach(owner, rec)
					end

					rec.hidden = hidden

					for _, e in ipairs(rec.ents) do
						if IsValid(e) then
							e:SetNoDraw(hidden)
						end
					end
				elseif not hidden and rec.ents[1] and IsValid(rec.ents[1])
					and rec.ents[1]:GetParent() ~= (IsValid(rec.leader) and rec.leader or owner) then
					reattach(owner, rec)
				elseif not hidden then
					local worst = 0
					for _, e in ipairs(rec.ents) do
						if IsValid(e) then
							worst = math.max(worst, e.tifBroken or 0)
						end
					end

					if worst >= 3 then
						rec.heals = (rec.heals or 0) + 1
						M.Healed = (M.Healed or 0) + 1

						if rec.heals > 3 then
							local s, l = rec.str, rec.leader
							clear(rec)
							rec.str, rec.heals = nil, 0
							M.Ensure(owner, s, l)
						else
							reattach(owner, rec)

							for _, e in ipairs(rec.ents) do
								if IsValid(e) then
									e.tifBroken = nil
									e:InvalidateBoneCache()
								end
							end
						end
					elseif worst == 0 then
						rec.heals = 0
					end
				end
			end
		end
	end)
end
