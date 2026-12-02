local TIF = TIF
local AW = TIF.AWARE

TIF.Indoor = TIF.Indoor or {}
local I = TIF.Indoor

I.EVERY = 1
I.WALK_MAX = 600
I.EXEMPT = { flee = true, fallback = true, back_off = true, goap_dodge = true, goap_reload = true,
	bomber = true, board = true, heli = true, rvb = true, cqb = true }
I.COVER_RADIUS = 400
I.COVER_TRAVEL = 550
I.COVER_MANEUVER_TRAVEL = 800
I.COVER_SEARCH_EVERY = { 4, 6 }
I.POSTURE = { [AW.ALERTED] = true, [AW.ENGAGED] = true, [AW.SEARCHING] = true }

local cvOn = CreateConVar("tif_indoor_cqb", "1", FCVAR_ARCHIVE + FCVAR_NOTIFY,
	"Soldiers fighting indoors slow down: no sprints, aimed walks, CQB posture, room-local cover (1/0)")

function I.On()
	return cvOn:GetBool()
end

function I.Update(npc, now)
	if now < (npc.tifIndoorT or 0) then return npc.tifIndoor end

	npc.tifIndoorT = now + I.EVERY
	local B = TIF.Building
	npc.tifIndoor = (I.On() and B and B.Indoor and B.Indoor(npc:GetPos())) and true or false
	return npc.tifIndoor
end

function I.Is(npc)
	return npc.tifIndoor == true and I.On()
end

function I.Cap(npc, speed, tag, pos)
	if not I.Is(npc) or I.EXEMPT[tag or ""] then return speed end

	local c = npc.tifPrimaryC
	if speed == "sprint" and c and c.visible then return speed end

	local sq = npc.tifSquad
	if sq and sq.tactic and sq.tactic.kind == "withdraw" then return speed end

	if speed == "sprint" then
		local d = pos - npc:GetPos()
		d.z = 0
		return d:LengthSqr() > I.WALK_MAX * I.WALK_MAX and "aimrun" or "tactical"
	end

	if speed == "run" then return "aimrun" end

	return speed
end

I.BACK_ANGLE = 100

function I.Backwards(npc, m)
	local face = npc.tifFace
	if not (face and m.goal) then return false end

	local pos = npc:GetPos()
	local travel = npc.loco:GetVelocity()
	travel.z = 0

	if travel:LengthSqr() < 30 * 30 then
		travel = m.goal - pos
		travel.z = 0
	end

	local to = face - pos
	to.z = 0
	if travel:LengthSqr() < 1 or to:LengthSqr() < 1 then return false end

	return math.abs(math.AngleDifference(to:Angle().y, travel:Angle().y)) > I.BACK_ANGLE
end

function I.Posture(npc)
	return I.Is(npc) and I.POSTURE[npc.tifAware or AW.UNAWARE] == true
end

function I.CoverOpts(npc)
	if not I.Is(npc) then return nil end

	return { radius = I.COVER_RADIUS, maxTravel = I.COVER_TRAVEL }
end

function I.SearchDelay(npc)
	if not I.Is(npc) then return nil end

	return math.Rand(I.COVER_SEARCH_EVERY[1], I.COVER_SEARCH_EVERY[2])
end
