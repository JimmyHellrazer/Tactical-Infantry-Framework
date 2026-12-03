local base = TIF.Rig.WeaponBases and TIF.Rig.WeaponBases["pistol"]
if not base then return end
local SWEP = table.Copy(base)
SWEP.ClassName = "weapon_tifmw_usp"
SWEP.PrintName = "USP"
SWEP.Category = "TIF MW guns"
SWEP.WorldModel = "models/tif_guns/usp.mdl"

SWEP.Primary = { ClipSize = 15, DefaultClip = 15, Automatic = false, Ammo = SWEP.Primary and SWEP.Primary.Ammo }
SWEP.TIFDef.rate = 0.1500
SWEP.TIFDef.auto = false
SWEP.TIFDef.reload_time = 1.60
SWEP.TIFDef.mag = nil
SWEP.TIFBaked = { id = "usp", swep = "mg_usugar9", tiers = { "held" } }

SWEP.TIFDef.mw = { fire = "wpn_pi_usugar9_fire_plr_shot", tailOut = "Atmo_Pistol.Outside", tailIn = "Atmo_Pistol.Inside", reload = { { 0, "MW19_P320.Reload_Start" }, { 0.135802, "MW19_P320.Magout" }, { 0.37037, "MW19_P320.Maginsert" }, { 0.423868, "MW19_P320.Magin" }, { 0.493827, "MW19_P320.Reload_End" } }, reloadEmpty = { { 0.0357143, "ps_wfoly_plr_sm_mpapa5_reload_empty_01" }, { 0.0714286, "ps_wfoly_plr_sm_mpapa5_reload_empty_02" }, { 0.190357, "ps_wfoly_plr_sm_mpapa5_reload_empty_03" }, { 0.25, "ps_wfoly_plr_sm_mpapa5_reload_empty_04" }, { 0.559643, "ps_wfoly_plr_sm_mpapa5_reload_empty_05" }, { 0.631071, "ps_wfoly_plr_sm_mpapa5_reload_empty_055" }, { 0.654643, "ps_wfoly_plr_sm_mpapa5_reload_empty_06" }, { 0.75, "ps_wfoly_plr_sm_mpapa5_reload_empty_07" }, { 0.881071, "ps_wfoly_plr_sm_mpapa5_reload_empty_08" } } }
TIF.Rig.RegisterWeaponDef(SWEP)
