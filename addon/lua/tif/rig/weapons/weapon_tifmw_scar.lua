local base = TIF.Rig.WeaponBases and TIF.Rig.WeaponBases["rifle"]
if not base then return end
local SWEP = table.Copy(base)
SWEP.ClassName = "weapon_tifmw_scar"
SWEP.PrintName = "SCAR"
SWEP.Category = "TIF MW guns"
SWEP.WorldModel = "models/tif_guns/scar.mdl"

SWEP.Primary = { ClipSize = 20, DefaultClip = 20, Automatic = true, Ammo = SWEP.Primary and SWEP.Primary.Ammo }
SWEP.TIFDef.rate = 0.0923
SWEP.TIFDef.auto = true
SWEP.TIFDef.reload_time = 2.10
SWEP.TIFDef.mag = nil
SWEP.TIFBaked = { id = "scar", swep = "mg_scharlie", tiers = { "infantry", "sof" } }

SWEP.TIFDef.mw = { fire = "mw19.scharlie.fire", tailOut = "Atmo_LMG.Outside", tailIn = "Atmo_LMG.Inside", reload = { { 0.0139417, "wfoly_plr_ar_scharlie_reload_01" }, { 0.26616, "wfoly_plr_ar_scharlie_reload_02" }, { 0.477398, "wfoly_plr_ar_scharlie_reload_03" }, { 0.60414, "wfoly_plr_ar_scharlie_reload_035" }, { 0.70131, "wfoly_plr_ar_scharlie_reload_04" } }, reloadEmpty = { { 0.0244444, "wfoly_plr_ar_scharlie_reload_empty_01" }, { 0.133333, "wfoly_plr_ar_scharlie_reload_empty_02" }, { 0.540741, "wfoly_plr_ar_scharlie_reload_empty_03" }, { 0.651852, "wfoly_plr_ar_scharlie_reload_empty_035" }, { 0.8, "wfoly_plr_ar_scharlie_reload_empty_04" }, { 0.825926, "wfoly_plr_ar_scharlie_reload_empty_05" } } }

SWEP.TIFBaked.hold = { jgun = { t = { 0.4293, -2.542, -11.4392 } }, fingers = { ["ValveBiped.Bip01_L_Finger0"] = { 0.56026, 0.78676, 0.25907, -0.41909, -0.00054, 0.90794, 0.71447, -0.61726, 0.32942 }, ["ValveBiped.Bip01_L_Finger01"] = { 0.73964, -0.42612, -0.52092, 0.55679, 0.82224, 0.11797, 0.37805, -0.3773, 0.84541 }, ["ValveBiped.Bip01_L_Finger02"] = { 0.98522, -0.16847, 0.03095, 0.16855, 0.98569, 1e-05, -0.03051, 0.00521, 0.99952 }, ["ValveBiped.Bip01_L_Finger1"] = { 0.78145, 0.10179, 0.61561, -0.25605, 0.95202, 0.16761, -0.56902, -0.2886, 0.77002 }, ["ValveBiped.Bip01_L_Finger11"] = { 0.86605, 0.49821, -0.04184, -0.49787, 0.86705, 0.01897, 0.04573, 0.0044, 0.99894 }, ["ValveBiped.Bip01_L_Finger12"] = { 0.87833, 0.47748, -0.02351, -0.47764, 0.87856, -0.00102, 0.02017, 0.01212, 0.99972 }, ["ValveBiped.Bip01_L_Finger2"] = { 0.68463, 0.16738, 0.70941, -0.49623, 0.81993, 0.28544, -0.53389, -0.54745, 0.64441 }, ["ValveBiped.Bip01_L_Finger21"] = { 0.32306, 0.94596, -0.02796, -0.94569, 0.32381, 0.02846, 0.03598, 0.01725, 0.9992 }, ["ValveBiped.Bip01_L_Finger22"] = { 0.96594, 0.25878, 0.00164, -0.25878, 0.96594, -0.00078, -0.00179, 0.00033, 1 }, ["ValveBiped.Bip01_L_Finger3"] = { 0.6449, 0.34221, 0.68337, -0.68496, 0.65545, 0.31816, -0.33904, -0.67326, 0.6571 }, ["ValveBiped.Bip01_L_Finger31"] = { 0.28133, 0.95909, 0.03152, -0.95902, 0.28216, -0.02592, -0.03375, -0.02293, 0.99917 }, ["ValveBiped.Bip01_L_Finger32"] = { 0.99603, 0.07047, -0.05434, -0.0693, 0.99733, 0.02314, 0.05582, -0.01928, 0.99825 }, ["ValveBiped.Bip01_L_Finger4"] = { 0.37027, 0.26892, 0.88914, -0.92292, -0.00215, 0.38499, 0.10544, -0.96316, 0.2474 }, ["ValveBiped.Bip01_L_Finger41"] = { 0.77727, 0.60445, 0.17458, -0.59474, 0.79642, -0.10954, -0.20525, -0.01868, 0.97853 }, ["ValveBiped.Bip01_L_Finger42"] = { 0.94418, -0.29619, -0.14419, 0.29349, 0.95512, -0.04018, 0.14962, -0.00438, 0.98873 } }, fingerPose = "ar_scharlie_l" }
TIF.Rig.RegisterWeaponDef(SWEP)
