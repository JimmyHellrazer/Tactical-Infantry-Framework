local base = TIF.Rig.WeaponBases and TIF.Rig.WeaponBases["rifle"]
if not base then return end
local SWEP = table.Copy(base)
SWEP.ClassName = "weapon_tifmw_famas"
SWEP.PrintName = "FAMAS"
SWEP.Category = "TIF MW guns"
SWEP.WorldModel = "models/tif_guns/famas.mdl"

SWEP.Primary = { ClipSize = 25, DefaultClip = 25, Automatic = true, Ammo = SWEP.Primary and SWEP.Primary.Ammo }
SWEP.TIFDef.rate = 0.0667
SWEP.TIFDef.auto = true
SWEP.TIFDef.reload_time = 2.40
SWEP.TIFDef.mag = nil
SWEP.TIFBaked = { id = "famas", swep = "mg_falpha", tiers = { "held" } }

SWEP.TIFDef.mw = { fire = "mw19.falpha.fire", tailOut = "Atmo_AR.Outside", tailIn = "Atmo_AR.Inside", reload = { { 0.0143478, "wfoly_plr_ar_falpha_reload_01" }, { 0.286957, "wfoly_plr_ar_falpha_reload_02" }, { 0.504348, "wfoly_plr_ar_falpha_reload_03" }, { 0.621739, "wfoly_plr_ar_falpha_reload_04" }, { 0.765217, "wfoly_plr_ar_falpha_reload_05" } }, reloadEmpty = { { 0, "wfoly_plr_ar_falpha_reload_empty_01" }, { 0.117857, "wfoly_plr_ar_falpha_reload_empty_02" }, { 0.45, "wfoly_plr_ar_falpha_reload_empty_03" }, { 0.735714, "wfoly_plr_ar_falpha_reload_empty_04" } } }

SWEP.TIFBaked.hold = { jgun = { t = { 1.752, -2.7155, -11.0862 } }, fingers = { ["ValveBiped.Bip01_L_Finger0"] = { 0.69697, 0.65557, 0.29061, -0.20527, -0.2059, 0.9568, 0.68709, -0.72652, -0.00894 }, ["ValveBiped.Bip01_L_Finger01"] = { 0.86299, -0.36018, -0.35429, 0.44056, 0.87975, 0.17874, 0.24731, -0.31033, 0.9179 }, ["ValveBiped.Bip01_L_Finger02"] = { 0.99874, 0.01112, 0.04895, -0.01078, 0.99992, -0.0073, -0.04903, 0.00676, 0.99877 }, ["ValveBiped.Bip01_L_Finger1"] = { 0.80965, 0.39487, 0.43421, -0.50911, 0.84062, 0.18486, -0.29201, -0.37073, 0.88164 }, ["ValveBiped.Bip01_L_Finger11"] = { 0.95371, 0.29965, -0.02532, -0.29945, 0.95404, 0.01162, 0.02764, -0.0035, 0.99961 }, ["ValveBiped.Bip01_L_Finger12"] = { 0.82354, 0.56661, -0.02704, -0.56672, 0.8239, 0.00403, 0.02456, 0.01201, 0.99963 }, ["ValveBiped.Bip01_L_Finger2"] = { 0.4355, 0.61406, 0.65824, -0.84314, 0.53442, 0.05928, -0.31537, -0.5808, 0.75047 }, ["ValveBiped.Bip01_L_Finger21"] = { 0.04709, 0.99845, -0.02969, -0.99817, 0.04817, 0.03668, 0.03805, 0.02791, 0.99889 }, ["ValveBiped.Bip01_L_Finger22"] = { 0.98216, -0.18746, 0.01479, 0.18743, 0.98227, 0.0033, -0.01515, -0.00047, 0.99989 }, ["ValveBiped.Bip01_L_Finger3"] = { 0.17523, 0.71926, 0.67228, -0.98342, 0.09545, 0.15421, 0.04674, -0.68816, 0.72405 }, ["ValveBiped.Bip01_L_Finger31"] = { 0.46278, 0.886, 0.02914, -0.88592, 0.4634, -0.0201, -0.03131, -0.01651, 0.99937 }, ["ValveBiped.Bip01_L_Finger32"] = { 0.99076, -0.13524, -0.01021, 0.13521, 0.99081, -0.00387, 0.01064, 0.00245, 0.99994 }, ["ValveBiped.Bip01_L_Finger4"] = { -0.04914, 0.41887, 0.90672, -0.9593, -0.27256, 0.07392, 0.2781, -0.86618, 0.41521 }, ["ValveBiped.Bip01_L_Finger41"] = { 0.78048, 0.60062, 0.17351, -0.59095, 0.79934, -0.10878, -0.20403, -0.01764, 0.97881 }, ["ValveBiped.Bip01_L_Finger42"] = { 0.95052, -0.27762, -0.1394, 0.2751, 0.96069, -0.03743, 0.14431, -0.00277, 0.98953 } }, fingerPose = "ar_falpha_l" }
TIF.Rig.RegisterWeaponDef(SWEP)
