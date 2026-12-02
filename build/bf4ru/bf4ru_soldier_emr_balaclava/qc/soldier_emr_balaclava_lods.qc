$modelname "tif_factions/bf4ru\soldier_emr_balaclava.mdl"

$model "eyes" "..\body\bf4ru_soldier_emr_balaclava_eyes.smd" {
	eyeball "eye_right" "ValveBiped.Bip01_Head1" -1.2425 -1.9888 67.5466 "eyeball_r" 1.275 1 "iris_unused" 0.55
	eyeball "eye_left" "ValveBiped.Bip01_Head1" 1.2567 -2.0382 67.5623 "eyeball_l" 1.236 -1 "iris_unused" 0.55
}
$bodygroup "head"
{
	studio "..\body\bf4ru_soldier_emr_balaclava_head.smd"
}
$bodygroup "torso"
{
	studio "..\body\bf4ru_soldier_emr_balaclava_torso_o1.smd"
	studio "..\body\bf4ru_soldier_emr_balaclava_torso_o2.smd"
	studio "..\body\bf4ru_soldier_emr_balaclava_torso_o3.smd"
	studio "..\body\bf4ru_soldier_emr_balaclava_torso_o4.smd"
	studio "..\body\bf4ru_soldier_emr_balaclava_torso_o5.smd"
	studio "..\body\bf4ru_soldier_emr_balaclava_torso_o6.smd"
	studio "..\body\bf4ru_soldier_emr_balaclava_torso_o7.smd"
	studio "..\body\bf4ru_soldier_emr_balaclava_torso_o8.smd"
}
$bodygroup "arms"
{
	studio "..\body\bf4ru_soldier_emr_balaclava_arms_o1.smd"
	studio "..\body\bf4ru_soldier_emr_balaclava_arms_o2.smd"
	studio "..\body\bf4ru_soldier_emr_balaclava_arms_o3.smd"
}
$bodygroup "gloves"
{
	studio "..\body\bf4ru_soldier_emr_balaclava_gloves.smd"
}
$bodygroup "pants"
{
	studio "..\body\bf4ru_soldier_emr_balaclava_pants_o1.smd"
	studio "..\body\bf4ru_soldier_emr_balaclava_pants_o2.smd"
	studio "..\body\bf4ru_soldier_emr_balaclava_pants_o3.smd"
	studio "..\body\bf4ru_soldier_emr_balaclava_pants_o4.smd"
}
$bodygroup "headwear"
{
	studio "..\body\bf4ru_soldier_emr_balaclava_headwear_o1.smd"
	studio "..\body\bf4ru_soldier_emr_balaclava_headwear_o2.smd"
	studio "..\body\bf4ru_soldier_emr_balaclava_headwear_o3.smd"
	studio "..\body\bf4ru_soldier_emr_balaclava_headwear_o4.smd"
	studio "..\body\bf4ru_soldier_emr_balaclava_headwear_o5.smd"
	studio "..\body\bf4ru_soldier_emr_balaclava_headwear_o6.smd"
	studio "..\body\bf4ru_soldier_emr_balaclava_headwear_o7.smd"
}

$surfaceprop "flesh"
$contents "solid"

$eyeposition 0 0 70
$mostlyopaque

$texturegroup "skinfamilies"
{
	{ "t_mp_face_karlt_c" }
	{ "t_mp_face_akor_v2_c" }
	{ "t_mp_face_jensk_c" }
	{ "t_mp_face_akor_c" }
	{ "t_mp_face_david_c" }
}
$cdmaterials "models/tif/bf4ru/bf4/ru/emr/"
$cdmaterials "models/tif/bf4ru/bf4/ru/am/"
$cdmaterials "models/tif/bf4ru/bf4/ru/"
$cdmaterials "models/tif/bf4ru/bf4/heads/"
$cdmaterials "models/tif/bf4ru/"

$cbox 0 0 0 0 0 0

