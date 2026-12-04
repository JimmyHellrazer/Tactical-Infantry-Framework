local TIF = TIF
TIF.Spatial = TIF.Spatial or {}
local S = TIF.Spatial
TIF.Civ = TIF.Civ or {}
local Civ = TIF.Civ
TIF.NPCs = TIF.NPCs or {}
TIF.Prof = TIF.Prof or {}
local Prof = TIF.Prof

S.CELL = 256
S.EVERY = 0.1
S.PAD = 64
S.GRID_MAX = 1024
S.SOLDIER, S.CIVILIAN, S.NPC = 1, 2, 3

S.Kind = S.Kind or {}
local kind = S.Kind
local hash = rtxlib.spatial.Hash(S.CELL)
local all, allN, builtAt = {}, 0, -1

local function put(e, k)
	local p = e:GetPos()
	hash:Insert(e, p.x, p.y, p.z)
	kind[e] = k
	allN = allN + 1
	all[allN] = e
end

function S.Rebuild()
	hash:Clear()

	for e in pairs(kind) do
		kind[e] = nil
	end

	allN = 0

	for _, s in ipairs(TIF.Soldiers) do
		if IsValid(s) and not s.tifDead then
			put(s, S.SOLDIER)
		end
	end

	for c in pairs(Civ.Set()) do
		if IsValid(c) then
			put(c, S.CIVILIAN)
		end
	end

	for _, n in ipairs(TIF.NPCs) do
		if IsValid(n) and n:Health() > 0 then
			put(n, S.NPC)
		end
	end

	for i = #all, allN + 1, -1 do
		all[i] = nil
	end
end

hook.Add("Tick", "tif_spatial", function()
	local now = CurTime()
	if now - builtAt < S.EVERY then return end

	builtAt = now
	Prof.Begin("spatial_rebuild")
	S.Rebuild()
	Prof.End()
end)

hook.Add("PostCleanupMap", "tif_spatial", S.Rebuild)

local function keep(out, n, want)
	local w = 0
	for i = 1, n do
		local e = out[i]
		out[i] = nil

		if IsValid(e) and (not want or kind[e] == want) then
			w = w + 1
			out[w] = e
		end
	end

	return w
end

function S.Near(pos, radius, out, want)
	for i = #out, 1, -1 do
		out[i] = nil
	end

	local r = radius + S.PAD
	if r <= S.GRID_MAX then
		local _, n = hash:Query(pos.x, pos.y, pos.z, r, out)
		return out, keep(out, n, want)
	end

	local r2, n = r * r, 0
	for i = 1, allN do
		local e = all[i]
		if IsValid(e) and (not want or kind[e] == want) and e:GetPos():DistToSqr(pos) < r2 then
			n = n + 1
			out[n] = e
		end
	end

	return out, n
end
