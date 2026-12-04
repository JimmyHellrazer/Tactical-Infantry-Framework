local TIF = TIF
TIF.GOAP = TIF.GOAP or {}
local G = TIF.GOAP

local FLAGS = bit.bor(FCVAR_ARCHIVE, FCVAR_REPLICATED)

local cvEnable = CreateConVar("tif_exp_goap", "1", FLAGS,
	"Experimental: F.E.A.R.-style Goal-Oriented Action Planning (GOAP) combat AI (0 = legacy brain, 1 = GOAP)")
local cvSquad = CreateConVar("tif_exp_goap_squad", "1", FLAGS,
	"Experimental GOAP: Squad blackboard with suppress-and-flank handshakes, grenade flushes, and push windows")
local cvKillzones = CreateConVar("tif_exp_goap_killzones", "1", FLAGS,
	"Experimental GOAP: Remember where squadmates died and avoid routing or taking cover in fresh killzones")
local cvPlayerRead = CreateConVar("tif_exp_goap_player_read", "1", FLAGS,
	"Experimental GOAP: React to enemy entrenchment, reloads, low health, and direct aim")
local cvDebug = CreateConVar("tif_exp_goap_debug", "0", FLAGS,
	"Experimental GOAP: Draw active goal, plan chain, and squad directive above soldiers")

local cvLog = CreateConVar("tif_exp_goap_log", "1", FLAGS,
	"Experimental GOAP: Write every goal/action change and its cause to data/tif/log_sv.txt")

function G.LogEnabled()
	return cvEnable:GetBool() and cvLog:GetBool()
end

function G.Enabled()
	return cvEnable:GetBool()
end

function G.SquadEnabled()
	return cvEnable:GetBool() and cvSquad:GetBool()
end

function G.KillzonesEnabled()
	return cvEnable:GetBool() and cvKillzones:GetBool()
end

function G.PlayerReadEnabled()
	return cvEnable:GetBool() and cvPlayerRead:GetBool()
end

function G.DebugEnabled()
	return cvEnable:GetBool() and cvDebug:GetBool()
end
