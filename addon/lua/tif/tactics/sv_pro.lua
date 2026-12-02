local TIF = TIF

TIF.Pro = TIF.Pro or {}
local P = TIF.Pro

P.CHANCE = 0.12
P.MORALE = 0.85
P.NEVER = { insurgents = true }

local cvOn = CreateConVar("tif_professional", "1", FCVAR_ARCHIVE + FCVAR_NOTIFY,
	"Squad leaders and a few soldiers of composed factions move and fight with a drilled, professional style (1/0)")

function P.On()
	return cvOn:GetBool()
end

function P.Eligible(npc)
	if npc.tifGuerrilla or (npc.tifArch and npc.tifArch.bomber) then return false end

	local id = TIF.FactionCanon(npc:GetTIFFaction())
	if P.NEVER[id] then return false end

	local fac = TIF.Factions and TIF.Factions[id]
	if not fac or fac.style == "guerrilla" or fac.pro == false then return false end

	return true
end

function P.Set(npc, on)
	npc.tifPro = on == true

	if npc.tifPro and npc.tifMoraleScale == nil then
		npc.tifMoraleScale = P.MORALE
	end

	npc:SetNW2Bool("tif_pro", npc.tifPro)
end

function P.Roll(npc)
	if not P.On() or not P.Eligible(npc) then return false end
	if npc.tifArchId == "leader" then return true end

	local fac = TIF.Factions[TIF.FactionCanon(npc:GetTIFFaction())]
	return math.random() < (fac and fac.proChance or P.CHANCE)
end

function P.Lead(npc)
	if npc.tifPro or not P.On() or not P.Eligible(npc) then return end

	P.Set(npc, true)
end
