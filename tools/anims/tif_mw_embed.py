import json, math, os, re, shutil, sys

EV_MOVE, EV_FOOT, EV_LPLANT, EV_RPLANT = 4701, 4702, 4703, 4704
EPS_POS, EPS_YAW, MAX_YAW_STEP, MAX_KEYS = 0.03, 0.15, 150.0, 60
OPTION_MAX = 63


def curve_at(c, frame, axis):
    n = len(c) // 3
    if n == 0:
        return 0.0
    fi = frame / 3.0
    if fi <= 0:
        return c[axis]
    if fi >= n - 1:
        return c[(n - 1) * 3 + axis]
    i = int(math.floor(fi))
    a = c[i * 3 + axis]
    return a + (c[i * 3 + 3 + axis] - a) * (fi - i)


def z_at(z, frame):
    if not z:
        return 0.0
    fi = frame / 3.0
    if fi <= 0:
        return z[0]
    if fi >= len(z) - 1:
        return z[-1]
    i = int(math.floor(fi))
    return z[i] + (z[i + 1] - z[i]) * (fi - i)


def motion(clip, frames):
    c, z = clip.get("curve") or [], clip.get("zcurve") or []
    pts = [(curve_at(c, f, 0), curve_at(c, f, 1), z_at(z, f), curve_at(c, f, 2)) for f in range(frames)]
    move, last = clip.get("move"), frames - 1
    held = last - last % 3
    if move and c and frames == clip.get("frames") and held < last:
        a, b = pts[held], (move[0], move[1], pts[last][2], move[2])
        for f in range(held + 1, last + 1):
            t = (f - held) / float(last - held)
            pts[f] = tuple(a[k] + (b[k] - a[k]) * t for k in range(4))
    return pts


def fits(pts, a, b, eps_pos, eps_yaw):
    pa, pb = pts[a], pts[b]
    span = b - a
    for f in range(a + 1, b):
        t = (f - a) / span
        p = pts[f]
        for k in range(3):
            if abs(pa[k] + (pb[k] - pa[k]) * t - p[k]) > eps_pos:
                return False
        if abs(pa[3] + (pb[3] - pa[3]) * t - p[3]) > eps_yaw:
            return False
    return abs(pb[3] - pa[3]) <= MAX_YAW_STEP


def keys_for(pts, eps_pos=EPS_POS, eps_yaw=EPS_YAW):
    if all(abs(v) < 1e-6 for p in pts for v in p):
        return []
    last = len(pts) - 1
    while last > 0 and pts[last] == pts[last - 1]:
        last -= 1
    keys, a = [], 0
    while a < last:
        b = a + 1
        while b < last and fits(pts, a, b + 1, eps_pos, eps_yaw):
            b += 1
        keys.append(b)
        a = b
    return keys


def keyed(pts):
    eps_pos, eps_yaw = EPS_POS, EPS_YAW
    keys = keys_for(pts, eps_pos, eps_yaw)
    while len(keys) > MAX_KEYS:
        eps_pos, eps_yaw = eps_pos * 1.6, eps_yaw * 1.6
        keys = keys_for(pts, eps_pos, eps_yaw)
    return keys


def baked(pts, keys, frames):
    out, ka, pa = [], 0, (0.0, 0.0, 0.0, 0.0)
    seq = [(k, pts[k]) for k in keys]
    i = 0
    for f in range(frames):
        while i < len(seq) and f > seq[i][0]:
            ka, pa = seq[i]
            i += 1
        if i >= len(seq):
            out.append(pa)
            continue
        kb, pb = seq[i]
        t = (f - ka) / float(kb - ka)
        out.append(tuple(pa[k] + (pb[k] - pa[k]) * t for k in range(4)))
    return out


ROOT_BONE = "tif_root"


def add_root(path, track):
    lines = open(path, "r", errors="replace").read().split("\n")
    out, phase, material_next = [], 0, True
    for line in lines:
        s = line.split()
        if phase == 0:
            if s[:1] == ["nodes"]:
                out.append(line)
                out.append('  0 "%s" -1' % ROOT_BONE)
                phase = 1
                continue
        elif phase == 1:
            if s[:1] == ["end"]:
                phase = 2
            elif s and s[0].isdigit():
                name = line[line.index('"'):line.rindex('"') + 1]
                parent = int(s[-1])
                line = "  %d %s %d" % (int(s[0]) + 1, name, parent + 1 if parent >= 0 else 0)
        elif phase == 2:
            if s[:1] == ["skeleton"]:
                phase = 3
        elif phase == 3:
            if s[:1] == ["end"]:
                phase = 4
            elif s[:1] == ["time"]:
                out.append(line)
                frame = int(s[1])
                x, y, z, yaw = track[frame] if (track and 0 <= frame < len(track)) else (0.0, 0.0, 0.0, 0.0)
                out.append("    0 %.6f %.6f %.6f 0.000000 0.000000 %.6f" % (y, -x, z, math.radians(yaw)))
                continue
            elif s and s[0].lstrip("-").isdigit():
                line = "    %d %s" % (int(s[0]) + 1, " ".join(s[1:]))
        elif phase == 4:
            if s[:1] == ["triangles"]:
                phase = 5
                material_next, left = True, 0
        elif phase == 5:
            if s[:1] == ["end"]:
                phase = 6
            elif material_next:
                material_next, left = False, 3
            else:
                s[0] = str(int(s[0]) + 1)
                if len(s) > 9:
                    n = int(s[9])
                    for k in range(n):
                        s[10 + k * 2] = str(int(s[10 + k * 2]) + 1)
                line = "  " + " ".join(s)
                left -= 1
                if left == 0:
                    material_next = True
        out.append(line)
    tmp = path + ".tmp"
    open(tmp, "w").write("\n".join(out))
    os.replace(tmp, path)


