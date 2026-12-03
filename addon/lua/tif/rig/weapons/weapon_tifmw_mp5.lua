local base = TIF.Rig.WeaponBases and TIF.Rig.WeaponBases["smg"]
if not base then return end
local SWEP = table.Copy(base)
SWEP.ClassName = "weapon_tifmw_mp5"
SWEP.PrintName = "MP5"
SWEP.Category = "TIF MW guns"
SWEP.WorldModel = "models/tif_guns/mp5.mdl"

SWEP.Primary = { ClipSize = 30, DefaultClip = 30, Automatic = true, Ammo = SWEP.Primary and SWEP.Primary.Ammo }
SWEP.TIFDef.rate = 0.0750
SWEP.TIFDef.auto = true
SWEP.TIFDef.reload_time = 2.30
SWEP.TIFDef.mag = nil
SWEP.TIFBaked = { id = "mp5", swep = "mg_mpapa5", tiers = { "infantry", "police" } }

SWEP.TIFDef.mw = { fire = "weap_mpapa5_fire_plr_lfe", tailOut = "Atmo_SMG.Outside", tailIn = "Atmo_SMG.Inside", reload = { { 0.011, "ps_wfoly_plr_sm_mpapa5_reload_01" }, { 0.0666667, "ps_wfoly_plr_sm_mpapa5_reload_02" }, { 0.255667, "ps_wfoly_plr_sm_mpapa5_reload_03" }, { 0.333333, "ps_wfoly_plr_sm_mpapa5_reload_04" }, { 0.389, "ps_wfoly_plr_sm_mpapa5_reload_05" }, { 0.522333, "ps_wfoly_plr_sm_mpapa5_reload_06" }, { 0.589, "ps_wfoly_plr_sm_mpapa5_reload_065" }, { 0.644333, "ps_wfoly_plr_sm_mpapa5_reload_07" }, { 0.766667, "ps_wfoly_plr_sm_mpapa5_reload_08" }, { 0.777667, "ps_wfoly_plr_sm_mpapa5_reload_09" }, { 0.855667, "ps_wfoly_plr_sm_mpapa5_reload_10" } }, reloadEmpty = { { 0.0337838, "ps_wfoly_plr_sm_mpapa5_reload_empty_01" }, { 0.0675676, "ps_wfoly_plr_sm_mpapa5_reload_empty_02" }, { 0.180068, "ps_wfoly_plr_sm_mpapa5_reload_empty_03" }, { 0.236486, "ps_wfoly_plr_sm_mpapa5_reload_empty_04" }, { 0.529392, "ps_wfoly_plr_sm_mpapa5_reload_empty_05" }, { 0.596959, "ps_wfoly_plr_sm_mpapa5_reload_empty_055" }, { 0.619257, "ps_wfoly_plr_sm_mpapa5_reload_empty_06" }, { 0.709459, "ps_wfoly_plr_sm_mpapa5_reload_empty_07" }, { 0.833446, "ps_wfoly_plr_sm_mpapa5_reload_empty_08" } } }

SWEP.TIFBaked.hold = { jgun = { t = { 0.8213, -3.0818, -11.306 } }, fingers = { ["ValveBiped.Bip01_L_Finger0"] = { 0.57309, 0.67338, 0.46704, -0.35142, -0.31292, 0.88238, 0.74032, -0.66981, 0.05731 }, ["ValveBiped.Bip01_L_Finger01"] = { 0.84013, -0.3259, -0.43356, 0.37426, 0.92688, 0.02849, 0.39257, -0.1862, 0.90068 }, ["ValveBiped.Bip01_L_Finger02"] = { 0.99521, -0.08958, 0.03906, 0.08976, 0.99596, -0.00285, -0.03864, 0.00634, 0.99923 }, ["ValveBiped.Bip01_L_Finger1"] = { 0.91458, 0.18541, 0.35939, -0.21099, 0.97693, 0.03292, -0.345, -0.10593, 0.93261 }, ["ValveBiped.Bip01_L_Finger11"] = { 0.47171, 0.87869, -0.07338, -0.87808, 0.47571, 0.05177, 0.0804, 0.04002, 0.99596 }, ["ValveBiped.Bip01_L_Finger12"] = { 0.9221, 0.38681, -0.0103, -0.38683, 0.92215, 3e-05, 0.00951, 0.00396, 0.99995 }, ["ValveBiped.Bip01_L_Finger2"] = { 0.60925, 0.61494, 0.50065, -0.77162, 0.60529, 0.19552, -0.18281, -0.50543, 0.84328 }, ["ValveBiped.Bip01_L_Finger21"] = { 0.32207, 0.9463, -0.02797, -0.94603, 0.32282, 0.02849, 0.03599, 0.01729, 0.9992 }, ["ValveBiped.Bip01_L_Finger22"] = { 0.99775, 0.06663, 0.00755, -0.06663, 0.99778, 0.00023, -0.00752, -0.00073, 0.99997 }, ["ValveBiped.Bip01_L_Finger3"] = { 0.34945, 0.69212, 0.63155, -0.93301, 0.19527, 0.30226, 0.08588, -0.69486, 0.714 }, ["ValveBiped.Bip01_L_Finger31"] = { 0.5602, 0.82791, 0.02732, -0.82784, 0.56071, -0.01687, -0.02928, -0.01317, 0.99948 }, ["ValveBiped.Bip01_L_Finger32"] = { 0.99076, -0.13524, -0.01021, 0.13521, 0.99081, -0.00387, 0.01064, 0.00245, 0.99994 }, ["ValveBiped.Bip01_L_Finger4"] = { 0.09212, 0.48699, 0.86854, -0.95372, -0.20757, 0.21754, 0.28622, -0.84838, 0.44533 }, ["ValveBiped.Bip01_L_Finger41"] = { 0.78048, 0.60062, 0.17351, -0.59095, 0.79934, -0.10878, -0.20403, -0.01764, 0.97881 }, ["ValveBiped.Bip01_L_Finger42"] = { 0.95052, -0.27762, -0.1394, 0.2751, 0.96069, -0.03743, 0.14431, -0.00277, 0.98953 } }, fingerPose = "sm_mpapa5_l" }
TIF.Rig.RegisterWeaponDef(SWEP)
