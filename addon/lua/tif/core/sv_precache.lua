local TIF = TIF

local cv = CreateConVar("tif_precache", "1", FCVAR_ARCHIVE, "Load soldier and gun models at map start (fewer stutters when a garrison appears)")

local function precache()
	if not cv:GetBool() then return end

	local done, n = {}, 0
	local function add(m)
		if isstring(m) and m ~= "" and not done[m] then
			done[m] = true
			util.PrecacheModel(m)
			n = n + 1
		end
	end

	local want = {}
	want[TIF.PlayerFaction()] = true
	hook.Run("TIF_PrecacheFactions", want)

	for id, fac in pairs(TIF.Factions or {}) do
		if not fac.pack or want[id] then
			for _, m in ipairs(fac.models or {}) do
				add(m)
			end

			if fac.host then
				add(TIF.Rig.HostModel(fac.host))
			end
		end
	end

	for _, w in pairs(TIF.Rig and TIF.Rig.Weapons or {}) do
		add(w.WorldModel)
	end

	TIF.Log("Precached ", n, " soldier and gun models")
end

hook.Add("InitPostEntity", "tif_precache", precache)
