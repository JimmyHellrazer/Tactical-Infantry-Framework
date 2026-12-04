local TIF = TIF

local function direct(name)
	if game.SinglePlayer() or LocalPlayer():IsListenServerHost() then return true end

	local cv = GetConVar(name)
	return not (cv and cv:IsFlagSet(FCVAR_REPLICATED))
end

function TIF.SetConVar(name, value)
	value = tostring(value)

	if direct(name) then
		RunConsoleCommand(name, value)
		return
	end

	net.Start("tif_set_convar")
	net.WriteString(name)
	net.WriteString(value)
	net.SendToServer()
end

local function changed(self, value)
	if self.m_strConVar then
		TIF.SetConVar(self.m_strConVar, value)
	end
end

local function selected(self, _, value, data)
	if self.m_strConVar then
		TIF.SetConVar(self.m_strConVar, tostring(data or value))
	end
end

local PARTS = { "Button", "Scratch", "TextArea" }

function TIF.BridgeConVarPanel(panel)
	if not IsValid(panel) then return panel end

	panel.ConVarChanged = changed

	for _, k in ipairs(PARTS) do
		if IsValid(panel[k]) then
			panel[k].ConVarChanged = changed
		end
	end

	if panel.GetOptionTextByData then
		panel.OnSelect = selected
	end

	return panel
end