$definebone "ValveBiped.Bip01_Pelvis" "" -0.000005 -0.533615 38.566918 -0.000000 -0.000000 89.999982 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_Spine" "ValveBiped.Bip01_Pelvis" 0.000005 3.345129 -2.981901 4.944224 89.999982 89.999982 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_Spine1" "ValveBiped.Bip01_Spine" 4.018321 -0.000000 0.000000 0.000000 -1.675443 -0.000000 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_Spine2" "ValveBiped.Bip01_Spine1" 3.518557 0.000000 0.000000 0.000000 5.748830 0.000000 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_Spine4" "ValveBiped.Bip01_Spine2" 8.942639 0.000000 -0.000000 0.000000 11.120882 0.000000 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_Neck1" "ValveBiped.Bip01_Spine4" 3.307272 -0.000004 0.000000 0.000000 22.945699 179.999855 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_Head1" "ValveBiped.Bip01_Neck1" 3.593719 0.000003 -0.000000 -0.000057 23.295722 0.000000 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Clavicle" "ValveBiped.Bip01_Spine4" 2.033354 1.000772 -1.937611 73.712051 168.618794 -95.596517 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_UpperArm" "ValveBiped.Bip01_R_Clavicle" 6.028142 0.000002 -0.000001 -0.462090 -33.623806 93.935236 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Forearm" "ValveBiped.Bip01_R_UpperArm" 11.692548 0.000000 0.000008 -0.000012 -3.459061 0.000000 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Hand" "ValveBiped.Bip01_R_Forearm" 11.481706 -0.000000 0.000004 6.108064 2.532073 -89.664285 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Clavicle" "ValveBiped.Bip01_Spine4" 2.033342 1.000767 1.937660 -73.711872 168.619244 91.480562 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_UpperArm" "ValveBiped.Bip01_L_Clavicle" 6.028141 -0.000001 -0.000000 2.738795 -33.527943 -90.505157 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Forearm" "ValveBiped.Bip01_L_UpperArm" 11.692551 0.000000 0.000004 0.000000 -3.459061 0.000001 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Hand" "ValveBiped.Bip01_L_Forearm" 11.481679 -0.000000 -0.000021 -6.108476 2.532071 90.136743 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Thigh" "ValveBiped.Bip01_Pelvis" -3.890452 0.000003 0.000007 2.970500 -90.299349 -89.999982 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Calf" "ValveBiped.Bip01_R_Thigh" 17.848162 -0.000000 0.000000 -0.000000 1.958770 -0.000000 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Foot" "ValveBiped.Bip01_R_Calf" 16.525248 0.000000 -0.000000 2.336465 -61.399998 2.212247 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Toe0" "ValveBiped.Bip01_R_Foot" 6.879452 -0.000001 -0.000000 -0.169080 -33.482111 -4.660039 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Thigh" "ValveBiped.Bip01_Pelvis" 3.890452 -0.000007 -0.000003 2.970156 -89.700792 -89.999982 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Calf" "ValveBiped.Bip01_L_Thigh" 17.848159 -0.000000 -0.000000 -0.000000 1.959516 -0.000000 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Foot" "ValveBiped.Bip01_L_Calf" 16.525243 0.000000 -0.000000 -2.336637 -61.400332 -1.599412 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Toe0" "ValveBiped.Bip01_L_Foot" 6.879450 -0.000000 0.000000 -0.169023 -33.482103 -0.418202 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Finger4" "ValveBiped.Bip01_L_Hand" 3.859710 -0.142403 -1.191974 8.719844 -50.413055 -27.452933 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Finger41" "ValveBiped.Bip01_L_Finger4" 1.312568 0.000002 0.000001 0.553758 -25.194095 -0.000004 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Finger42" "ValveBiped.Bip01_L_Finger41" 0.729361 0.000003 0.000001 0.284811 -13.997298 -0.000001 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Finger3" "ValveBiped.Bip01_L_Hand" 3.942330 0.046777 -0.431443 4.201384 -46.446695 -8.881647 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Finger31" "ValveBiped.Bip01_L_Finger3" 1.539100 -0.000000 -0.000000 0.255538 -14.197716 0.000001 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Finger32" "ValveBiped.Bip01_L_Finger31" 1.196320 -0.000002 0.000000 0.421752 -24.683140 0.000002 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Finger2" "ValveBiped.Bip01_L_Hand" 3.883696 -0.046775 0.431443 1.250766 -33.682290 4.921821 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Finger21" "ValveBiped.Bip01_L_Finger2" 1.719580 -0.000001 0.000000 0.316044 -20.997631 0.000002 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Finger22" "ValveBiped.Bip01_L_Finger21" 1.209179 0.000000 0.000000 0.176702 -12.398797 0.000002 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Finger1" "ValveBiped.Bip01_L_Hand" 3.859869 -0.137959 1.332467 -2.449397 -30.465186 20.308431 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Finger11" "ValveBiped.Bip01_L_Finger1" 1.719423 0.000003 -0.000001 0.233425 -20.798875 0.000000 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Finger12" "ValveBiped.Bip01_L_Finger11" 1.099666 0.000001 0.000001 0.148742 -13.999130 -0.000000 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Finger0" "ValveBiped.Bip01_L_Hand" 0.806053 -0.348927 1.321260 -38.931805 -45.224003 -69.147647 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Finger01" "ValveBiped.Bip01_L_Finger0" 1.789781 -0.000004 -0.000003 0.423235 13.093404 -0.000003 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Finger02" "ValveBiped.Bip01_L_Finger01" 1.207000 0.000000 -0.000001 0.645545 20.790344 -0.000006 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Finger4" "ValveBiped.Bip01_R_Hand" 3.859677 -0.132568 1.193109 -9.083960 -50.365343 27.452702 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Finger41" "ValveBiped.Bip01_R_Finger4" 1.312564 0.000000 -0.000003 -0.683651 -25.191345 0.000010 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Finger42" "ValveBiped.Bip01_R_Finger41" 0.729354 0.000005 0.000001 -0.351450 -13.995686 0.000005 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Finger3" "ValveBiped.Bip01_R_Hand" 3.942293 0.050327 0.431043 -4.543842 -46.421323 8.880788 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Finger31" "ValveBiped.Bip01_R_Finger3" 1.539095 0.000005 -0.000000 -0.335409 -14.196231 0.000003 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Finger32" "ValveBiped.Bip01_R_Finger31" 1.196317 -0.000004 -0.000000 -0.553646 -24.680782 0.000004 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Finger2" "ValveBiped.Bip01_R_Hand" 3.883661 -0.050327 -0.431043 -1.512837 -33.672451 -4.921993 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Finger21" "ValveBiped.Bip01_R_Finger2" 1.719581 -0.000006 -0.000000 -0.456877 -20.995239 -0.000001 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Finger22" "ValveBiped.Bip01_R_Finger21" 1.209182 -0.000002 -0.000000 -0.255597 -12.397427 -0.000000 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Finger1" "ValveBiped.Bip01_R_Hand" 3.859832 -0.148944 -1.331281 2.209726 -30.481420 -20.306717 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Finger11" "ValveBiped.Bip01_R_Finger1" 1.719426 0.000002 -0.000001 -0.378899 -20.796646 -0.000006 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Finger12" "ValveBiped.Bip01_R_Finger11" 1.099665 0.000001 0.000000 -0.241276 -13.998045 -0.000010 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Finger0" "ValveBiped.Bip01_R_Hand" 0.806019 -0.359841 -1.318333 38.595472 -45.490329 68.995591 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Finger01" "ValveBiped.Bip01_R_Finger0" 1.789785 -0.000002 -0.000005 -0.361025 13.095236 0.000005 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Finger02" "ValveBiped.Bip01_R_Finger01" 1.207003 0.000001 0.000006 -0.551078 20.792927 0.000004 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Ulna" "ValveBiped.Bip01_L_Forearm" 5.740856 -0.000000 0.000005 0.000000 -0.000001 0.039421 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Wrist" "ValveBiped.Bip01_L_Forearm" 11.481705 -0.000001 0.000008 -0.000000 -0.000001 0.072881 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Elbow" "ValveBiped.Bip01_L_UpperArm" 11.692553 -0.000000 0.000000 -0.000000 -1.690227 0.000001 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Bicep" "ValveBiped.Bip01_L_UpperArm" 5.560005 -0.000000 -0.000004 -0.000000 -0.000001 0.000001 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Shoulder" "ValveBiped.Bip01_L_UpperArm" 1.500004 0.000000 0.000004 -0.000000 -0.000001 0.000001 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_L_Trapezius" "ValveBiped.Bip01_L_Clavicle" 5.166966 -0.000000 -0.000000 -0.000000 -0.000003 -0.000001 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Ulna" "ValveBiped.Bip01_R_Forearm" 5.740854 0.000000 -0.000001 -0.000013 -0.000000 0.004641 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Wrist" "ValveBiped.Bip01_R_Forearm" 11.481704 -0.000001 -0.000002 -0.000014 -0.000000 0.008595 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Elbow" "ValveBiped.Bip01_R_UpperArm" 11.692553 0.000000 0.000003 -0.000007 -1.690226 -0.000000 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Bicep" "ValveBiped.Bip01_R_UpperArm" 5.560005 0.000001 0.000004 -0.000009 0.000001 -8.537989 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Shoulder" "ValveBiped.Bip01_R_UpperArm" 1.500004 -0.000001 -0.000001 -0.000008 -0.000000 -16.390546 0 0 0 0 0 0
$definebone "ValveBiped.Bip01_R_Trapezius" "ValveBiped.Bip01_R_Clavicle" 5.166962 0.000011 -0.000000 0.000000 -0.000003 0.000000 0 0 0 0 0 0
$ikchain "rhand" "ValveBiped.Bip01_R_Hand" knee 0.707 0.707 0
$ikchain "lhand" "ValveBiped.Bip01_L_Hand" knee 0.707 0.707 0
$ikchain "rfoot" "ValveBiped.Bip01_R_Foot" knee 0.707 -0.707 0
$ikchain "lfoot" "ValveBiped.Bip01_L_Foot" knee 0.707 -0.707 0

