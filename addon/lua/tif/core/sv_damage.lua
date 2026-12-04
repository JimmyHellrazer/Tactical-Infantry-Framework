local TIF = TIF
local DMG = TIF.Damage

local function run(list, ent, dmg)
	for i = 1, #list do
		local h = list[i]
		local ok, res = pcall(h.fn, ent, dmg)

		if not ok then
			TIF.Error("damage handler ", h.name, ": ", tostring(res))
		elseif res == true then
			return true
		end
	end

	return false
end

hook.Add("EntityTakeDamage", "tif_damage", function(ent, dmg)
	local H = DMG.Handlers
	local blocked = run(H.pre, ent, dmg)

	if not blocked then
		run(H.scale, ent, dmg)
		blocked = run(H.react, ent, dmg)
	end

	run(H.notify, ent, dmg)

	if blocked then return true end
end)
