#!/usr/bin/env python3
"""録画の出来事ログ (events.json) から、ショートに使える「崩れる場面」を探す。

    python3 promo/auto/moments.py            # 候補を、崩れた数の多い順に表で出す
    python3 promo/auto/moments.py --all      # ショートで使った秒も含めて出す

場面 = JUST の打ち返し (parry、grade=just) 1 回と、そこから次の打ち返しまで (最長 COUNT_WINDOW 秒) に
壊れたり落ちたりしたブロックの数 (BlockDestroyed と BlockFell)。
v019 で手で選んだ場面 (デイリー R18 の 31.79 秒、残り 51 個中 50 個) と同じ数え方。

使えない場面:
- 場面の秒の中に、ラウンドの帯 (banner の表示中と、映像で見つけた案内の帯)・取り逃し (miss)・ラウンドの切り替わりがある
- 録画の使える終わり (safe_end) を超える
- records/footage_used.csv に書いた秒と重なる (同じ録画を 2 度使わない)
"""
import csv, json, pathlib, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent  # promo/
RAW = ROOT / "capture/raw"
USED_CSV = ROOT / "records/footage_used.csv"

COUNT_WINDOW = 3.0     # 打ち返しから数える長さの上限 (秒)
BANNER_SHOW = 1.5      # ラウンドの帯が出ている長さ (v019 の目視: R18 の帯 29.54 秒の名残は 31.0 秒まで)
PRE = 0.69             # 打ち返しの前に見せる長さ (スローの元の秒数)
POST_BIG = 2.8         # 大きい崩れで、打ち返しのあとに見せる長さ (make_short.py の 2 番目の崩れと同じ)
SMALL = (0.4, 3.2)     # 小さめの場面: 打ち返しの前と後
BREAK = ("BlockDestroyed", "BlockFell")
STOP = ("miss", "round_cleared", "round_started", "stage_completed", "BossPhaseChanged")


def used_ranges():
    """footage_used.csv の (録画, 開始秒, 終了秒)。"""
    out = []
    if USED_CSV.exists():
        with USED_CSV.open(encoding="utf-8-sig") as f:
            for r in csv.DictReader(f):
                out.append((r["録画"], float(r["開始秒"]), float(r["終了秒"])))
    return out


def overlaps(used, capture, a, b, margin=0.3):
    return any(c == capture and a < ub + margin and b > ua - margin for c, ua, ub in used)


