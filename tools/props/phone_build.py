import os
import shutil
import subprocess
import sys
import numpy as np

CODPORT = r"K:\jimmyproject\codport"
sys.path.insert(0, CODPORT)
from stages import smd as smdlib

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
ADDON = os.path.join(REPO, "addon")
GAME = r"K:\SteamLibrary\steamapps\common\GarrysMod\garrysmod"
BIN = r"K:\SteamLibrary\steamapps\common\GarrysMod\bin"
SAND = os.path.join(GAME, "addons", "sandswep_throwables")
SRC = r"K:\jimmyproject\ied_phone_src"
WORK = os.path.join(SRC, "build")
NAME = "ied_phone"
MAT = "ied_phone"
TEX = {"MI_1P_IED_Detonator_rgb": "ied_phone_rgb", "MI_1P_IED_Detonator_n": "ied_phone_n",
       "MI_1P_IED_Detonator_e": "ied_phone_e"}


def decompile():
    smd = os.path.join(SRC, "v_sand_ieddet", "SKM_1P_IED_Detonator_Body.smd")
    if not os.path.isfile(smd):
        subprocess.run([sys.executable, os.path.join(CODPORT, "tools", "mdl_decompile.py"),
                        os.path.join(SAND, "models", "weapons", "sandswep", "v_sand_ieddet.mdl"), SRC], check=True)
    return smd


def mesh(src):
    s = smdlib.read(src)
    P = np.array([v.pos for _, vs in s.triangles for v in vs])
    c = (P.min(0) + P.max(0)) / 2
    s.nodes = [("tif_prop", -1)]
    s.skeleton = [(0, [(0, (0.0, 0.0, 0.0), (0.0, 0.0, 0.0))])]
    tris = []
    for _, vs in s.triangles:
        tris.append((MAT, [smdlib.Vertex(0, tuple(np.array(v.pos) - c), v.nrm, v.uv, [(0, 1.0)]) for v in vs]))
    s.triangles = tris
    out = os.path.join(WORK, "body.smd")
    smdlib.write(s, out, s.triangles)
    lo, hi = P.min(0) - c, P.max(0) - c
    print("triangles", len(tris), "size", (hi - lo).round(2))
    return out


def material():
    mdir = os.path.join(ADDON, "materials", "tif_mw", "props")
    os.makedirs(mdir, exist_ok=True)
    sdir = os.path.join(SAND, "materials", "models", "sandswep", "ied")
    for a, b in TEX.items():
        shutil.copy(os.path.join(sdir, a + ".vtf"), os.path.join(mdir, b + ".vtf"))
    open(os.path.join(mdir, MAT + ".vmt"), "w").write(
        '"VertexLitGeneric"\n{\n'
        '\t"$basetexture" "tif_mw/props/ied_phone_rgb"\n'
        '\t"$bumpmap" "tif_mw/props/ied_phone_n"\n'
        '\t"$phongexponenttexture" "tif_mw/props/ied_phone_e"\n'
        '\t"$color2" "[0 0 0]"\n\t"$blendtintbybasealpha" "1"\n'
        '\t"$phong" "1"\n\t"$phongboost" "1"\n\t"$phongalbedotint" "1"\n\t"$phongalbedoboost" "10"\n'
        '\t"$phongfresnelranges" "[1 0.1 0]"\n'
        '\t"$normalmapalphaenvmapmask" "1"\n\t"$envmap" "env_cubemap"\n\t"$envmaptint" "[0.149 0.149 0.153]"\n'
        '\t"$surfaceprop" "plastic"\n}\n')


def compile_model(body):
    qc = os.path.join(WORK, NAME + ".qc")
    open(qc, "w").write("\n".join([
        '$modelname "tif_mw/props/%s.mdl"' % NAME, '$cdmaterials "tif_mw/props/"', '$surfaceprop "plastic"',
        "$staticprop", '$body body "body.smd"', '$sequence idle "body" fps 1', ""]))
    subprocess.run([os.path.join(BIN, "studiomdl.exe"), "-game", GAME, "-nop4", "-nopause", qc], check=True)
    out = os.path.join(ADDON, "models", "tif_mw", "props")
    os.makedirs(out, exist_ok=True)
    gdir = os.path.join(GAME, "models", "tif_mw", "props")
    for ext in (".mdl", ".vvd", ".dx90.vtx", ".dx80.vtx", ".sw.vtx", ".phy"):
        p = os.path.join(gdir, NAME + ext)
        if os.path.exists(p):
            shutil.move(p, os.path.join(out, NAME + ext))
    if os.path.isdir(gdir) and not os.listdir(gdir):
        os.rmdir(gdir)
        parent = os.path.dirname(gdir)
        if os.path.isdir(parent) and not os.listdir(parent):
            os.rmdir(parent)
    print("ok ->", os.path.join(out, NAME + ".mdl"))


def main():
    os.makedirs(WORK, exist_ok=True)
    body = mesh(decompile())
    material()
    compile_model(body)


if __name__ == "__main__":
    main()
