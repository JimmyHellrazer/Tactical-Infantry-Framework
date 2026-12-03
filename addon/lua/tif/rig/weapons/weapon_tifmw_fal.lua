local base = TIF.Rig.WeaponBases and TIF.Rig.WeaponBases["rifle"]
if not base then return end
local SWEP = table.Copy(base)
SWEP.ClassName = "weapon_tifmw_fal"
SWEP.PrintName = "FAL"
SWEP.Category = "TIF MW guns"
SWEP.WorldModel = "models/tif_guns/fal.mdl"

SWEP.Primary = { ClipSize = 20, DefaultClip = 20, Automatic = false, Ammo = SWEP.Primary and SWEP.Primary.Ammo }
SWEP.TIFDef.rate = 0.0923
SWEP.TIFDef.auto = false
SWEP.TIFDef.reload_time = 2.30
SWEP.TIFDef.semi = "dmr"
SWEP.TIFDef.damage = 33
SWEP.TIFDef.mag = nil
SWEP.TIFBaked = { id = "fal", swep = "mg_falima", tiers = { "rebel", "infantry" } }

SWEP.TIFDef.mw = { fire = "mw19.falima.fire", tailOut = "Atmo_br1.Outside", tailIn = "Atmo_AR.Inside", reload = { { 0.0126923, "wfoly_plr_ar_falima_reload_01" }, { 0.242308, "wfoly_plr_ar_falima_reload_02" }, { 0.280769, "wfoly_plr_ar_falima_reload_03" }, { 0.55, "wfoly_plr_ar_falima_reload_04" }, { 0.576923, "wfoly_plr_ar_falima_reload_05" }, { 0.676923, "wfoly_plr_ar_falima_reload_055" }, { 0.792308, "wfoly_plr_ar_falima_reload_06" } }, reloadEmpty = { { 0, "wfoly_plr_ar_falima_reload_empty_01" }, { 0.133333, "wfoly_plr_ar_falima_reload_empty_02" }, { 0.211594, "wfoly_plr_ar_falima_reload_empty_03" }, { 0.269565, "wfoly_plr_ar_falima_reload_empty_04" }, { 0.472464, "wfoly_plr_ar_falima_reload_empty_05" }, { 0.530435, "wfoly_plr_ar_falima_reload_empty_06" }, { 0.608696, "wfoly_plr_ar_falima_reload_empty_07" }, { 0.637681, "wfoly_plr_ar_falima_reload_empty_08" }, { 0.771014, "wfoly_plr_ar_falima_reload_empty_09" }, { 0.82029, "wfoly_plr_ar_falima_reload_empty_10" }, { 0.857971, "wfoly_plr_ar_falima_reload_empty_11" } } }

SWEP.TIFBaked.hold = { jgun = { t = { -0.2551, -2.9742, -10.8241 } }, fingers = { ["ValveBiped.Bip01_L_Finger0"] = { 0.72873, 0.59787, 0.33393, -0.29846, -0.16159, 0.94064, 0.61634, -0.78514, 0.06068 }, ["ValveBiped.Bip01_L_Finger01"] = { 0.83698, -0.41236, -0.35976, 0.49484, 0.85102, 0.1758, 0.23367, -0.32516, 0.91633 }, ["ValveBiped.Bip01_L_Finger02"] = { 0.99874, 0.01112, 0.04895, -0.01078, 0.99992, -0.0073, -0.04903, 0.00676, 0.99877 }, ["ValveBiped.Bip01_L_Finger1"] = { 0.85257, 0.11423, 0.50998, -0.20416, 0.97108, 0.12379, -0.48109, -0.20966, 0.85123 }, ["ValveBiped.Bip01_L_Finger11"] = { 0.85599, 0.5075, -0.09865, -0.51421, 0.85552, -0.06058, 0.05365, 0.10258, 0.99328 }, ["ValveBiped.Bip01_L_Finger12"] = { 0.94709, 0.32094, -0.00446, -0.32095, 0.9471, -0.0005, 0.00407, 0.00191, 0.99999 }, ["ValveBiped.Bip01_L_Finger2"] = { 0.73307, 0.38286, 0.56216, -0.60904, 0.73745, 0.29196, -0.30278, -0.5564, 0.77378 }, ["ValveBiped.Bip01_L_Finger21"] = { 0.53293, 0.84579, -0.02487, -0.84555, 0.53343, 0.02233, 0.03216, 0.00913, 0.99944 }, ["ValveBiped.Bip01_L_Finger22"] = { 0.96726, 0.25378, 0.00178, -0.25378, 0.96726, -0.00083, -0.00194, 0.00035, 1 }, ["ValveBiped.Bip01_L_Finger3"] = { 0.5216, 0.57974, 0.62597, -0.84962, 0.41995, 0.31903, -0.07792, -0.69824, 0.71161 }, ["ValveBiped.Bip01_L_Finger31"] = { 0.51033, 0.85951, 0.0283, -0.85944, 0.5109, -0.01855, -0.0304, -0.01486, 0.99943 }, ["ValveBiped.Bip01_L_Finger32"] = { 0.96695, 0.25496, 0.00152, -0.25495, 0.96695, -0.00229, -0.00205, 0.00182, 1 }, ["ValveBiped.Bip01_L_Finger4"] = { 0.38474, 0.37859, 0.84181, -0.91954, 0.0781, 0.38515, 0.08007, -0.92226, 0.37818 }, ["ValveBiped.Bip01_L_Finger41"] = { 0.68395, 0.70087, 0.20246, -0.68959, 0.71168, -0.13409, -0.23806, -0.0479, 0.97007 }, ["ValveBiped.Bip01_L_Finger42"] = { 0.99557, -0.05109, -0.07888, 0.05028, 0.99866, -0.01221, 0.0794, 0.00819, 0.99681 } }, fingerPose = "ar_falima_l" }
TIF.Rig.RegisterWeaponDef(SWEP)
