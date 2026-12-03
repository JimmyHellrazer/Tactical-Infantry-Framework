local TIF = TIF
TIF.Teamkill = TIF.Teamkill or {}
local TK = TIF.Teamkill

local FLAGS = bit.bor(FCVAR_ARCHIVE, FCVAR_REPLICATED)

TK.cvLimit = CreateConVar("tif_teamkill_limit", "3", FLAGS,
	"Allied soldiers a player may kill before their allies turn on them (0 = never)", 0, 50)
TK.cvForgive = CreateConVar("tif_teamkill_forgive", "300", FLAGS,
	"Seconds until a friendly kill no longer counts", 10, 3600)

TK.FACTION = "renegade"
