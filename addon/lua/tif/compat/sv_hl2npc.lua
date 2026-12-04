local TIF = TIF

local cvOn = GetConVar("tif_hl2_npcs")

TIF.NPCs = TIF.NPCs or {}

local function enabled()
	return cvOn:GetBool()
end

TIF.HL2NPCsOn = enabled

local function track(ent)
	if not IsValid(ent) or ent.TIFSoldier or ent.TIFCivilian then return end
	if not (ent:IsNPC() or (ent.IsNextBot and ent:IsNextBot())) then return end
	if TIF.NPC_IGNORE[ent:GetClass()] then return end

	for _, e in ipairs(TIF.NPCs) do
		if e == ent then
			return
		end
	end

	TIF.NPCs[#TIF.NPCs + 1] = ent
end

local VJ_ALLY = { { "player", "CLASS_PLAYER_ALLY" }, { "hl2_combine", "CLASS_COMBINE" }, { "hl2_monster", "CLASS_ZOMBIE" } }
local vjCache, vjCacheKey = {}, nil

function TIF.VJClasses(fac)
	if not fac or fac == "" then return nil end

	local pf = TIF.PlayerFaction()
	if vjCacheKey ~= pf then
		vjCache, vjCacheKey = {}, pf
	end

	local list = vjCache[fac]
	if list then return list end

	list = { "CLASS_TIF_" .. string.upper(TIF.RelationId(fac)) }
	for _, pair in ipairs(VJ_ALLY) do
		local other = pair[1] == "player" and pf or pair[1]
		if TIF.FactionRelation(fac, other) == TIF.REL_ALLY then
			list[#list + 1] = pair[2]
		end
	end

	vjCache[fac] = list
	return list
end

local VJ_DISP = { [TIF.REL_HOSTILE] = D_HT, [TIF.REL_ALLY] = D_LI, [TIF.REL_NEUTRAL] = D_NU }

function TIF.VJPerceived(s, other)
	if not (IsValid(s) and IsValid(other)) then return false end

	local d
	if s.tifDead or s.tifSurrendered or s.tifDowned or s:Health() <= 0 then
		d = D_NU
	else
		if not TIF.FactionOf(other) then return false end
		d = VJ_DISP[TIF.Relation(other, s)] or D_NU
	end

	if d ~= D_HT and other.IsVJBaseSNPC and other.GetEnemy and other:GetEnemy() == s and isfunction(other.ResetEnemy) then
		other:ResetEnemy(false, false)
	end

	return d
end

local function seen_by_npcs(s, on)
	if not IsValid(s) then return end

	if on then
		s:AddFlags(FL_OBJECT)
		local list = TIF.VJClasses(s:GetTIFFaction())
		if s.VJ_NPC_Class ~= list then
			s.VJ_NPC_Class = list
			local pa = nil
			for _, c in ipairs(list or {}) do
				if c == "CLASS_PLAYER_ALLY" then pa = true end
			end
			s.AlliedWithPlayerAllies = pa
		end
		s.HandlePerceivedRelationship = TIF.VJPerceived
	else
		s:RemoveFlags(FL_OBJECT)
		s.VJ_NPC_Class = nil
		s.AlliedWithPlayerAllies = nil
		s.HandlePerceivedRelationship = nil
	end
end

TIF.NPCSeen = seen_by_npcs

hook.Add("OnEntityCreated", "tif_hl2npc", function(ent)
	timer.Simple(0, function()
		if IsValid(ent) and ent.TIFSoldier then
			seen_by_npcs(ent, enabled())
		else
			track(ent)
		end
	end)
end)

hook.Add("EntityRemoved", "tif_hl2npc", function(ent)
	if ent.TIFSoldier then
		ent:AddFlags(FL_OBJECT)

		for _, npc in ipairs(TIF.NPCs) do
			local rel = npc.tifRelTo
			if rel and rel[ent] ~= nil then
				rel[ent] = nil

				local defs = npc._DrGBaseRelationshipDefiners
				if istable(defs) and istable(defs.entity) then
					defs.entity[ent] = nil
				end
			end
		end

		return
	end

	if not (ent:IsNPC() or (ent.IsNextBot and ent:IsNextBot())) then
		return
	end

	for i = #TIF.NPCs, 1, -1 do
		if TIF.NPCs[i] == ent then
			table.remove(TIF.NPCs, i)
		end
	end
end)

timer.Simple(1, function() for _, e in ipairs(ents.GetAll()) do track(e) end end)

function TIF.NPCRefresh()
	for _, e in ipairs(TIF.NPCs) do
		if IsValid(e) then
			e.tifNpcSide, e.tifRelTo = nil, nil
		end
	end
end

cvars.AddChangeCallback("tif_player_faction", function() TIF.NPCRefresh() vjCacheKey = nil end, "tif_hl2npc")

TIF.DRG_PRIO = 10

local DISP = { [TIF.REL_HOSTILE] = D_HT, [TIF.REL_ALLY] = D_LI, [TIF.REL_NEUTRAL] = D_NU }
local NOTICE_RANGE = 4000

local NOTICE_CHECKS = 4
local noticeList, noticePool = {}, {}

local function by_dist(a, b)
	return a.d < b.d
end

local function notice_soldiers(npc)
	local enemy = npc:GetEnemy()
	if IsValid(enemy) and enemy:Health() > 0 then return end

	local pos, r2, n = npc:GetPos(), NOTICE_RANGE * NOTICE_RANGE, 0
	for s, d in pairs(npc.tifRelTo) do
		if d == D_HT and IsValid(s) and not s.tifDead then
			local dist = pos:DistToSqr(s:GetPos())
			if dist < r2 then
				n = n + 1
				local slot = noticePool[n] or {}
				noticePool[n] = slot
				slot.s, slot.d = s, dist
				noticeList[n] = slot
			end
		end
	end

	for i = #noticeList, n + 1, -1 do
		noticeList[i] = nil
	end

	table.sort(noticeList, by_dist)

	for i = 1, math.min(n, NOTICE_CHECKS) do
		local s = noticeList[i].s
		if npc:Visible(s) then
			npc:UpdateEnemyMemory(s, s:GetPos())
			npc:SetEnemy(s, true)
			return
		end
	end
end

local function sync()
	if not enabled() then return end

	local now = CurTime()
	if now >= (TIF.vjCacheReset or 0) then
		TIF.vjCacheReset = now + 10
		vjCacheKey = nil
	end

	for _, s in ipairs(TIF.Soldiers) do
		if IsValid(s) and not s.tifDead then
			seen_by_npcs(s, true)
		end
	end

	for i = #TIF.NPCs, 1, -1 do
		local npc = TIF.NPCs[i]
		if not IsValid(npc) then
			table.remove(TIF.NPCs, i)
		elseif npc:IsNPC() and npc:Health() > 0 and TIF.FactionOf(npc) then
			npc.tifRelTo = npc.tifRelTo or setmetatable({}, { __mode = "k" })

			for _, s in ipairs(TIF.Soldiers) do
				if IsValid(s) and not s.tifDead then
					local d = (s.tifSurrendered or s.tifDowned) and D_NU or DISP[TIF.Relation(npc, s)] or D_NU
					if npc.tifRelTo[s] ~= d then
						npc.tifRelTo[s] = d
						npc:AddEntityRelationship(s, d, 60)
					end
				end
			end

			notice_soldiers(npc)
		elseif npc.IsDrGNextbot and isfunction(npc.SetEntityRelationship) and npc:Health() > 0 and TIF.FactionOf(npc) then
			npc.tifRelTo = npc.tifRelTo or setmetatable({}, { __mode = "k" })

			for _, s in ipairs(TIF.Soldiers) do
				if IsValid(s) and not s.tifDead then
					local d = (s.tifSurrendered or s.tifDowned) and D_NU or DISP[TIF.Relation(npc, s)] or D_NU
					if npc.tifRelTo[s] ~= d then
						npc.tifRelTo[s] = d
						npc:SetEntityRelationship(s, d, TIF.DRG_PRIO)
					end
				end
			end
		end
	end
end

TIF.NPCSync = sync

timer.Create("tif_hl2npc_sync", 1, 0, sync)

cvars.AddChangeCallback("tif_hl2_npcs", function(_, _, new)
	for _, s in ipairs(TIF.Soldiers) do
		seen_by_npcs(s, tonumber(new) ~= 0)
	end

	if tonumber(new) == 0 then
		for _, npc in ipairs(TIF.NPCs) do
			if IsValid(npc) and npc:IsNPC() then
				for _, s in ipairs(TIF.Soldiers) do
					if IsValid(s) then
						npc:AddEntityRelationship(s, D_NU, 60)
					end
				end

				npc.tifRelTo = nil
			elseif IsValid(npc) and npc.IsDrGNextbot and npc.tifRelTo and isfunction(npc.SetEntityRelationship) then
				for s in pairs(npc.tifRelTo) do
					if IsValid(s) then
						npc:SetEntityRelationship(s, D_NU, 1)
					end
				end

				npc.tifRelTo = nil
			end
		end
	end
end, "tif_hl2npc")