def smd_frames(path):
    n = 0
    with open(path, "r", errors="replace") as f:
        for line in f:
            if line.startswith("time ") or line.lstrip().startswith("time "):
                n += 1
    return n


def kv_quote(s):
    return '"' + str(s).replace('"', "'") + '"'


def num(v):
    return ("%.4f" % v).rstrip("0").rstrip(".")


GUN_CHUNK = 800


def gnum(v):
    return "%.10g" % v


def chunked(key, values):
    out, cur = [], []
    for v in values:
        s = gnum(v)
        if cur and len(" ".join(cur)) + 1 + len(s) > GUN_CHUNK:
            out.append(cur)
            cur = []
        cur.append(s)
    if cur:
        out.append(cur)
    return [(key if i == 0 else "%s%d" % (key, i + 1), " ".join(c)) for i, c in enumerate(out)]


def gun_row(src, guns):
    pairs = []
    if guns["undriven"].get(src):
        pairs.append(("undriven", "1"))
    h = guns["hold"].get(src)
    if h:
        if "a" in h:
            pairs.append(("a", " ".join(gnum(v) for v in h["a"])))
        for key in ("r", "o"):
            if key in h:
                pairs += chunked(key, h[key])
    return "\t\t%s { %s }" % (kv_quote(src), " ".join("%s %s" % (kv_quote(k), kv_quote(v)) for k, v in pairs))


