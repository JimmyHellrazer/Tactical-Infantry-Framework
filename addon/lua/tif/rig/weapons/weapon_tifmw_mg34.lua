local base = TIF.Rig.WeaponBases and TIF.Rig.WeaponBases["lmg"]
if not base then return end
local SWEP = table.Copy(base)
SWEP.ClassName = "weapon_tifmw_mg34"
SWEP.PrintName = "MG34"
SWEP.Category = "TIF MW guns"
SWEP.WorldModel = "models/tif_guns/mg34.mdl"

SWEP.Primary = { ClipSize = 50, DefaultClip = 50, Automatic = true, Ammo = SWEP.Primary and SWEP.Primary.Ammo }
SWEP.TIFDef.rate = 0.0667
SWEP.TIFDef.auto = true
SWEP.TIFDef.reload_time = 3.60
SWEP.TIFDef.mag = nil
SWEP.TIFBaked = { id = "mg34", swep = "mg_mgolf34", tiers = { "rebel" } }

SWEP.TIFDef.mw = { fire = "weap_mgolf34_fire_plr", tailOut = "Atmo_LMG.Outside", tailIn = "Atmo_LMG.Inside" }

SWEP.TIFBaked.hold = { jgun = { t = { -1.5753, -1.9206, -10.703 } }, fingers = { ["ValveBiped.Bip01_L_Finger0"] = { 0.62622, 0.69932, 0.34466, -0.36632, -0.12632, 0.92188, 0.68823, -0.70356, 0.17707 }, ["ValveBiped.Bip01_L_Finger01"] = { 0.77136, -0.44265, -0.45724, 0.54801, 0.82729, 0.12361, 0.32356, -0.34592, 0.88071 }, ["ValveBiped.Bip01_L_Finger02"] = { 0.99886, -0.00644, 0.04726, 0.00675, 0.99996, -0.00645, -0.04722, 0.00676, 0.99886 }, ["ValveBiped.Bip01_L_Finger1"] = { 0.75878, 0.39791, 0.51568, -0.45608, 0.8898, -0.01552, -0.46503, -0.22342, 0.85664 }, ["ValveBiped.Bip01_L_Finger11"] = { 0.5252, 0.84802, -0.07088, -0.84744, 0.52878, 0.04728, 0.07758, 0.03524, 0.99636 }, ["ValveBiped.Bip01_L_Finger12"] = { 0.92805, 0.3722, -0.01384, -0.37226, 0.92812, -0.00265, 0.01186, 0.00761, 0.9999 }, ["ValveBiped.Bip01_L_Finger2"] = { 0.3992, 0.63314, 0.66315, -0.86853, 0.49287, 0.05227, -0.29375, -0.59684, 0.74666 }, ["ValveBiped.Bip01_L_Finger21"] = { 0.1163, 0.99277, -0.02954, -0.99249, 0.1173, 0.03474, 0.03795, 0.02527, 0.99896 }, ["ValveBiped.Bip01_L_Finger22"] = { 0.95835, -0.28505, 0.01739, 0.28501, 0.95851, 0.00491, -0.01807, 0.00025, 0.99984 }, ["ValveBiped.Bip01_L_Finger3"] = { 0.17343, 0.68216, 0.71034, -0.98382, 0.15293, 0.09333, -0.04496, -0.71503, 0.69764 }, ["ValveBiped.Bip01_L_Finger31"] = { 0.36768, 0.92945, 0.03055, -0.92937, 0.36841, -0.02315, -0.03278, -0.01988, 0.99927 }, ["ValveBiped.Bip01_L_Finger32"] = { 0.99232, -0.12333, -0.00981, 0.12329, 0.99236, -0.00375, 0.01019, 0.00252, 0.99994 }, ["ValveBiped.Bip01_L_Finger4"] = { -0.21038, 0.41293, 0.88613, -0.9228, -0.38313, -0.04055, 0.32276, -0.82626, 0.46165 }, ["ValveBiped.Bip01_L_Finger41"] = { 0.93394, 0.34339, 0.09922, -0.33785, 0.9387, -0.0686, -0.1167, 0.03055, 0.9927 }, ["ValveBiped.Bip01_L_Finger42"] = { 0.99547, 0.08606, -0.04046, -0.08629, 0.99626, -0.00402, 0.03996, 0.0075, 0.99917 } }, fingerPose = "lm_mgolf34_l" }
TIF.Rig.RegisterWeaponDef(SWEP)
