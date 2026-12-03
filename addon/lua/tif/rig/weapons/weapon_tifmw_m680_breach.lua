local base = TIF.Rig.WeaponBases and TIF.Rig.WeaponBases["shotgun"]
if not base then return end
local SWEP = table.Copy(base)
SWEP.ClassName = "weapon_tifmw_m680_breach"
SWEP.PrintName = "M680 BREACH"
SWEP.Category = "TIF MW guns"
SWEP.WorldModel = "models/tif_guns/m680_breach.mdl"

SWEP.Primary = { ClipSize = 7, DefaultClip = 7, Automatic = false, Ammo = SWEP.Primary and SWEP.Primary.Ammo }
SWEP.TIFDef.rate = 0.8000
SWEP.TIFDef.auto = false
SWEP.TIFDef.reload_time = 2.40
SWEP.TIFDef.mag = nil
SWEP.TIFBaked = { id = "m680_breach", swep = "mg_romeo870", tiers = { "breacher" } }

SWEP.TIFDef.mw = { fire = "weap_romeo870_fire_plr_lfe", tailOut = "Atmo_Shotgun.Outside", tailIn = "Atmo_LMG.Inside", reload = { { 0.0542857, "ps_wfoly_plr_sh_romeo871_caldb_reload_01" }, { 0.272245, "ps_wfoly_plr_sh_romeo871_caldb_reload_02" }, { 0.462449, "ps_wfoly_plr_sh_romeo871_caldb_reload_03" }, { 0.625714, "ps_wfoly_plr_sh_romeo871_caldb_reload_04" }, { 0.802857, "ps_wfoly_plr_sh_romeo871_caldb_reload_05" }, { 0.857143, "ps_wfoly_plr_sh_romeo871_caldb_reload_06" } }, reloadEmpty = { { 0, "ps_wfoly_plr_sh_romeo872_caldb_reload_empty_01" }, { 0.114687, "ps_wfoly_plr_sh_romeo872_caldb_reload_empty_02" }, { 0.260312, "ps_wfoly_plr_sh_romeo872_caldb_reload_empty_03" }, { 0.4375, "ps_wfoly_plr_sh_romeo872_caldb_reload_empty_04" }, { 0.53125, "ps_wfoly_plr_sh_romeo872_caldb_reload_empty_05" }, { 0.6875, "ps_wfoly_plr_sh_romeo872_caldb_reload_empty_06" }, { 0.78125, "ps_wfoly_plr_sh_romeo872_caldb_reload_empty_07" }, { 0.9375, "ps_wfoly_plr_sh_romeo872_caldb_reload_empty_08" } } }

SWEP.TIFBaked.hold = { jgun = { t = { -0.9652, -2.6831, -10.5567 } }, fingers = { ["ValveBiped.Bip01_L_Finger0"] = { 0.65972, 0.715, 0.23141, -0.36863, 0.03955, 0.92873, 0.65489, -0.698, 0.28966 }, ["ValveBiped.Bip01_L_Finger01"] = { 0.70789, -0.60475, -0.36493, 0.6902, 0.70201, 0.1755, 0.15005, -0.37611, 0.91435 }, ["ValveBiped.Bip01_L_Finger02"] = { 0.96245, 0.24506, -0.11674, -0.25344, 0.96529, -0.06308, 0.09723, 0.0903, 0.99116 }, ["ValveBiped.Bip01_L_Finger1"] = { 0.67897, 0.37463, 0.6314, -0.41601, 0.90494, -0.08957, -0.60493, -0.20185, 0.77027 }, ["ValveBiped.Bip01_L_Finger11"] = { 0.57379, 0.81623, -0.06735, -0.81538, 0.57704, 0.04669, 0.07697, 0.02812, 0.99664 }, ["ValveBiped.Bip01_L_Finger12"] = { 0.77639, 0.6291, -0.03807, -0.62944, 0.77704, 0.00379, 0.03197, 0.02102, 0.99927 }, ["ValveBiped.Bip01_L_Finger2"] = { 0.45277, 0.60625, 0.65381, -0.79307, 0.60893, -0.01543, -0.40748, -0.51153, 0.75651 }, ["ValveBiped.Bip01_L_Finger21"] = { 0.21043, 0.97619, -0.05263, -0.97589, 0.21295, 0.04787, 0.05794, 0.04128, 0.99747 }, ["ValveBiped.Bip01_L_Finger22"] = { 0.96837, 0.24951, 0.00188, -0.24951, 0.96837, -0.00074, -0.002, 0.00025, 1 }, ["ValveBiped.Bip01_L_Finger3"] = { 0.17858, 0.68738, 0.704, -0.9769, 0.20921, 0.04354, -0.11736, -0.69551, 0.70886 }, ["ValveBiped.Bip01_L_Finger31"] = { 0.46322, 0.88576, 0.02917, -0.88569, 0.46385, -0.02004, -0.03128, -0.01655, 0.99937 }, ["ValveBiped.Bip01_L_Finger32"] = { 0.9419, 0.33588, 0.00407, -0.33587, 0.9419, -0.00256, -0.00469, 0.00104, 0.99999 }, ["ValveBiped.Bip01_L_Finger4"] = { -0.08165, 0.53273, 0.84234, -0.92983, -0.34499, 0.12805, 0.35882, -0.77278, 0.52351 }, ["ValveBiped.Bip01_L_Finger41"] = { 0.86431, 0.48322, 0.13955, -0.47544, 0.87546, -0.08679, -0.16411, 0.00866, 0.9864 }, ["ValveBiped.Bip01_L_Finger42"] = { 0.95357, 0.30033, 0.02227, -0.30036, 0.95382, -0.00202, -0.02185, -0.00476, 0.99975 } }, fingerPose = "sh_romeo870_l" }
TIF.Rig.RegisterWeaponDef(SWEP)