def main(src_root, cat_path, dst_root, guns_path=None):
    clips = json.load(open(cat_path))
    guns = json.load(open(guns_path)) if guns_path else {"hold": {}, "undriven": {}, "low": {}}
    gun_placed = set()
    by_seq = {}
    for name in sorted(clips):
        by_seq.setdefault(clips[name]["seq"], []).append(name)
    report = {"sequences": 0, "with_motion": 0, "keys": 0, "max_keys": 0, "events": 0, "clips": 0, "frame_mismatch": [], "motion_on_complex": [], "long_events": 0, "unplaced_clips": []}
    placed = set()
    if os.path.exists(dst_root):
        shutil.rmtree(dst_root)
    shutil.copytree(src_root, dst_root, copy_function=os.link)
    for lib in sorted(os.listdir(dst_root)):
        qc_path = os.path.join(dst_root, lib, lib + ".qc")
        if not os.path.exists(qc_path):
            continue
        text = open(qc_path, "r", errors="replace").read()
        long_events, kv_clips, tracks, kv_guns = [], [], {}, []

        def rewrite(m):
            name, body = m.group(1), m.group(2)
            report["sequences"] += 1
            names = by_seq.get(name)
            if not names:
                return m.group(0)
            clip = clips[names[0]]
            lines = body.split("\n")
            smds = [l.strip().strip('"') for l in lines if l.strip().startswith('"') and l.strip().lower().endswith('.smd"')]
            simple = len(smds) == 1 and not any(l.strip() == "delta" for l in lines)
            is_loop = any(l.strip() == "loop" for l in lines)
            extra = []
            frames = clip["frames"]
            if smds:
                smd_path = os.path.join(dst_root, lib, smds[0].replace("\\", "/"))
                have = smd_frames(smd_path)
                if have != frames:
                    report["frame_mismatch"].append((names[0], frames, have))
                    frames = have
            pts = motion(clip, frames)
            keys = keyed(pts)
            if keys:
                if simple:
                    tracks[os.path.normpath(smd_path)] = baked(pts, keys, frames)
                    flags = ["LX", "LY"]
                    if any(abs(pts[k][2]) > 1e-6 for k in keys):
                        flags.append("LZ")
                    if any(abs(pts[k][3]) > 1e-6 for k in keys):
                        flags.append("LZR")
                    for k in keys:
                        extra.append("\twalkframe %d %s" % (k, " ".join(flags)))
                    report["with_motion"] += 1
                    report["keys"] += len(keys)
                    report["max_keys"] = max(report["max_keys"], len(keys))
                else:
                    report["motion_on_complex"].append(names[0])
            events = []
            for i, tag in enumerate(clip.get("tags") or []):
                frame = int(round(tag[1] * max(1, frames - 1)))
                if tag[0] == "MoveEvent":
                    payload = tag[3]["MoveEvent"]
                    if len(payload) > OPTION_MAX:
                        long_events.append(payload)
                        report["long_events"] += 1
                        payload = "@%d" % len(long_events)
                    events.append((frame, i, EV_MOVE, payload))
                else:
                    a = tag[3]
                    events.append((frame, i, EV_FOOT, ("heel" if a.get("Heel") else "toe") + (" right" if a.get("Right") else " left")))
            for f in clip.get("lplant") or []:
                events.append((int(f), 100000, EV_LPLANT, ""))
            for f in clip.get("rplant") or []:
                events.append((int(f), 100001, EV_RPLANT, ""))
            for frame, _, ev, payload in sorted(events, key=lambda e: (e[1] >= 100000, e[1], e[0])):
                frame = max(0, min(frames - 1, frame))
                extra.append('\t{ event %d %d %s }' % (ev, frame, kv_quote(payload)) if payload else '\t{ event %d %d }' % (ev, frame))
                report["events"] += 1
            for n in names:
                c = clips[n]
                row = [kv_quote("seq"), kv_quote(name)]
                if c.get("from") and c["from"] != name:
                    row += [kv_quote("from"), kv_quote(c["from"])]
                if c["frames"] != frames:
                    row += [kv_quote("frames"), kv_quote(c["frames"])]
                if bool(c.get("loop")) != is_loop:
                    row += [kv_quote("loop"), kv_quote("1" if c.get("loop") else "0")]
                if c.get("ub"):
                    row += [kv_quote("ub"), kv_quote(c["ub"])]
                if "cut" in c:
                    row += [kv_quote("cut"), kv_quote(num(c["cut"]))]
                if "fall" in c:
                    row += [kv_quote("fall"), kv_quote(" ".join(num(v) for v in c["fall"]))]
                if "push" in c:
                    row += [kv_quote("push"), kv_quote(" ".join(num(v) for v in c["push"]))]
                if "aim9" in c:
                    row += [kv_quote("aim9"), kv_quote("%s %s" % (num(c["aim9"]["pitch"]), num(c["aim9"]["yaw"])))]
                if c.get("kick"):
                    row += [kv_quote("kick"), kv_quote("1")]
                if n in guns["low"]:
                    row += [kv_quote("gunlow"), kv_quote(" ".join(gnum(v) for v in guns["low"][n]))]
                src = c.get("from") or name
                if src not in gun_placed and (src in guns["hold"] or guns["undriven"].get(src)):
                    gun_placed.add(src)
                    kv_guns.append(gun_row(src, guns))
                kv_clips.append("\t\t%s { %s }" % (kv_quote(n), " ".join(row)))
                placed.add(n)
                report["clips"] += 1
            return '$sequence "%s" {\n%s\n%s\n}' % (name, body, "\n".join(extra)) if extra else m.group(0)

        text = re.sub(r'^\$sequence "([^"]+)" \{\n(.*?)\n\}', rewrite, text, flags=re.S | re.M)
        text, n_roots = re.subn(r'^(\$definebone "[^"]+") ""', r'\1 "%s"' % ROOT_BONE, text, flags=re.M)
        first = text.find("$definebone")
        if first >= 0:
            text = text[:first] + '$definebone "%s" "" 0 0 0 0 0 0 0 0 0 0 0 0\n' % ROOT_BONE + text[first:]
        report["roots_reparented"] = report.get("roots_reparented", 0) + n_roots
        for dp, dn, fn in os.walk(os.path.join(dst_root, lib)):
            for f in fn:
                if f.lower().endswith(".smd"):
                    p = os.path.normpath(os.path.join(dp, f))
                    add_root(p, tracks.get(p))
                    report["smd_rewritten"] = report.get("smd_rewritten", 0) + 1
        if kv_clips:
            kv = ["", "$keyvalues", "{", "\ttif_clips", "\t{"] + kv_clips + ["\t}"]
            if long_events:
                kv += ["\ttif_events", "\t{"] + ["\t\t%s %s" % (kv_quote(i + 1), kv_quote(e)) for i, e in enumerate(long_events)] + ["\t}"]
            if kv_guns:
                kv += ["\ttif_guns", "\t{"] + kv_guns + ["\t}"]
            text += "\n".join(kv + ["}", ""])
        open(qc_path + ".tmp", "w").write(text)
        os.replace(qc_path + ".tmp", qc_path)
    report["unplaced_clips"] = sorted(set(clips) - placed)
    report["frame_mismatch_count"] = len(report["frame_mismatch"])
    report["frame_mismatch"] = report["frame_mismatch"][:8]
    report["unplaced_count"] = len(report["unplaced_clips"])
    report["guns_placed"] = len(gun_placed)
    report["guns_unplaced"] = len((set(guns["hold"]) | {s for s, v in guns["undriven"].items() if v}) - gun_placed)
    report["unplaced_clips"] = report["unplaced_clips"][:12]
    print(json.dumps(report, indent=1))


main(sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4] if len(sys.argv) > 4 else None)
