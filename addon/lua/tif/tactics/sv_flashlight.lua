local TIF = TIF

TIF.Flashlight = TIF.Flashlight or {}
local FL = TIF.Flashlight

FL.LIGHT_SHARE = 0.6
FL.MAP_WORDS = { "night", "dark", "dusk", "nite", "evening", "midnight", "_n_" }
FL.SKY_WORDS = { "night", "dark", "dusk", "borealis", "black", "_09", "moon" }

FL.ON_BELOW = 0.008
FL.OFF_ABOVE = 0.013
FL.EYE = Vector(0, 0, 48)

local cv = GetConVar("tif_flashlights")
local cvDark = GetConVar("tif_flashlight_dark")

function FL.Set(state)
	FL.Override = state
end

local function has_word(s, words)
	s = string.lower(s or "")

	for _, w in ipairs(words) do
		if string.find(s, w, 1, true) then
			return true
		end
	end

	return false
end

local function map_dark()
	if FL.mapDark == nil then
		local sky = GetConVar("sv_skyname")
		FL.mapDark = has_word(game.GetMap(), FL.MAP_WORDS) or has_word(sky and sky:GetString() or "", FL.SKY_WORDS)
	end

	return FL.mapDark
end

function FL.Dark()
	local mode = cv:GetInt()
	if mode == 0 then return false end
	if mode == 1 then return true end
	if FL.Override ~= nil then return FL.Override end

	return map_dark()
end

local function dark_at(npc, wasOn)
	local mode = cv:GetInt()
	if mode == 0 then return false end
	if mode == 1 then return true end
	if FL.Override ~= nil then return FL.Override end

	local lum = TIF.MapLight.Lum(npc:GetPos() + FL.EYE)
	if not lum then
		lum = npc.tifLightLum
		if not lum then return map_dark() end
	end
	npc.tifLightLum = lum

	local scale = math.max(0.01, cvDark:GetFloat())
	return lum < (wasOn and FL.OFF_ABOVE or FL.ON_BELOW) * scale
end

local function carries(npc)
	if npc.tifHasLight == nil then
		local sq = npc.tifSquad
		npc.tifHasLight = (sq and sq.leader == npc) or math.random() < FL.LIGHT_SHARE
	end

	return npc.tifHasLight
end

timer.Create("tif_flashlights", 1, 0, function()
	for _, npc in ipairs(TIF.Soldiers) do
		if IsValid(npc) then
			local on = not npc.tifDead and not npc.tifVeh and not npc.tifDowned and not npc.tifSurrendered
				and npc:GetTIFWeapon() ~= "" and carries(npc) and dark_at(npc, npc:GetNW2Bool("tif_light", false))

			if npc:GetNW2Bool("tif_light", false) ~= on then
				npc:SetNW2Bool("tif_light", on)
			end
		end
	end
end)
