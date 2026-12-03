import glob, json, math, os, re, struct, sys

EV_MOVE, EV_FOOT, EV_LPLANT, EV_RPLANT = 4701, 4702, 4703, 4704


def cstr(d, o):
    return d[o:d.index(b"\0", o)].decode("latin1")


def read_model(path):
    d = open(path, "rb").read()
    nanim, animidx, nseq, seqidx = struct.unpack_from("<iiii", d, 180)
    kvidx, kvsize = struct.unpack_from("<ii", d, 312)
    anims = []
    for i in range(nanim):
        o = animidx + i * 100
        fps, flags, frames, nmov, movidx = struct.unpack_from("<fiiii", d, o + 8)
        moves = []
        for k in range(nmov):
            m = o + movidx + k * 44
            endframe, mflags, v0, v1, angle = struct.unpack_from("<iifff", d, m)
            vec = struct.unpack_from("<3f", d, m + 20)
            pos = struct.unpack_from("<3f", d, m + 32)
            moves.append((endframe, v0, v1, angle, vec, pos))
        anims.append({"fps": fps, "frames": frames, "moves": moves})
    seqs = {}
    for i in range(nseq):
        o = seqidx + i * 212
        label, act, flags, activity, actw, nev, evidx = struct.unpack_from("<iiiiiii", d, o + 4)
        animindexindex = struct.unpack_from("<i", d, o + 60)[0]
        a = struct.unpack_from("<h", d, o + animindexindex)[0]
        events = []
        for k in range(nev):
            e = o + evidx + k * 80
            cycle, ev, typ = struct.unpack_from("<fii", d, e)
            opt = d[e + 12:e + 76].split(b"\0")[0].decode("latin1")
            events.append((cycle, ev, opt))
        seqs[cstr(d, o + label)] = {"flags": flags, "anim": anims[a], "events": events}
    kv = d[kvidx:kvidx + kvsize].split(b"\0")[0].decode("latin1") if kvsize > 0 else ""
    return seqs, kv


def parse_kv(text):
    toks = [a if (b == "" and c == "") else (b or c) for a, b, c in re.findall(r'"([^"]*)"|([{}])|([^\s{}"]+)', text)]
    pos = 0

    def block():
        nonlocal pos
        out = {}
        while pos < len(toks) and toks[pos] != "}":
            key = toks[pos]; pos += 1
            if toks[pos] == "{":
                pos += 1
                out[key] = block()
                pos += 1
            else:
                out[key] = toks[pos]; pos += 1
        return out
    return block()


def move_at(moves, frame):
    px = py = pz = yaw = 0.0
    prev = 0
    for endframe, v0, v1, angle, vec, pos in moves:
        if endframe >= frame:
            span = endframe - prev
            f = (frame - prev) / span if span > 0 else 1.0
            d = v0 * f + 0.5 * (v1 - v0) * f * f
            return px + d * vec[0], py + d * vec[1], pz + d * vec[2], yaw * (1 - f) + angle * f
        prev = endframe
        px, py, pz = pos
        yaw = angle
    return px, py, pz, yaw


def unwrap(moves):
    out, last = [], 0.0
    for endframe, v0, v1, angle, vec, pos in moves:
        while angle - last > 180: angle -= 360
        while angle - last < -180: angle += 360
        last = angle
        out.append((endframe, v0, v1, angle, vec, pos))
    return out


def r1(v):
    return math.floor(v * 10 + 0.5) / 10


def build(models_dir):
    clips = {}
    for path in sorted(glob.glob(os.path.join(models_dir, "*.mdl"))):
        seqs, kvtext = read_model(path)
        kv = parse_kv(kvtext) if kvtext else {}
        kv = kv.get("mdlkeyvalue", kv)
        longs = kv.get("tif_events", {})
        for name, row in kv.get("tif_clips", {}).items():
            s = seqs[row["seq"]]
            a = s["anim"]
            frames = int(row["frames"]) if "frames" in row else a["frames"]
            moves = unwrap(a["moves"])
            dur = (frames - 1) / 30.0
            c = {"seq": row["seq"]}
            if "ub" in row:
                c["ub"] = row["ub"]
            if "aim9" in row:
                p, y = row["aim9"].split()
                c["aim9"] = {"pitch": float(p), "yaw": float(y)}
            if row.get("kick") == "1":
                c["kick"] = True
            if "cut" in row:
                c["cut"] = float(row["cut"])
            for k in ("fall", "push"):
                if k in row:
                    c[k] = [float(v) for v in row[k].split()]
            x, y, _, yaw = move_at(moves, frames - 1)
            if "move" in row:
                x, y, yaw = [float(v) for v in row["move"].split()]
            c.update({"from": row.get("from", row["seq"]), "dur": round(dur, 3), "frames": frames,
                      "loop": (row["loop"] == "1") if "loop" in row else bool(s["flags"] & 1),
                      "move": [r1(x), r1(y), r1(yaw)], "speed": r1(math.hypot(x, y) / max(0.01, dur)), "curve": []})
            rises = any(m[5][2] != 0 for m in moves)
            if rises:
                c["zcurve"] = []
            for f in range(0, frames, 3):
                px, py, pz, pyaw = move_at(moves, f)
                c["curve"] += [r1(px), r1(py), r1(pyaw)]
                if rises:
                    c["zcurve"].append(r1(pz))
            span = max(1, a["frames"] - 1)
            tags, lplant, rplant = [], [], []
            for cycle, ev, opt in s["events"]:
                t = round(cycle, 3)
                if ev == EV_MOVE:
                    if opt.startswith("@"):
                        opt = longs[opt[1:]]
                    tags.append(["MoveEvent", t, t, {"MoveEvent": opt}])
                elif ev == EV_FOOT:
                    tags.append(["Foot", t, t, {"Heel": opt.startswith("heel"), "Right": opt.endswith("right")}])
                elif ev == EV_LPLANT:
                    lplant.append(int(math.floor(cycle * span + 0.5)))
                elif ev == EV_RPLANT:
                    rplant.append(int(math.floor(cycle * span + 0.5)))
            if tags:
                c["tags"] = tags
            c["lplant"], c["rplant"] = lplant, rplant
            clips[name] = c
    return clips


if __name__ == "__main__":
    out = build(sys.argv[1])
    json.dump(out, open(sys.argv[2], "w"), sort_keys=True)
    print("%d clips -> %s" % (len(out), sys.argv[2]))
