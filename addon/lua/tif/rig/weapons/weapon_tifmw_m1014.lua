local base = TIF.Rig.WeaponBases and TIF.Rig.WeaponBases["shotgun"]
if not base then return end
local SWEP = table.Copy(base)
SWEP.ClassName = "weapon_tifmw_m1014"
SWEP.PrintName = "M1014"
SWEP.Category = "TIF MW guns"
SWEP.WorldModel = "models/tif_guns/m1014.mdl"

SWEP.Primary = { ClipSize = 7, DefaultClip = 7, Automatic = false, Ammo = SWEP.Primary and SWEP.Primary.Ammo }
SWEP.TIFDef.rate = 0.2500
SWEP.TIFDef.auto = false
SWEP.TIFDef.reload_time = 2.40
SWEP.TIFDef.batch_spread = 0.045
SWEP.TIFDef.mag = nil
SWEP.TIFBaked = { id = "m1014", swep = "mg_iw9_mike1014", tiers = { "held" } }

SWEP.TIFDef.mw = { fire = "weap_mike1014_fire_plr_shot", tailOut = "weap_mike1014_fire_plr_shot_ext", tailIn = "weap_mike1014_fire_plr_shot_int", reload = { { 0.0542857, "ps_wfoly_plr_sh_romeo871_caldb_reload_01" }, { 0.272245, "ps_wfoly_plr_sh_romeo871_caldb_reload_02" }, { 0.462449, "ps_wfoly_plr_sh_romeo871_caldb_reload_03" }, { 0.625714, "ps_wfoly_plr_sh_romeo871_caldb_reload_04" }, { 0.802857, "ps_wfoly_plr_sh_romeo871_caldb_reload_05" }, { 0.857143, "ps_wfoly_plr_sh_romeo871_caldb_reload_06" } }, reloadEmpty = { { 0, "ps_wfoly_plr_sh_romeo872_caldb_reload_empty_01" }, { 0.114687, "ps_wfoly_plr_sh_romeo872_caldb_reload_empty_02" }, { 0.260312, "ps_wfoly_plr_sh_romeo872_caldb_reload_empty_03" }, { 0.4375, "ps_wfoly_plr_sh_romeo872_caldb_reload_empty_04" }, { 0.53125, "ps_wfoly_plr_sh_romeo872_caldb_reload_empty_05" }, { 0.6875, "ps_wfoly_plr_sh_romeo872_caldb_reload_empty_06" }, { 0.78125, "ps_wfoly_plr_sh_romeo872_caldb_reload_empty_07" }, { 0.9375, "ps_wfoly_plr_sh_romeo872_caldb_reload_empty_08" } } }

SWEP.TIFBaked.hold = { jgun = { t = { 0.1527, -2.5329, -10.93 } }, fingers = { ["ValveBiped.Bip01_L_Finger0"] = { 0.41727, 0.64032, 0.64489, -0.12377, -0.66296, 0.73835, 0.90032, -0.38791, -0.19738 }, ["ValveBiped.Bip01_L_Finger01"] = { 0.82721, -0.02923, -0.56113, 0.08719, 0.99323, 0.07679, 0.55508, -0.11245, 0.82416 }, ["ValveBiped.Bip01_L_Finger02"] = { 0.80804, -0.58832, -0.03081, 0.58905, 0.80767, 0.02636, 0.00938, -0.03945, 0.99918 }, ["ValveBiped.Bip01_L_Finger1"] = { 0.82144, 0.23323, 0.52042, -0.35689, 0.92201, 0.15011, -0.44482, -0.30904, 0.84061 }, ["ValveBiped.Bip01_L_Finger11"] = { 0.47997, 0.87499, -0.06337, -0.8728, 0.48356, 0.06621, 0.08858, 0.02353, 0.99579 }, ["ValveBiped.Bip01_L_Finger12"] = { 0.85376, 0.51974, -0.03093, -0.51941, 0.85432, 0.01845, 0.03601, 0.00031, 0.99935 }, ["ValveBiped.Bip01_L_Finger2"] = { 0.37386, 0.67787, 0.63302, -0.9273, 0.2596, 0.26966, 0.01846, -0.68782, 0.72565 }, ["ValveBiped.Bip01_L_Finger21"] = { 0.02472, 0.99919, -0.03171, -0.99817, 0.02642, 0.05434, 0.05513, 0.03031, 0.99802 }, ["ValveBiped.Bip01_L_Finger22"] = { 0.98611, -0.16607, -0.00289, 0.16607, 0.98611, 0.00176, 0.00256, -0.00221, 0.99999 }, ["ValveBiped.Bip01_L_Finger3"] = { -0.01017, 0.67572, 0.73709, -0.89227, -0.33888, 0.29836, 0.4514, -0.65464, 0.60637 }, ["ValveBiped.Bip01_L_Finger31"] = { 0.70629, 0.70778, 0.01411, -0.70787, 0.70633, 0.00231, -0.00833, -0.01162, 0.9999 }, ["ValveBiped.Bip01_L_Finger32"] = { 0.99328, -0.11266, -0.02637, 0.1127, 0.99363, 0.0002, 0.02618, -0.00317, 0.99965 }, ["ValveBiped.Bip01_L_Finger4"] = { -0.00444, 0.45461, 0.89068, -0.87348, -0.4354, 0.21787, 0.48684, -0.77702, 0.39902 }, ["ValveBiped.Bip01_L_Finger41"] = { 0.76676, 0.61978, 0.16715, -0.61237, 0.78433, -0.09914, -0.19255, -0.02634, 0.98093 }, ["ValveBiped.Bip01_L_Finger42"] = { 0.95561, -0.25284, -0.15123, 0.25122, 0.96746, -0.0301, 0.15392, -0.00923, 0.98804 } }, fingerPose = "ar_akilo47_l" }
TIF.Rig.RegisterWeaponDef(SWEP)
