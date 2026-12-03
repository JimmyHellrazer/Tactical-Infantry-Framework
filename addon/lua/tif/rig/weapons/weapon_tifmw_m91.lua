local base = TIF.Rig.WeaponBases and TIF.Rig.WeaponBases["lmg"]
if not base then return end
local SWEP = table.Copy(base)
SWEP.ClassName = "weapon_tifmw_m91"
SWEP.PrintName = "M91"
SWEP.Category = "TIF MW guns"
SWEP.WorldModel = "models/tif_guns/m91.mdl"

SWEP.Primary = { ClipSize = 100, DefaultClip = 100, Automatic = true, Ammo = SWEP.Primary and SWEP.Primary.Ammo }
SWEP.TIFDef.rate = 0.0857
SWEP.TIFDef.auto = true
SWEP.TIFDef.reload_time = 4.20
SWEP.TIFDef.mag = nil
SWEP.TIFBaked = { id = "m91", swep = "mg_kilo121", tiers = { "infantry" } }

SWEP.TIFDef.mw = { fire = "weap_kilo121_fire_plr", tailOut = "Atmo_LMG.Outside", tailIn = "Atmo_LMG.Inside" }

SWEP.TIFBaked.hold = { jgun = { t = { 0.0356, -2.2052, -10.028 } }, fingers = { ["ValveBiped.Bip01_L_Finger0"] = { 0.4613, 0.81812, 0.34335, -0.26031, -0.24515, 0.93388, 0.8482, -0.52018, 0.09987 }, ["ValveBiped.Bip01_L_Finger01"] = { 0.97892, -0.19294, 0.067, 0.19177, 0.98116, 0.02347, -0.07027, -0.01013, 0.99748 }, ["ValveBiped.Bip01_L_Finger02"] = { 0.96721, -0.25301, 0.02193, 0.25303, 0.96746, 0.00225, -0.02179, 0.00337, 0.99976 }, ["ValveBiped.Bip01_L_Finger1"] = { 0.92022, 0.358, -0.15822, -0.36573, 0.93047, -0.02179, 0.13942, 0.07792, 0.98716 }, ["ValveBiped.Bip01_L_Finger11"] = { 0.39467, 0.91564, -0.07643, -0.91499, 0.39925, 0.05817, 0.08377, 0.04698, 0.99538 }, ["ValveBiped.Bip01_L_Finger12"] = { 0.9634, 0.26805, 0.00022, -0.26805, 0.9634, -0.00072, -0.00041, 0.00063, 1 }, ["ValveBiped.Bip01_L_Finger2"] = { 0.37013, 0.92642, -0.06893, -0.92897, 0.36884, -0.03103, -0.00332, 0.07552, 0.99714 }, ["ValveBiped.Bip01_L_Finger21"] = { 0.43223, 0.90137, -0.02662, -0.90111, 0.43285, 0.02526, 0.03429, 0.01307, 0.99933 }, ["ValveBiped.Bip01_L_Finger22"] = { 0.99887, 0.04679, 0.00808, -0.0468, 0.9989, 0.00041, -0.00805, -0.00078, 0.99997 }, ["ValveBiped.Bip01_L_Finger3"] = { 0.10582, 0.96863, 0.22485, -0.99405, 0.09715, 0.04933, 0.02594, -0.22873, 0.97314 }, ["ValveBiped.Bip01_L_Finger31"] = { 0.69739, 0.7163, 0.0238, -0.71624, 0.69774, -0.01239, -0.02548, -0.00841, 0.99964 }, ["ValveBiped.Bip01_L_Finger32"] = { 0.94677, 0.3219, 0.00362, -0.3219, 0.94677, -0.00249, -0.00423, 0.00119, 0.99999 }, ["ValveBiped.Bip01_L_Finger4"] = { 0.07018, 0.75968, 0.6465, -0.99753, 0.05373, 0.04515, -0.00044, -0.64808, 0.76157 }, ["ValveBiped.Bip01_L_Finger41"] = { 0.86078, 0.48897, 0.14129, -0.48111, 0.87227, -0.08767, -0.16611, 0.00748, 0.98608 }, ["ValveBiped.Bip01_L_Finger42"] = { 0.99628, -0.04056, -0.07598, 0.0398, 0.99914, -0.01146, 0.07638, 0.00839, 0.99704 } }, fingerPose = "lm_kilo121_l" }
TIF.Rig.RegisterWeaponDef(SWEP)
