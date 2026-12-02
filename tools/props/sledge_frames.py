"""Sledge prop (tag_accessory_right) relative to the baked VB R_Hand / Spine4, per frame of mwq_br_sledge (TIF 0.38.19).`nThe CoD clip (root motion kept) is fitted onto the baked SMD (centred) per frame by its joints (Kabsch), so the`nsledge tag lands in the baked model space. Writes tif/npc/cl_props_data.lua. Run after rebaking mwq_br_sledge."""
import sys, os, glob
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, r"K:\mods map pics\smh_cod_anim_baker\tools")
import cod_anim_prep as prep
import cod_to_breen as c2b
BODY = prep.read_smd(r'K:\jimmyproject\Alex Desert\body_hero_alex_desert\body_hero_alex_desert_LOD0.smd')
def world(name, frames):
    a = prep.read_seanim('K:/duglastakedown/%s.seanim' % name)
    cod, _ = prep.seanim_to_smd(a, BODY, {}, False, prep.CM_TO_INCH, inplace=False)
    prep.fill_frames(cod)
    idx2 = {n: i for i, (n, _) in enumerate(cod.nodes)}
    out = []
    for fr in frames:
        w = c2b.world_pose(cod.nodes, {i: prep.to_rt(v) for i, v in cod.frames[fr][1].items()})
        Mx = {}
        for n, i in idx2.items():
            m = np.eye(4); m[:3, :3] = np.array(w[i][0]); m[:3, 3] = np.array(w[i][1]); Mx[n] = m
        out.append(Mx)
    return out, cod

name = "zd30c_000_infil_lbirds_sledge_ally13"
smd = prep.read_smd(glob.glob(r"K:\jimmyproject\tif_mw\build\*\%s_e90.smd" % name)[0]); prep.fill_frames(smd)
idx = {n: i for i, (n, _) in enumerate(smd.nodes)}
frames = list(range(0, 91))
Ms, _ = world(name, frames)
ACC = {}


def M(w, i):
    m = np.eye(4); m[:3, :3] = np.array(w[i][0]); m[:3, 3] = np.array(w[i][1]); return m


def euler_deg(R):
    # Source angles (pitch, yaw, roll) of a rotation matrix whose columns are forward (x), left (y), up (z)
    f, l, u = R[:, 0], R[:, 1], R[:, 2]
    pitch = -np.degrees(np.arcsin(np.clip(f[2], -1, 1)))
    yaw = np.degrees(np.arctan2(f[1], f[0]))
    roll = np.degrees(np.arctan2(l[2], u[2]))
    return np.array([pitch, yaw, roll])


for fr, C in zip(frames, Ms):
    loc = {i: prep.to_rt(v) for i, v in smd.frames[fr][1].items()}
    w = c2b.world_pose(smd.nodes, loc)
    PAIRS = [("j_mainroot", "ValveBiped.Bip01_Pelvis"), ("j_spine4", "ValveBiped.Bip01_Spine4"), ("j_wrist_ri", "ValveBiped.Bip01_R_Hand"),
             ("j_wrist_le", "ValveBiped.Bip01_L_Hand"), ("j_elbow_ri", "ValveBiped.Bip01_R_Forearm"), ("j_elbow_le", "ValveBiped.Bip01_L_Forearm"),
             ("j_knee_le", "ValveBiped.Bip01_L_Calf"), ("j_knee_ri", "ValveBiped.Bip01_R_Calf"), ("j_head", "ValveBiped.Bip01_Head1")]
    A = np.array([C[c][:3, 3] for c, v in PAIRS]); B = np.array([M(w, idx[v])[:3, 3] for c, v in PAIRS])
    ca, cb = A.mean(0), B.mean(0)
    U, _, Vt = np.linalg.svd((A - ca).T @ (B - cb)); D = np.diag([1, 1, np.sign(np.linalg.det(Vt.T @ U.T))])
    Rs = Vt.T @ D @ U.T; S = np.eye(4); S[:3, :3] = Rs; S[:3, 3] = cb - Rs @ ca
    resid = np.linalg.norm((A @ Rs.T + S[:3, 3]) - B, axis=1).max()
    T = S @ C["tag_accessory_right"]
    pass
    #print('   wrist cod', C['j_wrist_ri'][:3, 3].round(1), 'vb hand', np.round(M(w, idx['ValveBiped.Bip01_R_Hand'])[:3, 3], 1))
    for bone in ("ValveBiped.Bip01_R_Hand", "ValveBiped.Bip01_Spine4"):
        H = M(w, idx[bone])
        off = np.linalg.inv(H) @ T
        # where the hand sits along the handle (tag-local)
        hand_in_tag = (np.linalg.inv(T) @ np.append(H[:3, 3], 1))[:3]
        ACC.setdefault((bone, fr), off)
        if False: print("f%-3d %-6s pos %s ang %s | hand in tag %s" % (fr, bone[-5:], off[:3, 3].round(1), euler_deg(off[:3, :3]).round(0), hand_in_tag.round(1)))


# --- generated Lua: per frame, the sledge relative to the hand (held) or Spine4 (stowed, from STOW_FR on)
STOW_FR = 86
OUT = r"K:\SteamLibrary\steamapps\common\GarrysMod\garrysmod\addons\tactical_infantry_framework\lua\tif\npc\cl_props_data.lua"
rows = []
for f in frames:
    bone = "ValveBiped.Bip01_Spine4" if f >= STOW_FR else "ValveBiped.Bip01_R_Hand"
    m = ACC[(bone, f)]
    p, a = m[:3, 3], euler_deg(m[:3, :3])
    rows.append("{ %d, %.2f, %.2f, %.2f, %.1f, %.1f, %.1f }" % (2 if f >= STOW_FR else 1, p[0], p[1], p[2], a[0], a[1], a[2]))
lua = ["TIF = TIF or {}",
       "TIF.PropClips = TIF.PropClips or {}",
       "TIF.PropClips.mwq_br_sledge = {",
       '\tmodel = "models/tif_mw/props/sledgehammer.mdl",',
       '\tbones = { "ValveBiped.Bip01_R_Hand", "ValveBiped.Bip01_Spine4" },',
       "\tframes = {"] + ["\t\t" + r + "," for r in rows] + ["\t},", "\tstow = " + rows[-1].replace("{ 2, ", "{ ") + ",", "}", ""]
open(OUT, "w", newline="\n").write("\n".join(lua))
print("wrote", OUT, len(rows), "frames")