def panels(capture_dir):
    """ラウンドの案内の帯 (「ROUND 3」と説明文の横長の帯) が映っている区間 [(開始秒, 終了秒)]。
    エンドレスとステージでは、帯が 3〜5 秒残る。出来事ログには消えた時刻がないので、映像から見つける。
    帯の上下は盤面の横幅いっぱいの白い線なので、白い画素が 85% 以上の行が 2 行以上あるコマを「帯あり」とする。
    結果は録画の隣の panels.json に残す (録画は変わらないので、次からはそれを読む)。"""
    cache = capture_dir / "panels.json"
    if cache.exists():
        return [tuple(x) for x in json.loads(cache.read_text())]
    from PIL import Image
    w, h, fps = 370, 250, 4
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(capture_dir / "capture.mp4"), "-vf",
                          f"fps={fps},crop=1480:1000:460:40,scale={w}:{h}:flags=area,format=gray", "-f", "rawvideo", "-"],
                         capture_output=True, check=True).stdout
    on = []
    for i in range(len(raw) // (w * h)):
        im = Image.frombytes("L", (w, h), raw[i * w * h:(i + 1) * w * h])
        rows = im.point(lambda p: 255 if p > 170 else 0).resize((1, h), Image.BOX)
        on.append(sum(v > 216 for v in rows.tobytes()) >= 2)
    out, start = [], None
    for i, v in enumerate(on + [False]):
        if v and start is None:
            start = i
        if not v and start is not None:
            out.append((round(start / fps - 0.25, 2), round(i / fps + 0.25, 2)))  # コマの間を前後 0.25 秒ずつ余分に
            start = None
    cache.write_text(json.dumps(out))
    return out


CROP_DEVICE = [440, 40, 1520, 1040]    # 実機 (moto g66j 5G)。make_quiz_clips.py の CROP と同じ
CROP_EMULATOR = [383, 40, 1520, 1040]  # エミュレーター (promo_2400x1080)。盤面は x 300〜2099 (実機は 357〜2157) で 57px 左


def crop_for(capture_dir):
    """録画から切り出す範囲。capture.json の端末がエミュレーターなら、盤面の位置に合わせてずらす。"""
    try:
        device = json.loads((capture_dir / "capture.json").read_text()).get("device", "")
    except (OSError, ValueError):
        device = ""
    return CROP_EMULATOR if device.startswith("emulator") else CROP_DEVICE


def load(capture_dir):
    d = json.loads((capture_dir / "events.json").read_text(encoding="utf-8"))
    ev = sorted((e for e in d["events"] if e.get("video_s") is not None), key=lambda e: e["video_s"])
    # 使える終わり: 録画の長さ。ログを途中までしか使わない録画 (through_seq) は、ログの最後まで。
    # events.json の safe_end は「最初のボスより前」まで縮めてあるが、ここではボスのラウンドだけを外す (boss_ranges)。
    end = d.get("duration") or ev[-1]["video_s"]
    if (d.get("alignment") or {}).get("through_seq") is not None:
        end = min(end, ev[-1]["video_s"])
    # エンドレスは R10 (最初のボス) より前で切る (distribution-plan.md の決まり)
    for e in ev:
        if e["type"] == "round_started" and e.get("mode") == "endless" and e.get("number", 0) >= 10:
            end = min(end, e["video_s"] - 0.2)
            break
    return d, ev, end


def boss_ranges(ev, end):
    """ボスのラウンド (round_started の boss が入っている) の区間。ボスは動画で見せない。"""
    starts = [e for e in ev if e["type"] == "round_started"]
    out = []
    for i, e in enumerate(starts):
        if e.get("boss") is not None:
            nxt = starts[i + 1]["video_s"] if i + 1 < len(starts) else end + 1
            out.append((e["video_s"] - 0.2, nxt))
    return out


def scan(capture_dir, used, include_used=False):
    """1 本の録画の場面の一覧。"""
    d, ev, end = load(capture_dir)
    name = capture_dir.name
    # ラウンドごとの、壊れたブロックの合計 (クリアしたラウンドなら、それが最初の数)
    total, cleared = {}, set()
    for e in ev:
        if e["type"] in BREAK:
            total[e["round"]] = total.get(e["round"], 0) + 1
        if e["type"] == "round_cleared":
            cleared.add(e["round"])
    bad = list(panels(capture_dir)) + boss_ranges(ev, end)  # 映ってはいけない秒の区間
    for e in ev:
        t = e["video_s"]
        if e["type"] == "banner":
            bad.append((t, t + BANNER_SHOW))
        elif e["type"] in STOP:
            bad.append((t - 0.15, t + 0.15))
    parries = [e for e in ev if e["type"] == "parry"]
    out = []
    for i, p in enumerate(parries):
        if p.get("grade") != "just" or p.get("target") != "ball":
            continue
        t = p["video_s"]
        nxt = parries[i + 1]["video_s"] if i + 1 < len(parries) else t + COUNT_WINDOW
        until = min(nxt, t + COUNT_WINDOW)
        hits = [e for e in ev if e["type"] in BREAK and t <= e["video_s"] < until]
        if not hits:
            continue
        before = sum(1 for e in ev if e["type"] in BREAK and e["round"] == p["round"] and e["video_s"] < t)
        remain = total.get(p["round"], 0) - before if p["round"] in cleared else None
        peak = next((e["video_s"] for e in ev if t < e["video_s"] < until and e["type"] in ("collapse", "BlastExploded")), None)
        m = {"capture": name, "src": f"capture/raw/{name}/capture.mp4", "mode": p.get("mode"), "round": p["round"],
             "parry": round(t, 3), "count": len(hits), "remain": remain,
             "ratio": round(len(hits) / remain, 3) if remain else None,
             "peak": round(peak, 3) if peak else None, "quiz": "-quiz-" in name, "crop": crop_for(capture_dir)}
        # 大きい場面 (前 PRE 秒〜後 POST_BIG 秒) と小さめの場面 (SMALL) のどちらに使えるか
        for kind, a, b in (("big", t - PRE, t + POST_BIG), ("small", t - SMALL[0], t + SMALL[1])):
            ok = a >= 0.5 and b <= end and not any(a < y and b > x for x, y in bad)
            if ok and not include_used and overlaps(used, name, a, b):
                ok = False
            m[kind] = ok
        if m["big"] or m["small"]:
            out.append(m)
    return out


def all_moments(include_used=False):
    used = used_ranges()
    found = []
    for d in sorted(RAW.glob("long-*")):
        if (d / "events.json").exists() and (d / "capture.mp4").exists():
            found += scan(d, used, include_used)
    # 崩れた数の多い順 (同じ数なら、タイミング問題用に撮った録画を先に)
    found.sort(key=lambda m: (-m["count"], not m["quiz"]))
    return found


if __name__ == "__main__":
    ms = all_moments("--all" in sys.argv)
    print(f"{len(ms)} 件 (大きい場面に使える {sum(m['big'] for m in ms)}、小さめに使える {sum(m['small'] for m in ms)})")
    for m in ms[:40]:
        remain = "" if m["remain"] is None else f"/ 残り {m['remain']}"
        use = ("大" if m["big"] else "  ") + ("小" if m["small"] else "  ")
        print(f"{m['capture'][:44]:44} R{m['round']:<3} {m['parry']:7.2f} 秒  {m['count']:3} 個 {remain:10} {use}")