$sequence "reference" {
	"..\..\..\codport\shared\anims\reference_tifhost.smd"
	fadein 0.2
	fadeout 0.2
	fps 30
	ikrule "rhand" release contact 0 fakeorigin 0 0 0 fakerotate 0 0 0 floor 0 height 0 radius 0 range 0 0 0 0 target 0
	ikrule "lhand" release contact 0 fakeorigin 0 0 0 fakerotate 0 0 0 floor 0 height 0 radius 0 range 0 0 0 0 target 1
	ikrule "rfoot" release contact 0 fakeorigin 0 0 0 fakerotate 0 0 0 floor 0 height 0 radius 0 range 0 0 0 0 target 2
	ikrule "lfoot" release contact 0 fakeorigin 0 0 0 fakerotate 0 0 0 floor 0 height 0 radius 0 range 0 0 0 0 target 3
}

$lod 15
{
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_eyes.smd" "..\lod\bf4ru_soldier_emr_balaclava_eyes_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_head.smd" "..\lod\bf4ru_soldier_emr_balaclava_head_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o1.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o1_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o2.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o2_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o3.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o3_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o4.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o4_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o5.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o5_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o6.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o6_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o7.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o7_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o8.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o8_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_arms_o1.smd" "..\lod\bf4ru_soldier_emr_balaclava_arms_o1_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_arms_o2.smd" "..\lod\bf4ru_soldier_emr_balaclava_arms_o2_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_arms_o3.smd" "..\lod\bf4ru_soldier_emr_balaclava_arms_o3_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_gloves.smd" "..\lod\bf4ru_soldier_emr_balaclava_gloves_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_pants_o1.smd" "..\lod\bf4ru_soldier_emr_balaclava_pants_o1_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_pants_o2.smd" "..\lod\bf4ru_soldier_emr_balaclava_pants_o2_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_pants_o3.smd" "..\lod\bf4ru_soldier_emr_balaclava_pants_o3_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_pants_o4.smd" "..\lod\bf4ru_soldier_emr_balaclava_pants_o4_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o1.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o1_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o2.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o2_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o3.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o3_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o4.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o4_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o5.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o5_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o6.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o6_lod1.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o7.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o7_lod1.smd"
}
$lod 35
{
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_eyes.smd" "..\lod\bf4ru_soldier_emr_balaclava_eyes_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_head.smd" "..\lod\bf4ru_soldier_emr_balaclava_head_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o1.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o1_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o2.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o2_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o3.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o3_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o4.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o4_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o5.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o5_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o6.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o6_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o7.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o7_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o8.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o8_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_arms_o1.smd" "..\lod\bf4ru_soldier_emr_balaclava_arms_o1_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_arms_o2.smd" "..\lod\bf4ru_soldier_emr_balaclava_arms_o2_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_arms_o3.smd" "..\lod\bf4ru_soldier_emr_balaclava_arms_o3_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_gloves.smd" "..\lod\bf4ru_soldier_emr_balaclava_gloves_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_pants_o1.smd" "..\lod\bf4ru_soldier_emr_balaclava_pants_o1_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_pants_o2.smd" "..\lod\bf4ru_soldier_emr_balaclava_pants_o2_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_pants_o3.smd" "..\lod\bf4ru_soldier_emr_balaclava_pants_o3_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_pants_o4.smd" "..\lod\bf4ru_soldier_emr_balaclava_pants_o4_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o1.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o1_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o2.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o2_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o3.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o3_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o4.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o4_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o5.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o5_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o6.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o6_lod2.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o7.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o7_lod2.smd"
}
$lod 70
{
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_eyes.smd" "..\lod\bf4ru_soldier_emr_balaclava_eyes_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_head.smd" "..\lod\bf4ru_soldier_emr_balaclava_head_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o1.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o1_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o2.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o2_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o3.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o3_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o4.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o4_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o5.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o5_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o6.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o6_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o7.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o7_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o8.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o8_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_arms_o1.smd" "..\lod\bf4ru_soldier_emr_balaclava_arms_o1_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_arms_o2.smd" "..\lod\bf4ru_soldier_emr_balaclava_arms_o2_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_arms_o3.smd" "..\lod\bf4ru_soldier_emr_balaclava_arms_o3_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_gloves.smd" "..\lod\bf4ru_soldier_emr_balaclava_gloves_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_pants_o1.smd" "..\lod\bf4ru_soldier_emr_balaclava_pants_o1_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_pants_o2.smd" "..\lod\bf4ru_soldier_emr_balaclava_pants_o2_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_pants_o3.smd" "..\lod\bf4ru_soldier_emr_balaclava_pants_o3_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_pants_o4.smd" "..\lod\bf4ru_soldier_emr_balaclava_pants_o4_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o1.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o1_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o2.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o2_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o3.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o3_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o4.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o4_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o5.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o5_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o6.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o6_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o7.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o7_lod3.smd"
}
$shadowlod
{
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_eyes.smd" "..\lod\bf4ru_soldier_emr_balaclava_eyes_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_head.smd" "..\lod\bf4ru_soldier_emr_balaclava_head_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o1.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o1_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o2.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o2_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o3.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o3_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o4.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o4_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o5.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o5_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o6.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o6_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o7.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o7_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_torso_o8.smd" "..\lod\bf4ru_soldier_emr_balaclava_torso_o8_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_arms_o1.smd" "..\lod\bf4ru_soldier_emr_balaclava_arms_o1_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_arms_o2.smd" "..\lod\bf4ru_soldier_emr_balaclava_arms_o2_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_arms_o3.smd" "..\lod\bf4ru_soldier_emr_balaclava_arms_o3_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_gloves.smd" "..\lod\bf4ru_soldier_emr_balaclava_gloves_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_pants_o1.smd" "..\lod\bf4ru_soldier_emr_balaclava_pants_o1_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_pants_o2.smd" "..\lod\bf4ru_soldier_emr_balaclava_pants_o2_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_pants_o3.smd" "..\lod\bf4ru_soldier_emr_balaclava_pants_o3_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_pants_o4.smd" "..\lod\bf4ru_soldier_emr_balaclava_pants_o4_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o1.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o1_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o2.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o2_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o3.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o3_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o4.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o4_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o5.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o5_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o6.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o6_lod3.smd"
	replacemodel "..\body\bf4ru_soldier_emr_balaclava_headwear_o7.smd" "..\lod\bf4ru_soldier_emr_balaclava_headwear_o7_lod3.smd"
}
