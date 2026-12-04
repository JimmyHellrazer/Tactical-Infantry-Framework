TOOL.Category = "Tactical Infantry"
TOOL.Name = "#tool.tif_tasking.name"
TOOL.ClientConVar = { mode = "post", ends = "loop", pace = "walk", gun = "1" }
TOOL.Information = {
	{ name = "left" },
	{ name = "left_use" },
	{ name = "right" },
	{ name = "reload" },
}

if CLIENT then
	language.Add("tool.tif_tasking.name", "TIF Tasking")
	language.Add("tool.tif_tasking.desc", "Give TIF squads guard posts and routes")
	language.Add("tool.tif_tasking.left", "Pick a soldier's squad, then click the ground: set the post / add a route point")
	language.Add("tool.tif_tasking.left_use", "Hold Use while picking a soldier: take him alone")
	language.Add("tool.tif_tasking.right", "Route mode: give the picked squad the route. Post mode: drop the pick")
	language.Add("tool.tif_tasking.reload", "On a soldier: clear his squad's task. Elsewhere: undo route points / drop the pick")
end

local function say(ply, msg)
	ply:PrintMessage(HUD_PRINTCENTER, msg)
end

function TOOL:Tasks()
	local T = TIF and TIF.Tasks
	local ply = self:GetOwner()
	if not (T and IsValid(ply)) then return nil end

	if not T.CanUse(ply) then
		say(ply, "The tasking tool is admin only on this server")
		return nil
	end

	return T, ply
end

function TOOL:LeftClick(tr)
	if CLIENT then return true end

	local T, ply = self:Tasks()
	if not T then return false end

	local ent = tr.Entity

	if IsValid(ent) and ent.TIFSoldier and not ent.tifDead then
		local sq = ply:KeyDown(IN_USE) and T.Split(ent) or ent.tifSquad
		if not sq then return false end

		if IsValid(sq.leader) and sq.leader:IsPlayer() then
			say(ply, "That squad follows a player")
			return false
		end

		T.Select(ply, sq)
		say(ply, "Picked squad " .. sq.id .. " (" .. #TIF.Squad.Members(sq) .. " men)")
		return true
	end

	local sq = T.Selected(ply)
	if not sq then
		say(ply, "Pick a soldier first")
		return false
	end

	if self:GetClientInfo("mode") == "route" then
		if not T.AddDraft(ply, tr.HitPos) then
			say(ply, "Route is full")
			return false
		end

		say(ply, "Route point " .. #ply.tifTaskDraft .. " (right click to give it)")
		return true
	end

	local gun = T.Post(sq, tr.HitPos, ply:EyeAngles().y, self:GetClientNumber("gun", 1) ~= 0)
	say(ply, gun and "Guard post set, a man takes the emplacement" or "Guard post set")
	return true
end

function TOOL:RightClick(tr)
	if CLIENT then return true end

	local T, ply = self:Tasks()
	if not T then return false end

	if self:GetClientInfo("mode") ~= "route" then
		T.Select(ply, nil)
		say(ply, "Pick dropped")
		return true
	end

	local sq = T.Selected(ply)
	local draft = ply.tifTaskDraft or {}

	if not sq then
		say(ply, "Pick a soldier first")
		return false
	end

	if #draft < 2 then
		say(ply, "A route needs at least 2 points")
		return false
	end

	T.Route(sq, draft, self:GetClientInfo("ends"), self:GetClientInfo("pace"))
	ply.tifTaskDraft = {}
	say(ply, "Route given (" .. #draft .. " points)")
	return true
end

function TOOL:Reload(tr)
	if CLIENT then return true end

	local T, ply = self:Tasks()
	if not T then return false end

	local ent = tr.Entity

	if IsValid(ent) and ent.TIFSoldier and ent.tifSquad then
		T.Clear(ent.tifSquad)
		say(ply, "Task cleared: back to auto patrol")
		return true
	end

	local draft = ply.tifTaskDraft or {}

	if #draft > 0 then
		draft[#draft] = nil
		say(ply, "Route point removed")
		return true
	end

	T.Select(ply, nil)
	say(ply, "Pick dropped")
	return true
end

local function add_reset(form, convars)
	local btn = form:Button("Reset")
	btn.DoClick = function()
		for i = 1, #convars do
			local cv = GetConVar(convars[i])
			if cv then
				RunConsoleCommand(convars[i], cv:GetDefault())
			end
		end
	end
end

function TOOL.BuildCPanel(panel)
	panel:Help("Left click a soldier to select his squad. Reload clears his task.")

	local taskForm = vgui.Create("DForm", panel)
	taskForm:SetName("Tasking")
	taskForm:SetExpanded(true)
	panel:AddItem(taskForm)

	local mode = taskForm:ComboBox("Mode", "tif_tasking_mode")
	mode:AddChoice("Guard post", "post")
	mode:AddChoice("Patrol route", "route")

	taskForm:CheckBox("Man nearby RVB emplacement", "tif_tasking_gun")
	add_reset(taskForm, { "tif_tasking_mode", "tif_tasking_gun" })

	local routeForm = vgui.Create("DForm", panel)
	routeForm:SetName("Route Options")
	routeForm:SetExpanded(true)
	panel:AddItem(routeForm)

	local ends = routeForm:ComboBox("Route end", "tif_tasking_ends")
	ends:AddChoice("Loop", "loop")
	ends:AddChoice("There and back", "back")
	ends:AddChoice("Stop and hold", "hold")

	local pace = routeForm:ComboBox("Route pace", "tif_tasking_pace")
	pace:AddChoice("Walk", "walk")
	pace:AddChoice("Careful", "careful")
	pace:AddChoice("Run", "run")

	add_reset(routeForm, { "tif_tasking_ends", "tif_tasking_pace" })
end
