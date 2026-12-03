local base = TIF.Rig.WeaponBases and TIF.Rig.WeaponBases["lmg"]
if not base then return end
local SWEP = table.Copy(base)
SWEP.ClassName = "weapon_tifmw_finn"
SWEP.PrintName = "FINN"
SWEP.Category = "TIF MW guns"
SWEP.WorldModel = "models/tif_guns/finn.mdl"

SWEP.Primary = { ClipSize = 75, DefaultClip = 75, Automatic = true, Ammo = SWEP.Primary and SWEP.Primary.Ammo }
SWEP.TIFDef.rate = 0.0800
SWEP.TIFDef.auto = true
SWEP.TIFDef.reload_time = 3.80
SWEP.TIFDef.mag = nil
SWEP.TIFBaked = { id = "finn", swep = "mg_sierrax", tiers = { "infantry", "sof" } }

SWEP.TIFDef.mw = { fire = "weap_sierrax_fire_plr", tailOut = "Atmo_LMG.Outside", tailIn = "Atmo_LMG.Inside" }

SWEP.TIFBaked.hold = { jgun = { t = { -0.0867, -2.5218, -11.277 } }, fingers = { ["ValveBiped.Bip01_L_Finger0"] = { 0.56719, 0.7334, 0.37473, -0.55357, 0.00261, 0.8328, 0.6098, -0.67979, 0.40747 }, ["ValveBiped.Bip01_L_Finger01"] = { 0.68465, -0.23549, -0.68978, 0.45409, 0.87808, 0.15093, 0.57014, -0.41656, 0.70811 }, ["ValveBiped.Bip01_L_Finger02"] = { 0.98131, 0.1813, 0.06454, -0.18057, 0.98341, -0.01705, -0.06656, 0.00508, 0.99777 }, ["ValveBiped.Bip01_L_Finger1"] = { 0.93539, -0.23172, 0.26711, 0.26113, 0.96199, -0.07992, -0.23843, 0.1445, 0.96035 }, ["ValveBiped.Bip01_L_Finger11"] = { 0.79619, 0.60293, -0.05054, -0.60251, 0.79772, 0.0248, 0.05527, 0.01071, 0.99841 }, ["ValveBiped.Bip01_L_Finger12"] = { 0.70175, 0.70986, -0.06034, -0.70109, 0.70315, 0.11854, 0.12658, -0.04088, 0.99111 }, ["ValveBiped.Bip01_L_Finger2"] = { 0.96878, 0.19582, 0.15208, -0.20533, 0.97744, 0.04943, -0.13897, -0.07911, 0.98713 }, ["ValveBiped.Bip01_L_Finger21"] = { 0.25459, 0.96663, -0.02863, -0.96635, 0.25542, 0.03058, 0.03688, 0.01988, 0.99912 }, ["ValveBiped.Bip01_L_Finger22"] = { 0.88352, 0.46836, -0.00529, -0.46837, 0.88353, -0.00049, 0.00444, 0.00291, 0.99999 }, ["ValveBiped.Bip01_L_Finger3"] = { 0.83405, 0.54516, 0.08464, -0.55165, 0.82226, 0.13992, 0.00668, -0.16339, 0.98654 }, ["ValveBiped.Bip01_L_Finger31"] = { 0.25608, 0.96613, 0.0317, -0.96606, 0.25694, -0.02679, -0.03403, -0.02376, 0.99914 }, ["ValveBiped.Bip01_L_Finger32"] = { 0.86999, 0.47233, 0.14154, -0.48992, 0.86047, 0.13988, -0.05572, -0.19103, 0.98 }, ["ValveBiped.Bip01_L_Finger4"] = { 0.55983, 0.79117, 0.24627, -0.80901, 0.45762, 0.36892, 0.17918, -0.40576, 0.89624 }, ["ValveBiped.Bip01_L_Finger41"] = { 0.6213, 0.75281, 0.2174, -0.7407, 0.65476, -0.15049, -0.25564, -0.06753, 0.96441 }, ["ValveBiped.Bip01_L_Finger42"] = { 0.96549, 0.16498, 0.20154, -0.2262, 0.91472, 0.33484, -0.12911, -0.36888, 0.92047 } }, fingerPose = "lm_sierrax_l" }
TIF.Rig.RegisterWeaponDef(SWEP)
