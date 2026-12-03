local base = TIF.Rig.WeaponBases and TIF.Rig.WeaponBases["rifle"]
if not base then return end
local SWEP = table.Copy(base)
SWEP.ClassName = "weapon_tifmw_asval"
SWEP.PrintName = "ASVAL"
SWEP.Category = "TIF MW guns"
SWEP.WorldModel = "models/tif_guns/asval.mdl"

SWEP.Primary = { ClipSize = 20, DefaultClip = 20, Automatic = true, Ammo = SWEP.Primary and SWEP.Primary.Ammo }
SWEP.TIFDef.rate = 0.0667
SWEP.TIFDef.auto = true
SWEP.TIFDef.reload_time = 2.30
SWEP.TIFDef.mag = nil
SWEP.TIFBaked = { id = "asval", swep = "mg_valpha", tiers = { "ru_sof" } }
SWEP.MWA_Suppressed = true

SWEP.TIFDef.mw = { fire = "mw19.valpha.fire", tailOut = "Atmo_AR_Sup.Outside", tailIn = "Atmo_AR_Sup.Inside", reload = { { 0.0273469, "ps_wfoly_plr_ar_valpha_reload_01" }, { 0.272245, "ps_wfoly_plr_ar_valpha_reload_02" }, { 0.408163, "ps_wfoly_plr_ar_valpha_reload_03" }, { 0.462449, "ps_wfoly_plr_ar_valpha_reload_04" }, { 0.584898, "ps_wfoly_plr_ar_valpha_reload_05" }, { 0.693878, "ps_wfoly_plr_ar_valpha_reload_06" }, { 0.78898, "ps_wfoly_plr_ar_valpha_reload_07" } }, reloadEmpty = { { 0.0384615, "ps_wfoly_plr_ar_valpha_reload_empty_01" }, { 0.166538, "ps_wfoly_plr_ar_valpha_reload_empty_02" }, { 0.243462, "ps_wfoly_plr_ar_valpha_reload_empty_03" }, { 0.474231, "ps_wfoly_plr_ar_valpha_reload_empty_04" }, { 0.615385, "ps_wfoly_plr_ar_valpha_reload_empty_05" }, { 0.615385, "ps_wfoly_plr_ar_valpha_reload_empty_06" }, { 0.756538, "ps_wfoly_plr_ar_valpha_reload_empty_07" }, { 0.948846, "ps_wfoly_plr_ar_valpha_reload_empty_08" } } }

SWEP.TIFBaked.hold = { jgun = { t = { 0.8326, -3.1644, -9.7986 } }, fingers = { ["ValveBiped.Bip01_L_Finger0"] = { 0.45732, 0.88699, 0.06413, -0.45028, 0.16876, 0.87679, 0.76688, -0.42985, 0.47657 }, ["ValveBiped.Bip01_L_Finger01"] = { 0.51601, -0.79166, -0.32713, 0.8517, 0.5149, 0.09741, 0.09132, -0.32888, 0.93995 }, ["ValveBiped.Bip01_L_Finger02"] = { 0.98559, 0.16916, -0.00222, -0.16825, 0.98148, 0.09164, 0.01768, -0.08995, 0.99579 }, ["ValveBiped.Bip01_L_Finger1"] = { 0.69543, 0.35857, 0.62274, -0.47971, 0.87689, 0.03081, -0.53502, -0.32016, 0.78182 }, ["ValveBiped.Bip01_L_Finger11"] = { 0.70814, 0.70361, -0.05889, -0.70312, 0.71034, 0.03213, 0.06444, 0.01866, 0.99775 }, ["ValveBiped.Bip01_L_Finger12"] = { 0.86416, 0.50255, -0.02581, -0.50273, 0.86444, -0.00048, 0.02207, 0.01339, 0.99967 }, ["ValveBiped.Bip01_L_Finger2"] = { 0.37356, 0.65566, 0.65618, -0.90416, 0.41541, 0.09966, -0.20724, -0.63052, 0.748 }, ["ValveBiped.Bip01_L_Finger21"] = { 0.5464, 0.83716, -0.02469, -0.83692, 0.54688, 0.02191, 0.03184, 0.00869, 0.99946 }, ["ValveBiped.Bip01_L_Finger22"] = { 0.89422, 0.4476, -0.0046, -0.44761, 0.89423, -0.00065, 0.00382, 0.00264, 0.99999 }, ["ValveBiped.Bip01_L_Finger3"] = { 0.21246, 0.72055, 0.66005, -0.97578, 0.12039, 0.18266, 0.05215, -0.68287, 0.72867 }, ["ValveBiped.Bip01_L_Finger31"] = { 0.67278, 0.73944, 0.02449, -0.73938, 0.67316, -0.01318, -0.02623, -0.00924, 0.99961 }, ["ValveBiped.Bip01_L_Finger32"] = { 0.93903, 0.3438, 0.00432, -0.34379, 0.93904, -0.00259, -0.00495, 0.00095, 0.99999 }, ["ValveBiped.Bip01_L_Finger4"] = { 0.06404, 0.51825, 0.85283, -0.96351, -0.19044, 0.18809, 0.25989, -0.83375, 0.48715 }, ["ValveBiped.Bip01_L_Finger41"] = { 0.78048, 0.6006, 0.17359, -0.59094, 0.79935, -0.10874, -0.20406, -0.01771, 0.9788 }, ["ValveBiped.Bip01_L_Finger42"] = { 0.9786, 0.20567, -0.00587, -0.20568, 0.97862, -0.00122, 0.00549, 0.0024, 0.99998 } }, fingerPose = "ar_valpha_l" }
TIF.Rig.RegisterWeaponDef(SWEP)
