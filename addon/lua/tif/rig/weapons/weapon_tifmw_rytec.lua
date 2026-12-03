local base = TIF.Rig.WeaponBases and TIF.Rig.WeaponBases["marksman"]
if not base then return end
local SWEP = table.Copy(base)
SWEP.ClassName = "weapon_tifmw_rytec"
SWEP.PrintName = "RYTEC"
SWEP.Category = "TIF MW guns"
SWEP.WorldModel = "models/tif_guns/rytec.mdl"

SWEP.Primary = { ClipSize = 5, DefaultClip = 5, Automatic = false, Ammo = SWEP.Primary and SWEP.Primary.Ammo }
SWEP.TIFDef.rate = 0.9231
SWEP.TIFDef.auto = false
SWEP.TIFDef.reload_time = 2.20
SWEP.TIFDef.semi = "heavy"
SWEP.TIFDef.mag = nil
SWEP.TIFBaked = { id = "rytec", swep = "mg_xmike109", tiers = { "infantry", "sof" } }

SWEP.TIFDef.mw = { fire = "weap_xmike109_fire_plr", tailOut = "Atmo_Sniper3.Outside", tailIn = "Atmo_Shotgun.Inside", reload = { { 0, "wfoly_plr_sn_xmike109_reload_01" }, { 0.204545, "wfoly_plr_sn_xmike109_reload_02" }, { 0.318182, "wfoly_plr_sn_xmike109_reload_03" }, { 0.537955, "wfoly_plr_sn_xmike109_reload_04" }, { 0.651591, "wfoly_plr_sn_xmike109_reload_05" }, { 0.704545, "wfoly_plr_sn_xmike109_reload_055" }, { 0.810682, "wfoly_plr_sn_xmike109_reload_06" } }, reloadEmpty = { { 0.006, "wfoly_plr_sn_xmike109_reload_empty_01" }, { 0.181818, "wfoly_plr_sn_xmike109_reload_empty_02" }, { 0.260545, "wfoly_plr_sn_xmike109_reload_empty_03" }, { 0.4, "wfoly_plr_sn_xmike109_reload_empty_04" }, { 0.503091, "wfoly_plr_sn_xmike109_reload_empty_05" }, { 0.581818, "wfoly_plr_sn_xmike109_reload_empty_055" }, { 0.666727, "wfoly_plr_sn_xmike109_reload_empty_06" }, { 0.775818, "wfoly_plr_sn_xmike109_reload_empty_07" }, { 0.872727, "wfoly_plr_sn_xmike109_reload_empty_08" }, { 0.927273, "wfoly_plr_sn_xmike109_reload_empty_09" } } }

SWEP.TIFBaked.hold = { jgun = { t = { -0.7648, -1.806, -11.6516 } }, fingers = { ["ValveBiped.Bip01_L_Finger0"] = { 0.72382, 0.68982, -0.01509, -0.26816, 0.30139, 0.91502, 0.63575, -0.65826, 0.40313 }, ["ValveBiped.Bip01_L_Finger01"] = { 0.87705, -0.43458, -0.20476, 0.47585, 0.84443, 0.24599, 0.066, -0.31318, 0.9474 }, ["ValveBiped.Bip01_L_Finger02"] = { 0.98248, 0.17353, 0.06801, -0.17083, 0.98433, -0.04366, -0.07452, 0.03127, 0.99673 }, ["ValveBiped.Bip01_L_Finger1"] = { 0.78397, 0.13742, 0.6054, -0.23893, 0.96686, 0.08994, -0.57298, -0.21516, 0.79082 }, ["ValveBiped.Bip01_L_Finger11"] = { 0.72092, 0.6906, -0.05779, -0.69012, 0.72302, 0.03112, 0.06328, 0.01745, 0.99784 }, ["ValveBiped.Bip01_L_Finger12"] = { 0.95488, 0.29699, -0.00229, -0.29699, 0.95488, -0.00062, 0.002, 0.00127, 1 }, ["ValveBiped.Bip01_L_Finger2"] = { 0.6527, 0.41123, 0.6363, -0.63528, 0.75469, 0.1639, -0.41281, -0.5112, 0.75383 }, ["ValveBiped.Bip01_L_Finger21"] = { 0.31179, 0.94974, -0.0281, -0.94946, 0.31256, 0.02888, 0.03621, 0.01767, 0.99919 }, ["ValveBiped.Bip01_L_Finger22"] = { 0.97916, 0.20306, 0.0034, -0.20306, 0.97917, -0.0006, -0.00345, -0.0001, 0.99999 }, ["ValveBiped.Bip01_L_Finger3"] = { 0.62966, 0.53017, 0.56785, -0.75835, 0.5781, 0.30116, -0.16861, -0.62026, 0.76606 }, ["ValveBiped.Bip01_L_Finger31"] = { 0.39799, 0.91689, 0.03019, -0.91682, 0.39869, -0.02211, -0.03231, -0.01887, 0.9993 }, ["ValveBiped.Bip01_L_Finger32"] = { 0.90997, 0.41462, 0.00659, -0.4146, 0.91, -0.00304, -0.00726, 3e-05, 0.99997 }, ["ValveBiped.Bip01_L_Finger4"] = { 0.52592, 0.42993, 0.73387, -0.8484, 0.20414, 0.4884, 0.06016, -0.87948, 0.47211 }, ["ValveBiped.Bip01_L_Finger41"] = { 0.64307, 0.73574, 0.2125, -0.72388, 0.67454, -0.14486, -0.24992, -0.06067, 0.96636 }, ["ValveBiped.Bip01_L_Finger42"] = { 0.9911, 0.13019, -0.02782, -0.13031, 0.99147, -0.00251, 0.02726, 0.00611, 0.99961 } }, fingerPose = "sn_xmike109_l" }
TIF.Rig.RegisterWeaponDef(SWEP)
