local base = TIF.Rig.WeaponBases and TIF.Rig.WeaponBases["rifle"]
if not base then return end
local SWEP = table.Copy(base)
SWEP.ClassName = "weapon_tifmw_kilo_sof"
SWEP.PrintName = "KILO SOF"
SWEP.Category = "TIF MW guns"
SWEP.WorldModel = "models/tif_guns/kilo_sof.mdl"

SWEP.Primary = { ClipSize = 30, DefaultClip = 30, Automatic = true, Ammo = SWEP.Primary and SWEP.Primary.Ammo }
SWEP.TIFDef.rate = 0.0800
SWEP.TIFDef.auto = true
SWEP.TIFDef.reload_time = 2.40
SWEP.TIFDef.mag = nil
SWEP.TIFBaked = { id = "kilo_sof", swep = "mg_kilo433", tiers = { "sof" } }
SWEP.MWA_Suppressed = true

SWEP.TIFDef.mw = { fire = "mw19_kilo433.fire.s", tailOut = "Atmo_AR_Sup.Outside", tailIn = "Atmo_AR_Sup.Inside", reload = { { 0.125, "wfoly_plr_ar_kilo433_reload_02" }, { 0.275, "wfoly_plr_ar_kilo433_reload_01" }, { 0.275, "wfoly_plr_ar_kilo433_reload_03" }, { 0.291667, "wfoly_plr_ar_kilo433_reload_04" }, { 0.470833, "wfoly_plr_ar_kilo433_reload_05" }, { 0.595833, "wfoly_plr_ar_kilo433_reload_055" }, { 0.691667, "wfoly_plr_ar_kilo433_reload_06" }, { 0.8875, "wfoly_plr_ar_kilo433_reload_07" } }, reloadEmpty = { { 0.0253846, "wfoly_plr_ar_kilo433_reload_empty_01" }, { 0.176923, "wfoly_plr_ar_kilo433_reload_empty_02" }, { 0.319231, "wfoly_plr_ar_kilo433_reload_empty_03" }, { 0.423077, "wfoly_plr_ar_kilo433_reload_empty_04" }, { 0.538462, "wfoly_plr_ar_kilo433_reload_empty_045" }, { 0.653846, "wfoly_plr_ar_kilo433_reload_empty_05" }, { 0.742308, "wfoly_plr_ar_kilo433_reload_empty_06" }, { 0.923077, "wfoly_plr_ar_kilo433_reload_empty_07" } } }

SWEP.TIFBaked.hold = { jgun = { t = { 0.2976, -2.3813, -11.6395 } }, fingers = { ["ValveBiped.Bip01_L_Finger0"] = { 0.1613, 0.72261, 0.67218, -0.50065, -0.52704, 0.68672, 0.85049, -0.44729, 0.27676 }, ["ValveBiped.Bip01_L_Finger01"] = { 0.71353, -0.5907, -0.37676, 0.62112, 0.78213, -0.04994, 0.32418, -0.19838, 0.92496 }, ["ValveBiped.Bip01_L_Finger02"] = { 0.95611, -0.263, -0.12916, 0.222, 0.93793, -0.26647, 0.19123, 0.2261, 0.95515 }, ["ValveBiped.Bip01_L_Finger1"] = { 0.72169, 0.54564, 0.42596, -0.48748, 0.8375, -0.24689, -0.49146, -0.02947, 0.8704 }, ["ValveBiped.Bip01_L_Finger11"] = { 0.55038, 0.83202, -0.06953, -0.83144, 0.55377, 0.04524, 0.07614, 0.03291, 0.99655 }, ["ValveBiped.Bip01_L_Finger12"] = { 0.72204, 0.69073, -0.03934, -0.69097, 0.72282, 0.00936, 0.0349, 0.02043, 0.99918 }, ["ValveBiped.Bip01_L_Finger2"] = { 0.11203, 0.83972, 0.53134, -0.97598, 0.19353, -0.10007, -0.18686, -0.50736, 0.84123 }, ["ValveBiped.Bip01_L_Finger21"] = { 0.49527, 0.86836, -0.02554, -0.86811, 0.49582, 0.02336, 0.03295, 0.0106, 0.9994 }, ["ValveBiped.Bip01_L_Finger22"] = { 0.9885, 0.15115, 0.005, -0.15115, 0.98851, -0.00035, -0.00499, -0.00041, 0.99999 }, ["ValveBiped.Bip01_L_Finger3"] = { -0.22026, 0.77029, 0.59845, -0.97146, -0.22859, -0.06331, 0.08804, -0.59532, 0.79865 }, ["ValveBiped.Bip01_L_Finger31"] = { 0.75762, 0.65233, 0.02169, -0.65228, 0.75791, -0.01039, -0.02321, -0.00628, 0.99971 }, ["ValveBiped.Bip01_L_Finger32"] = { 0.89033, 0.45524, 0.00792, -0.45523, 0.89037, -0.00339, -0.00859, -0.00059, 0.99996 }, ["ValveBiped.Bip01_L_Finger4"] = { -0.46905, 0.4461, 0.76222, -0.86209, -0.41873, -0.28543, 0.19183, -0.79098, 0.58099 }, ["ValveBiped.Bip01_L_Finger41"] = { 0.88468, 0.44796, 0.12913, -0.44138, 0.89398, -0.07736, -0.15009, 0.01145, 0.98861 }, ["ValveBiped.Bip01_L_Finger42"] = { 0.97378, 0.22747, 0.00055, -0.22747, 0.97378, -0.00116, -0.0008, 0.001, 1 } }, fingerPose = "ar_kilo433_l" }
TIF.Rig.RegisterWeaponDef(SWEP)
