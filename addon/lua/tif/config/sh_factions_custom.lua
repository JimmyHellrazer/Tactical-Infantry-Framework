local TIF = TIF
TIF.FactionEditor = TIF.FactionEditor or {}
local FE = TIF.FactionEditor

FE.ROLES = { "default", "leader", "rifleman", "support", "marksman", "assault", "rpg", "breacher" }
FE.DIR = "tif/factions"
FE.MAX_COMBOS = 64

TIF.BuiltinFactions = TIF.BuiltinFactions or table.Copy(TIF.Factions)

local function clean_list(t, check)
	local out = {}
	for _, v in ipairs(istable(t) and t or {}) do
		if isstring(v) then
			v = string.Trim(v)

			if v ~= "" and (not check or check(v)) and not table.HasValue(out, v) then
				out[#out + 1] = v
			end
		end

		if #out >= 24 then break end
	end

	return out
end

local function clean_combos(list)
	local out = {}

	for _, c in ipairs(list) do
		if #out >= FE.MAX_COMBOS then break end

		if istable(c) then
			local e = {}
			for slot, idx in pairs(c) do
				if slot == "arch" and istable(idx) then
					e.arch = {}

					for _, a in ipairs(idx) do
						if isstring(a) then
							e.arch[#e.arch + 1] = a
						end
					end
				elseif isstring(slot) and istable(idx) then
					e[slot] = {}

					for _, x in ipairs(idx) do
						if isnumber(x) then
							e[slot][#e[slot] + 1] = math.floor(x)
						end
					end
				end
			end

			out[#out + 1] = e
		end
	end

	return out
end

function FE.Sanitize(t)
	if not istable(t) then return nil, "not a table" end

	local id = isstring(t.id) and string.lower(t.id) or ""
	if not string.match(id, "^[a-z][a-z0-9_]*$") or #id > 24 then
		return nil, "id must be a-z, 0-9, _ (up to 24)"
	end

	local def = {
		id = id,
		name = isstring(t.name) and string.sub(t.name, 1, 48) or id,
		unit = isstring(t.unit) and t.unit ~= "" and string.sub(t.unit, 1, 32) or nil,
		side = (t.side == "enemy" or t.side == "ally" or t.side == "neutral") and t.side or "enemy",
		models = clean_list(t.models, SERVER and util.IsValidModel or nil),
		voice = isstring(t.voice) and t.voice or "mercenary",

		vehicles = clean_list(istable(t.vehicles) and (function()
			local out = {}
			for i, c in ipairs(t.vehicles) do
				out[i] = (isstring(c) and TIF.Mounted and TIF.Mounted.VehicleClass) and TIF.Mounted.VehicleClass(c) or c
			end

			return out
		end)() or t.vehicles, function(c) return isstring(c) and scripted_ents.GetStored(c) ~= nil end),
		loadouts = {},
		allies = {},
	}

	local packs = TIF.Voice and TIF.Voice.PACKS
	def.voices = clean_list(istable(t.voices) and t.voices or { def.voice }, packs and function(p) return packs[p] ~= nil end or nil)

	if #def.voices == 0 then
		def.voices = { "mercenary" }
	end

	def.voice = def.voices[1]

	if istable(t.variants) then
		local vars, ids = {}, {}
		for _, v in ipairs(t.variants) do
			if istable(v) and isstring(v.id) and v.id ~= "" and not ids[v.id] then
				local ms = clean_list(v.models, SERVER and util.IsValidModel or nil)
				if #ms > 0 then
					ids[v.id] = true
					vars[#vars + 1] = { id = string.sub(v.id, 1, 32), name = isstring(v.name) and string.sub(v.name, 1, 48) or v.id, models = ms }
				end
			end
		end

		if #vars > 0 then
			def.variants = vars
			def.models = TIF.FlattenVariants(def)
			local m = t.variantMode
			def.variantMode = (m == "mixed" or (isstring(m) and ids[m])) and m or "squad"
		end
	end

	if istable(t.bodygroups) then
		local bg = {}
		for k, list in pairs(t.bodygroups) do
			if isstring(k) and istable(list) then
				local vals = {}
				for _, x in ipairs(list) do
					if isnumber(x) and x >= 0 and x < 64 then
						vals[#vals + 1] = math.floor(x)
					end
				end

				if #vals > 0 then
					bg[string.lower(k)] = vals
				end
			end
		end

		if next(bg) then
			def.bodygroups = bg
		end
	end

	if istable(t.bodyRules) then
		local rules = {}
		for _, r in ipairs(t.bodyRules) do
			if istable(r) and isstring(r[1]) and isstring(r[2]) then
				rules[#rules + 1] = { string.lower(r[1]), string.lower(r[2]) }
			end
		end

		if #rules > 0 then
			def.bodyRules = rules
		end
	end

	if t.noBlank == true then
		def.noBlank = true
	end

	if istable(t.modular) and istable(t.modular.slots) then
		local mod = { main = isstring(t.modular.main) and t.modular.main or "body", slots = {}, combos = {}, chance = {},
			retarget = t.modular.retarget == true }

		if t.modular.skins == false then
			mod.skins = false
		end

		for slot, list in pairs(t.modular.slots) do
			if isstring(slot) and istable(list) then
				mod.slots[slot] = clean_list(list, SERVER and util.IsValidModel or nil)
			end
		end

		mod.combos = clean_combos(istable(t.modular.combos) and t.modular.combos or {})

		for slot, p in pairs(istable(t.modular.chance) and t.modular.chance or {}) do
			if isstring(slot) and isnumber(p) then
				mod.chance[slot] = math.Clamp(p, 0, 1)
			end
		end

		if mod.slots[mod.main] and #mod.slots[mod.main] > 0 then
			def.modular = mod

			if #def.models == 0 then
				def.models = table.Copy(mod.slots[mod.main])
			end

			if TIF.Modular and TIF.Modular.Prepare then
				TIF.Modular.Prepare(def)
			end
		end
	end

	if #def.models == 0 then return nil, "at least one valid model is needed" end

	local isGun = function(c) return TIF.Rig.WeaponDef(c) ~= nil end
	for _, role in ipairs(FE.ROLES) do
		local l = istable(t.loadouts) and t.loadouts[role]
		if istable(l) then
			local p, s = clean_list(l.primary, isGun), clean_list(l.secondary, isGun)
			if #p > 0 or #s > 0 then
				def.loadouts[role] = { primary = #p > 0 and p or nil, secondary = #s > 0 and s or nil }
			end
		end
	end

	if not def.loadouts.default or not def.loadouts.default.primary then
		return nil, "the default role needs at least one primary weapon"
	end

	def.weapons = def.loadouts.default.primary

	if istable(t.allies) then
		for k, v in pairs(t.allies) do
			local a = isstring(k) and k or v
			if isstring(a) and a ~= id then
				def.allies[a] = true
			end
		end
	end

	def.allyOfAllies = t.allyOfAllies == true

	return def
end

if SERVER then
	util.AddNetworkString("tif_factions")
	util.AddNetworkString("tif_faction_save")
	util.AddNetworkString("tif_faction_delete")

	local function path(id)
		return FE.DIR .. "/" .. id .. ".json"
	end

	function FE.Register(def)
		TIF.RegisterFaction(def.id, def)
		def.custom = true

		if TIF.RefreshSpawnList then
			TIF.RefreshSpawnList()
		end
	end

	function FE.LoadAll()
		file.CreateDir(FE.DIR)

		for _, f in ipairs(file.Find(FE.DIR .. "/*.json", "DATA")) do
			local def, err = FE.Sanitize(util.JSONToTable(file.Read(FE.DIR .. "/" .. f, "DATA") or "") or {})
			if def then
				FE.Register(def)
			else
				TIF.Warn("Faction file ", f, ": ", err)
			end
		end
	end

	function FE.Send(to)
		local list = {}
		for id, def in pairs(TIF.Factions) do
			list[id] = { id = id, name = def.name, unit = def.unit, side = def.side, models = def.models, voice = def.voice,
				voices = TIF.Voice and TIF.Voice.FactionPacks(def) or { def.voice },
				variants = def.variants, variantMode = def.variantMode, pack = def.pack,
				bodygroups = def.bodygroups, bodyRules = def.bodyRules, noBlank = def.noBlank,
				modular = def.modular and { main = def.modular.main, slots = def.modular.slots,
					combos = def.modular.combos, chance = def.modular.chance, retarget = def.modular.retarget,
					skins = def.modular.skins } or nil,
				loadouts = def.loadouts, vehicles = def.vehicles or {}, allies = def.allies or {}, allyOfAllies = def.allyOfAllies == true, custom = def.custom == true,
				builtin = TIF.BuiltinFactions[id] ~= nil }
		end

		local raw = util.TableToJSON(list)
		if not raw or #raw == 0 then return end

		rtxlib.net.SendLarge("tif_factions", raw, to)
	end

	local function admin(ply)
		return not IsValid(ply) or ply:IsSuperAdmin() or game.SinglePlayer() or ply:IsListenServerHost()
	end

	local function may_upload(ply)
		if admin(ply) then return true end

		local now = CurTime()
		if now > (ply.tifFactionDenied or 0) then
			ply.tifFactionDenied = now + 5
			ply:ChatPrint("[TIF] Faction not saved: only superadmins can save factions on this server")
		end

		return false
	end

	rtxlib.net.ReceiveLarge("tif_faction_save", function(raw, ply)
		local def, err = FE.Sanitize(util.JSONToTable(raw) or {})

		if not def then
			if IsValid(ply) then
				ply:ChatPrint("[TIF] Faction not saved: " .. err)
			end

			return
		end

		file.CreateDir(FE.DIR)
		file.Write(path(def.id), util.TableToJSON(def, true))
		FE.Register(def)
		FE.Send()

		if IsValid(ply) then
			ply:ChatPrint("[TIF] Faction '" .. def.id .. "' saved (" .. #def.models .. " model(s)). New soldiers use it.")
		end
	end, may_upload)

	net.Receive("tif_faction_delete", function(_, ply)
		if not admin(ply) then
			if IsValid(ply) then
				ply:ChatPrint("[TIF] Faction not deleted: only superadmins can delete factions on this server")
			end

			return
		end

		local id = string.gsub(string.lower(net.ReadString() or ""), "[^%w_%-]", "")
		if id == "" or not file.Exists(path(id), "DATA") then return end

		file.Delete(path(id))

		if TIF.BuiltinFactions[id] then
			TIF.Factions[id] = table.Copy(TIF.BuiltinFactions[id])

			if IsValid(ply) then
				ply:ChatPrint("[TIF] '" .. id .. "' is back to its defaults")
			end
		else
			TIF.Factions[id] = nil

			if IsValid(ply) then
				ply:ChatPrint("[TIF] Faction '" .. id .. "' deleted")
			end
		end

		TIF.ClearRelationCache()

		if TIF.RefreshSpawnList then
			TIF.RefreshSpawnList()
		end

		FE.Send()
	end)

	util.AddNetworkString("tif_ready")
	local lastReady = {}
	net.Receive("tif_ready", function(_, ply)
		if not IsValid(ply) or (lastReady[ply] and CurTime() - lastReady[ply] < 4) then
			return
		end

		lastReady[ply] = CurTime()
		FE.Send(ply)
	end)
	hook.Add("PlayerDisconnected", "tif_ready", function(ply) lastReady[ply] = nil end)

	hook.Add("InitPostEntity", "tif_factions", FE.LoadAll)

	if game.GetWorld and IsValid(game.GetWorld()) then
		timer.Simple(0, function() FE.LoadAll() FE.Send() end)
	end
end

if CLIENT then
	FE.List = FE.List or {}
	hook.Add("InitPostEntity", "tif_ready", function()
		net.Start("tif_ready")
		net.SendToServer()
	end)
	rtxlib.net.ReceiveLarge("tif_factions", function(raw)
		local t = util.JSONToTable(raw) or {}
		FE.List = t

		for id, def in pairs(t) do
			local f = TIF.Factions[id] or {}
			TIF.Factions[id] = f

			for k, v in pairs(def) do
				f[k] = v
			end

			if f.modular then
				TIF.Modular.Prepare(f)
			end
		end

		for id in pairs(TIF.Factions) do
			if not t[id] then
				TIF.Factions[id] = nil
			end
		end

		TIF.ClearRelationCache()

		if TIF.RefreshSpawnList then
			TIF.RefreshSpawnList()
		end

		if IsValid(FE.Frame) and FE.Frame.Refresh then
			FE.Frame:Refresh()
		end
	end)

	local KIND_LABEL = { rifle = "Rifle", smg = "SMG", lmg = "LMG", shotgun = "Shotgun", pistol = "Pistol", rpg = "Launcher" }
	local KIND_ORDER = { rifle = 1, smg = 2, lmg = 3, shotgun = 4, pistol = 5, rpg = 6 }

	local function tif_weapons()
		local seen, rows = {}, {}
		local function add(class)
			if not isstring(class) or seen[class] or not TIF.Rig.WeaponDef(class) then return end

			seen[class] = true
			local stored = TIF.Rig.Stored(class)
			local name = istable(stored) and isstring(stored.PrintName) and stored.PrintName ~= "" and stored.PrintName or class
			local kind = TIF.Rig.WeaponKind(class)
			rows[#rows + 1] = { class = class, kind = kind, label = (KIND_LABEL[kind] or "Other") .. ": " .. name }
		end

		for _, class in ipairs(TIF.Rig.WeaponClasses()) do
			add(class)
		end

		for _, w in ipairs(weapons.GetList()) do
			if istable(w.TIFDef) then
				add(w.ClassName)
			end
		end

		table.sort(rows, function(a, b)
			local ka, kb = KIND_ORDER[a.kind] or 9, KIND_ORDER[b.kind] or 9
			if ka ~= kb then return ka < kb end
			return a.label < b.label
		end)

		local out = {}
		for _, row in ipairs(rows) do
			out[#out + 1] = { row.label, row.class }
		end

		return out
	end

	local function glide_vehicles()
		local out = {}
		for class, t in pairs(scripted_ents.GetList()) do
			local tt = t.t or t
			if tt.IsGlideVehicle or (isstring(tt.Base) and string.StartWith(tt.Base, "base_glide")) then
				if not string.StartWith(class, "base_") then
					out[#out + 1] = class
				end
			end
		end

		table.sort(out)
		return out
	end

	local function split(s)
		local out = {}
		for part in string.gmatch(s or "", "[^,\n]+") do
			part = string.Trim(part)

			if part ~= "" then
				out[#out + 1] = part
			end
		end

		return out
	end

	local ROLE_NAMES = {
		default = "Default",
		leader = "Leader",
		rifleman = "Rifleman",
		support = "Support",
		marksman = "Marksman",
		assault = "Assault",
		rpg = "RPG / Anti-Tank",
		breacher = "Breacher",
	}

	local function make_form(parent, title, expanded)
		local form = parent:Add("DForm")
		form:Dock(TOP)
		form:DockMargin(0, 0, 4, 6)
		form:SetName(title)
		form:SetExpanded(expanded and true or false)
		return form
	end

	local function add_reset_btn(form, fn)
		local btn = form:Button("Reset")
		btn.DoClick = fn
		return btn
	end

	local function list_field(form, label, choices, value, tip)
		local row = vgui.Create("DPanel", form)
		row:SetTall(44)
		row.Paint = nil

		local l = vgui.Create("DLabel", row)
		l:SetText(label)
		l:SetDark(true)
		l:Dock(TOP)
		l:DockMargin(0, 0, 0, 2)
		l:SizeToContentsY()

		local bottom = vgui.Create("DPanel", row)
		bottom:Dock(FILL)
		bottom.Paint = nil

		local clr = vgui.Create("DButton", bottom)
		clr:Dock(RIGHT)
		clr:SetWide(48)
		clr:DockMargin(4, 0, 0, 0)
		clr:SetText("Clear")

		local add = vgui.Create("DComboBox", bottom)
		add:Dock(RIGHT)
		add:SetWide(175)
		add:DockMargin(4, 0, 0, 0)
		add:SetValue("+ Add")

		for _, c in ipairs(choices) do
			if istable(c) then
				add:AddChoice(c[1], c[2])
			else
				add:AddChoice(c, c)
			end
		end

		local txt = vgui.Create("DTextEntry", bottom)
		txt:Dock(FILL)
		txt:SetValue(table.concat(value or {}, ", "))
		if tip then
			txt:SetTooltip(tip)
		end

		add.OnSelect = function(_, _, lbl, data)
			local v = isstring(data) and data or lbl
			local cur = split(txt:GetValue())
			if not table.HasValue(cur, v) then
				cur[#cur + 1] = v
			end

			txt:SetValue(table.concat(cur, ", "))
			add:SetValue("+ Add")
		end

		clr.DoClick = function()
			txt:SetValue("")
		end

		form:AddItem(row)
		return txt
	end

	local function select_choice(box, want)
		for i = 1, #box.Choices do
			if box.Data[i] == want or box.Choices[i] == want then
				box:ChooseOptionID(i)
				return
			end
		end
	end

	local ICON = 64

	local function model_picker(form, initial, title)
		local picker = { list = {}, has = {} }
		local note

		local box = vgui.Create("DPanel", form)
		box:SetTall(470)
		box.Paint = nil

		local count = vgui.Create("DLabel", box)
		count:SetDark(true)
		count:Dock(TOP)
		count:DockMargin(0, 0, 0, 2)

		local chosenPanel = vgui.Create("DPanel", box)
		chosenPanel:Dock(TOP)
		chosenPanel:SetTall(ICON * 2 + 10)
		chosenPanel:DockPadding(2, 2, 2, 2)
		chosenPanel:SetBackgroundColor(Color(225, 225, 225))

		local chosenScroll = vgui.Create("DScrollPanel", chosenPanel)
		chosenScroll:Dock(FILL)

		local chosen = vgui.Create("DIconLayout", chosenScroll)
		chosen:Dock(FILL)
		chosen:SetSpaceX(2)
		chosen:SetSpaceY(2)

		local bar = vgui.Create("DPanel", box)
		bar:Dock(TOP)
		bar:SetTall(22)
		bar:DockMargin(0, 4, 0, 4)
		bar.Paint = nil

		local clear = vgui.Create("DButton", bar)
		clear:Dock(RIGHT)
		clear:SetWide(50)
		clear:DockMargin(4, 0, 0, 0)
		clear:SetText("Clear")

		local mine = vgui.Create("DButton", bar)
		mine:Dock(RIGHT)
		mine:SetWide(120)
		mine:DockMargin(4, 0, 0, 0)
		mine:SetText("Add my playermodel")

		local search = vgui.Create("DTextEntry", bar)
		search:Dock(FILL)
		search:SetPlaceholderText("Search, or paste a model path and press Enter")
		search:SetUpdateOnType(true)

		local sheet = vgui.Create("DPropertySheet", box)
		sheet:Dock(FILL)

		local function refresh()
			chosen:Clear()

			for _, path in ipairs(picker.list) do
				local icon = chosen:Add("SpawnIcon")
				icon:SetSize(ICON, ICON)
				icon:SetModel(path)
				icon:SetTooltip(path .. "\nClick to remove")
				icon.DoClick = function()
					picker:Remove(path)
				end
			end

			count:SetText(title .. " (" .. #picker.list .. " selected)" .. (note and "  -  " .. note or ""))
			count:SizeToContentsY()
			chosen:Layout()
			chosenScroll:InvalidateLayout()
		end

		local function usable(path)
			local pms = TIF.Rig and TIF.Rig.PMS
			if not (pms and pms.Skeleton) then return true end

			local ok, sk = pcall(pms.Skeleton, path)
			return not ok or sk ~= nil
		end

		function picker:Add(path)
			path = string.Trim(path or "")
			local key = string.lower(path)
			if path == "" or self.has[key] then return end

			if not usable(path) then
				note = string.GetFileFromFilename(path) .. " has no ValveBiped skeleton, soldiers can't wear it"
				refresh()
				return
			end

			note = nil
			self.has[key] = true
			self.list[#self.list + 1] = path
			refresh()
		end

		function picker:Remove(path)
			local key = string.lower(path)
			if not self.has[key] then return end

			self.has[key] = nil
			for i, p in ipairs(self.list) do
				if string.lower(p) == key then
					table.remove(self.list, i)
					break
				end
			end

			note = nil
			refresh()
		end

		function picker:SetValue(text)
			self.list, self.has, note = {}, {}, nil

			for path in string.gmatch(text or "", "[^\r\n,]+") do
				path = string.Trim(path)
				local key = string.lower(path)

				if path ~= "" and not self.has[key] then
					self.has[key] = true
					self.list[#self.list + 1] = path
				end
			end

			refresh()
		end

		function picker:GetValue()
			return table.concat(self.list, "\n")
		end

		local function toggle(path)
			if picker.has[string.lower(path)] then
				picker:Remove(path)
			else
				picker:Add(path)
			end
		end

		local grids = {}

		local function add_grid(label, tabIcon, entries)
			local scroll = vgui.Create("DScrollPanel", sheet)
			scroll:SetPaintBackground(true)
			scroll:SetBackgroundColor(Color(225, 225, 225))
			local grid = vgui.Create("DIconLayout", scroll)
			grid:Dock(FILL)
			grid:SetSpaceX(2)
			grid:SetSpaceY(2)

			local icons = {}
			for _, e in ipairs(entries) do
				local path = e.path
				local icon = grid:Add("SpawnIcon")
				icon:SetSize(ICON, ICON)
				icon:SetModel(path)
				icon:SetTooltip(e.name .. "\n" .. path)
				icon.tifFind = string.lower(e.name .. " " .. path)
				icon.DoClick = function()
					toggle(path)
				end
				icon.PaintOver = function(self, w, h)
					if picker.has[string.lower(path)] then
						local skin = self:GetSkin()
						surface.SetDrawColor(skin and skin.colTextEntryTextHighlight or color_white)
						surface.DrawOutlinedRect(0, 0, w, h, 3)
					end
				end
				icons[#icons + 1] = icon
			end

			grids[#grids + 1] = { scroll = scroll, grid = grid, icons = icons }
			sheet:AddSheet(label .. " (" .. #entries .. ")", scroll, tabIcon)
		end

		local players, seen = {}, {}
		for name, path in SortedPairs(player_manager.AllValidModels()) do
			players[#players + 1] = { name = name, path = path }
			seen[string.lower(path)] = true
		end

		local npcs, npcSeen = {}, {}
		for class, data in SortedPairs(list.Get("NPC")) do
			local path = istable(data) and isstring(data.Model) and data.Model or nil
			local key = path and string.lower(path)

			if key and not npcSeen[key] and string.sub(key, -4) == ".mdl" then
				npcSeen[key] = true
				npcs[#npcs + 1] = { name = data.Name or class, path = path }
			end
		end

		add_grid("Playermodels", "icon16/user.png", players)
		add_grid("NPCs", "icon16/monkey.png", npcs)

		local browser = vgui.Create("DFileBrowser", sheet)
		browser:SetPath("GAME")
		browser:SetBaseFolder("models")
		browser:SetFileTypes("*.mdl")
		browser:SetModels(true)
		browser:SetOpen(true)
		browser.OnSelect = function(_, path)
			toggle(path)
		end
		sheet:AddSheet("All models", browser, "icon16/folder.png")

		search.OnValueChange = function(_, text)
			local want = string.lower(string.Trim(text or ""))

			for _, g in ipairs(grids) do
				for _, icon in ipairs(g.icons) do
					icon:SetVisible(want == "" or string.find(icon.tifFind, want, 1, true) ~= nil)
				end

				g.grid:Layout()
				g.scroll:InvalidateLayout()
			end
		end

		search.OnEnter = function(self)
			local text = string.Trim(self:GetValue())
			if string.sub(string.lower(text), -4) ~= ".mdl" then return end

			picker:Add(text)
			self:SetValue("")
		end

		mine.DoClick = function()
			picker:Add(LocalPlayer():GetModel())
		end

		clear.DoClick = function()
			picker:SetValue("")
		end

		picker:SetValue(table.concat(initial, "\n"))
		form:AddItem(box)
		return picker
	end

	local function general_section(right, def, fields)
		local packIds = {}
		for k in SortedPairs((TIF.Voice and TIF.Voice.PACKS) or { mercenary = true }) do
			packIds[#packIds + 1] = k
		end

		local alliesInit = {}
		for k in pairs(def.allies or {}) do
			alliesInit[#alliesInit + 1] = k
		end
		table.sort(alliesInit)

		local facIds = {}
		for k in pairs(TIF.Factions) do
			facIds[#facIds + 1] = k
		end
		table.sort(facIds)

		local gen = make_form(right, "General", true)
		fields.id = gen:TextEntry("Faction ID")
		fields.id:SetValue(def.id or "")
		fields.id:SetTooltip("Lowercase letters, numbers, and underscores")
		if def.id ~= "" then
			fields.id:SetEnabled(false)
		end

		fields.name = gen:TextEntry("Name")
		fields.name:SetValue(def.name or "")

		fields.unit = gen:TextEntry("Kill feed name")
		fields.unit:SetValue(def.unit or "")
		fields.unit:SetPlaceholderText(TIF.FactionUnitName(def) or "")

		fields.side = gen:ComboBox("Side")
		for _, s in ipairs({ "enemy", "ally", "neutral" }) do
			fields.side:AddChoice(s, s, s == def.side)
		end

		fields.voices = list_field(gen, "Voice packs", packIds, def.voices or { def.voice })
		fields.allies = list_field(gen, "Allied factions", facIds, alliesInit)
		fields.allyOfAllies = gen:CheckBox("Also ally with their allies")
		fields.allyOfAllies:SetChecked(def.allyOfAllies == true)
		fields.allyOfAllies:SetTooltip("Treats every ally of the factions listed above as an ally too, so they don't each need listing")
		add_reset_btn(gen, function()
			if def.id == "" then fields.id:SetValue("") end
			fields.name:SetValue(def.name or "")
			fields.unit:SetValue(def.unit or "")
			select_choice(fields.side, def.side or "enemy")
			fields.voices:SetValue(table.concat(def.voices or { def.voice }, ", "))
			fields.allies:SetValue(table.concat(alliesInit, ", "))
			fields.allyOfAllies:SetChecked(def.allyOfAllies == true)
		end)
	end

	local function models_section(right, def, fields)
		local mdl = make_form(right, "Models & Camo", true)
		if def.variants then
			fields.variantMode = mdl:ComboBox("Camo (" .. #def.variants .. " variants)")
			local cur = def.variantMode or "squad"
			fields.variantMode:AddChoice("One camo per squad", "squad", cur == "squad")
			fields.variantMode:AddChoice("Mixed", "mixed", cur == "mixed")

			for _, v in ipairs(def.variants) do
				fields.variantMode:AddChoice("Only " .. v.name .. " (" .. #v.models .. ")", v.id, cur == v.id)
			end
		end

		fields.models = model_picker(mdl, def.models or {}, def.variants and "Models (managed by camo variants)" or "Models")

		add_reset_btn(mdl, function()
			fields.models:SetValue(table.concat(def.models or {}, "\n"))
			if fields.variantMode and def.variants then
				select_choice(fields.variantMode, def.variantMode or "squad")
			end
		end)
	end

	local function loadout_sections(right, def, fields, guns)
		fields.loadouts = {}
		for _, role in ipairs(FE.ROLES) do
			local lo = (def.loadouts or {})[role] or {}
			local hasAny = (istable(lo.primary) and #lo.primary > 0) or (istable(lo.secondary) and #lo.secondary > 0)
			local roleLabel = "Weapons - " .. (ROLE_NAMES[role] or role)
			local rf = make_form(right, roleLabel, role == "default" or hasAny)

			fields.loadouts[role] = {
				primary = list_field(rf, "Primary", guns, lo.primary),
				secondary = list_field(rf, "Secondary", guns, lo.secondary, "Pistol or compact SMG"),
			}
			add_reset_btn(rf, function()
				local fl = fields.loadouts[role]
				fl.primary:SetValue(table.concat(lo.primary or {}, ", "))
				fl.secondary:SetValue(table.concat(lo.secondary or {}, ", "))
			end)
		end
	end

	local function vehicle_section(right, def, fields, cars)
		local hasVeh = istable(def.vehicles) and #def.vehicles > 0
		local veh = make_form(right, "Vehicles", hasVeh)
		fields.vehicles = list_field(veh, "Glide vehicles", cars, def.vehicles)
		add_reset_btn(veh, function()
			fields.vehicles:SetValue(table.concat(def.vehicles or {}, ", "))
		end)
	end

	local function footer_buttons(footer, def, fields, reset)
		local save = vgui.Create("DButton", footer)
		save:Dock(LEFT)
		save:SetWide(130)
		save:SetText("Save faction")
		save.DoClick = function()
			local out = {
				id = fields.id:GetValue(),
				name = fields.name:GetValue(),
				unit = fields.unit:GetValue(),
				side = fields.side:GetSelected() or def.side,
				voices = split(fields.voices:GetValue()),
				models = split(fields.models:GetValue()),
				vehicles = split(fields.vehicles:GetValue()),
				allies = split(fields.allies:GetValue()),
				allyOfAllies = fields.allyOfAllies:GetChecked() == true,
				loadouts = {},
			}
			out.bodygroups, out.bodyRules, out.noBlank = def.bodygroups, def.bodyRules, def.noBlank
			out.modular = def.modular

			if def.variants then
				out.variants = def.variants
				local _, mode = fields.variantMode:GetSelected()
				out.variantMode = mode or def.variantMode
			end

			for role, fl in pairs(fields.loadouts) do
				out.loadouts[role] = { primary = split(fl.primary:GetValue()), secondary = split(fl.secondary:GetValue()) }
			end

			rtxlib.net.SendLarge("tif_faction_save", util.TableToJSON(out))
		end

		local resetAll = vgui.Create("DButton", footer)
		resetAll:Dock(LEFT)
		resetAll:SetWide(100)
		resetAll:DockMargin(6, 0, 0, 0)
		resetAll:SetText("Reset all")
		resetAll.DoClick = reset

		if def.custom then
			local del = vgui.Create("DButton", footer)
			del:Dock(RIGHT)
			del:SetWide(140)
			del:SetText(def.builtin and "Reset to default" or "Delete faction")
			del.DoClick = function()
				net.Start("tif_faction_delete")
				net.WriteString(def.id)
				net.SendToServer()
			end
		end
	end

	function FE.Open()
		if IsValid(FE.Frame) then
			FE.Frame:Remove()
		end

		local f = vgui.Create("DFrame")
		FE.Frame = f
		f:SetTitle("Tactical Infantry - Faction Editor")
		f:SetSize(math.min(ScrW() - 80, 1020), math.min(ScrH() - 80, 740))
		f:Center()
		f:MakePopup()

		local sidebar = vgui.Create("DPanel", f)
		sidebar:Dock(LEFT)
		sidebar:SetWide(260)
		sidebar:DockMargin(0, 0, 6, 0)
		sidebar.Paint = nil

		local search = vgui.Create("DTextEntry", sidebar)
		search:Dock(TOP)
		search:SetTall(24)
		search:DockMargin(0, 0, 0, 4)
		search:SetPlaceholderText("Filter factions...")
		search:SetUpdateOnType(true)

		local newBtn = vgui.Create("DButton", sidebar)
		newBtn:Dock(BOTTOM)
		newBtn:SetTall(26)
		newBtn:DockMargin(0, 4, 0, 0)
		newBtn:SetText("+ New faction")

		local left = vgui.Create("DListView", sidebar)
		left:Dock(FILL)
		left:SetMultiSelect(false)
		left:AddColumn("Faction")
		left:AddColumn("ID"):SetFixedWidth(85)
		left:AddColumn("Side"):SetFixedWidth(52)

		local main = vgui.Create("DPanel", f)
		main:Dock(FILL)
		main.Paint = nil

		local footer = vgui.Create("DPanel", main)
		footer:Dock(BOTTOM)
		footer:SetTall(30)
		footer:DockMargin(0, 6, 0, 0)
		footer.Paint = nil

		local right = vgui.Create("DScrollPanel", main)
		right:Dock(FILL)
		right:SetPaintBackground(true)
		right:SetBackgroundColor(Color(245, 245, 245))
		right:DockPadding(4, 4, 4, 4)

		local guns, cars = tif_weapons(), glide_vehicles()
		local currentDef

		local function edit(def)
			currentDef = def
			right:Clear()
			footer:Clear()

			def = def or { id = "", name = "New faction", side = "enemy", models = {}, voice = "mercenary", loadouts = {}, vehicles = {} }
			local status = def.id == "" and "New" or (def.custom and (def.builtin and "Modified built-in" or "Custom") or "Built-in")
			f:SetTitle("Faction Editor - " .. (def.name or def.id or "New faction") .. " (" .. status .. ")")

			local fields = {}

			general_section(right, def, fields)
			models_section(right, def, fields)
			loadout_sections(right, def, fields, guns)
			vehicle_section(right, def, fields, cars)
			footer_buttons(footer, def, fields, function() edit(currentDef) end)
		end

		function f:Refresh()
			left:Clear()
			local q = string.lower(string.Trim(search:GetValue() or ""))

			for id, def in SortedPairs(FE.List) do
				local name = def.name or id
				if q == "" or string.find(string.lower(name), q, 1, true) or string.find(string.lower(id), q, 1, true) then
					local line = left:AddLine(name .. (def.custom and " *" or ""), id, def.side or "")
					line.def = def
				end
			end
		end

		search.OnValueChange = function() f:Refresh() end
		newBtn.DoClick = function()
			left:ClearSelection()
			edit(nil)
		end
		left.OnRowSelected = function(_, _, line) edit(line.def) end

		f:Refresh()
		edit(nil)
	end

	concommand.Add("tif_factions", FE.Open, nil, "Open the faction editor")
end
