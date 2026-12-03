local TIF = TIF
TIF.GOAP = TIF.GOAP or {}
local G = TIF.GOAP

local BG_COLOR = Color(12, 16, 22, 200)
local TEXT_COLOR = Color(140, 235, 255, 255)
local ALERT_COLOR = Color(255, 160, 90, 255)
local HEAD_OFFSET = Vector(0, 0, 82)
local MAX_DIST_SQR = 2400 * 2400

hook.Add("HUDPaint", "tif_goap_debug", function()
	if not (G and G.DebugEnabled()) then return end

	local states = TIF.Body and TIF.Body.States
	if not states then return end

	local eyePos = EyePos()
	surface.SetFont("DermaDefaultBold")

	for ent in pairs(states) do
		if IsValid(ent) and not ent:IsDormant() then
			local dbg = ent:GetNW2String("tif_goap_dbg", "")
			if dbg ~= "" and ent:GetPos():DistToSqr(eyePos) < MAX_DIST_SQR then
				local scr = (ent:GetPos() + HEAD_OFFSET):ToScreen()
				if scr.visible then
					local w, h = surface.GetTextSize(dbg)
					local x, y = math.floor(scr.x - w * 0.5), math.floor(scr.y - h)
					surface.SetDrawColor(BG_COLOR)
					surface.DrawRect(x - 5, y - 2, w + 10, h + 4)

					local col = (string.find(dbg, "!KZ", 1, true) or string.find(dbg, "!AIM", 1, true)) and ALERT_COLOR or TEXT_COLOR
					surface.SetTextColor(col)
					surface.SetTextPos(x, y)
					surface.DrawText(dbg)
				end
			end
		end
	end
end)
