local TIF = TIF
TIF.Squad = TIF.Squad or {}
local SQ = TIF.Squad
TIF.Regroup = TIF.Regroup or {}
local RG = TIF.Regroup

RG.EVERY = 3
RG.SMALL = 2
RG.RADIUS = 1500

local function depleted(sq, count)
	return sq.lastContact ~= nil and (sq.peakSize or 0) > count
end

local function mergeable(sq)
	if sq.static or sq.cqb or (IsValid(sq.leader) and sq.leader:IsPlayer()) then return false end
	return not (TIF.Mounted and TIF.Mounted.Busy(sq))
end

local function host_for(sq, members, center)
	local best, bestD
	local r2 = RG.RADIUS * RG.RADIUS

	for _, other in pairs(SQ.List) do
		if other ~= sq and other.faction == sq.faction and mergeable(other) then
			local list = SQ.Members(other)
			if #list > 0 and #list + #members <= SQ.MAX_SIZE then
				local d = TIF.Centroid(list):DistToSqr(center)
				if d < r2 and (not bestD or d < bestD) then
					best, bestD = other, d
				end
			end
		end
	end

	return best
end

local function share_knowledge(from, to)
	for ent, k in pairs(from.knowledge) do
		local have = to.knowledge[ent]
		if not have or have.time < k.time then
			to.knowledge[ent] = k
		end
	end
end

function RG.Merge(sq, host)
	local members = SQ.Members(sq)
	share_knowledge(sq, host)

	for i = #members, 1, -1 do
		SQ.Add(host, members[i])
	end

	SQ.Log(host, "regroup: took in ", #members, " from squad ", sq.id)
	local leader = IsValid(host.leader) and not host.leader:IsPlayer() and host.leader or nil
	TIF.Exchange(members[1], "moving", leader, "affirmative", 0.8)
end

function RG.Tick()
	for _, sq in pairs(SQ.List) do
		local members = SQ.Members(sq)
		if #members > 0 and #members <= RG.SMALL and depleted(sq, #members) and mergeable(sq) then
			local host = host_for(sq, members, TIF.Centroid(members))
			if host then
				RG.Merge(sq, host)
			end
		end
	end
end

timer.Create("tif_regroup", RG.EVERY, 0, function()
	if TIF.AIDisabled() then return end
	RG.Tick()
end)
