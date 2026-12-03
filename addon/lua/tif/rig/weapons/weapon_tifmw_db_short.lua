local base = TIF.Rig.WeaponBases and TIF.Rig.WeaponBases["shotgun"]
if not base then return end
local SWEP = table.Copy(base)
SWEP.ClassName = "weapon_tifmw_db_short"
SWEP.PrintName = "DB SHORT"
SWEP.Category = "TIF MW guns"
SWEP.WorldModel = "models/tif_guns/db_short.mdl"

SWEP.Primary = { ClipSize = 2, DefaultClip = 2, Automatic = false, Ammo = SWEP.Primary and SWEP.Primary.Ammo }
SWEP.TIFDef.rate = 0.2500
SWEP.TIFDef.auto = false
SWEP.TIFDef.reload_time = 1.60
SWEP.TIFDef.mag = nil
SWEP.TIFDef.batch_spread = 0.06
SWEP.TIFBaked = { id = "db_short", swep = "mg_charlie725", tiers = { "rebel" } }

SWEP.TIFDef.mw = { fire = "mw19.charlie725.fire", tailOut = "Atmo_Sniper.Outside", tailIn = "Atmo_Shotgun.Inside", reload = { { 0, "wfoly_plr_sh_charlie725_reload_01" }, { 0.0816327, "wfoly_plr_sh_charlie725_reload_02" }, { 0.231429, "wfoly_plr_sh_charlie725_reload_03" }, { 0.517143, "wfoly_plr_sh_charlie725_reload_04" }, { 0.707347, "wfoly_plr_sh_charlie725_reload_05" }, { 0.897959, "wfoly_plr_sh_charlie725_reload_06" } }, reloadEmpty = { { 0, "wfoly_plr_sh_charlie725_reload_empty_01" }, { 0.0740741, "wfoly_plr_sh_charlie725_reload_empty_02" }, { 0.259259, "wfoly_plr_sh_charlie725_reload_empty_03" }, { 0.432222, "wfoly_plr_sh_charlie725_reload_empty_04" }, { 0.555556, "wfoly_plr_sh_charlie725_reload_empty_045" }, { 0.740741, "wfoly_plr_sh_charlie725_reload_empty_05" }, { 0.864074, "wfoly_plr_sh_charlie725_reload_empty_06" } } }

SWEP.TIFBaked.hold = { jgun = { t = { 0.2024, -1.8819, -10.9332 } }, fingers = { ["ValveBiped.Bip01_L_Finger0"] = { 0.65702, 0.71163, 0.24882, -0.26432, -0.09165, 0.96007, 0.70602, -0.69655, 0.12788 }, ["ValveBiped.Bip01_L_Finger01"] = { 0.8135, -0.3689, -0.4496, 0.46759, 0.87456, 0.12848, 0.3458, -0.31475, 0.88394 }, ["ValveBiped.Bip01_L_Finger02"] = { 0.99886, -0.00638, 0.04727, 0.00669, 0.99996, -0.00645, -0.04722, 0.00676, 0.99886 }, ["ValveBiped.Bip01_L_Finger1"] = { 0.77934, 0.34948, 0.52009, -0.39906, 0.91675, -0.01803, -0.4831, -0.1935, 0.85392 }, ["ValveBiped.Bip01_L_Finger11"] = { 0.77206, 0.63333, -0.05308, -0.63289, 0.77378, 0.02675, 0.05801, 0.01294, 0.99823 }, ["ValveBiped.Bip01_L_Finger12"] = { 0.62366, 0.77983, -0.05401, -0.78045, 0.62508, 0.0134, 0.04421, 0.03379, 0.99845 }, ["ValveBiped.Bip01_L_Finger2"] = { 0.3992, 0.63314, 0.66315, -0.86853, 0.49287, 0.05227, -0.29375, -0.59684, 0.74666 }, ["ValveBiped.Bip01_L_Finger21"] = { 0.1882, 0.9817, -0.02921, -0.98142, 0.18911, 0.03255, 0.03748, 0.02254, 0.99904 }, ["ValveBiped.Bip01_L_Finger22"] = { 0.99096, -0.13352, 0.01331, 0.1335, 0.99105, 0.00244, -0.01351, -0.00064, 0.99991 }, ["ValveBiped.Bip01_L_Finger3"] = { 0.17343, 0.68216, 0.71034, -0.98382, 0.15293, 0.09333, -0.04496, -0.71503, 0.69764 }, ["ValveBiped.Bip01_L_Finger31"] = { 0.42291, 0.90568, 0.0298, -0.90561, 0.42358, -0.02135, -0.03196, -0.01795, 0.99933 }, ["ValveBiped.Bip01_L_Finger32"] = { 0.99949, 0.03157, -0.00531, -0.03158, 0.9995, -0.00263, 0.00522, 0.0028, 0.99998 }, ["ValveBiped.Bip01_L_Finger4"] = { -0.21038, 0.41293, 0.88613, -0.9228, -0.38313, -0.04055, 0.32276, -0.82626, 0.46165 }, ["ValveBiped.Bip01_L_Finger41"] = { 0.93683, 0.33602, 0.09711, -0.33061, 0.94133, -0.06778, -0.11419, 0.0314, 0.99296 }, ["ValveBiped.Bip01_L_Finger42"] = { 0.99546, 0.08608, -0.04052, -0.08631, 0.99626, -0.00401, 0.04002, 0.00749, 0.99917 } }, fingerPose = "sh_charlie725_l" }
TIF.Rig.RegisterWeaponDef(SWEP)
