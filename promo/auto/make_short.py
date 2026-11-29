#!/usr/bin/env python3
"""ショートを 1 本、自動で作る (v019 の「見せる型」を、録画の出来事ログから組み立てる)。

    python3 promo/auto/make_short.py                    # 次の管理 ID で 1 本作り、記録を書く (アップロードはしない)
    python3 promo/auto/make_short.py --dry-run          # 試し: 記録を書かない。出力は build/out/auto-dry-<キャラ>-eNNN.mp4
    python3 promo/auto/make_short.py --dry-run --char akane

24 秒の並び (時刻は v019 の e020 と同じ。台詞・帯・タップの輪もこの時刻に合わせる):
    0〜1.971     2 番目に大きい崩れの、打ち返しの直前 0.69 秒を 0.35 倍で
    1.971〜4.771 その崩れ (揺れ)
    4.771〜15.571 小さめの崩れ 3 つ (各 3.6 秒、崩れた数の少ない順)
    15.571〜17.543 いちばん大きい崩れの直前を 0.35 倍で
    17.543〜20.203 いちばん大きい崩れ (揺れ)
    20.203〜24.0  同じ所を 0.6 倍でもう一度。21 秒からストアの案内

選ぶもの (日付と管理 ID から決まる。同じ ID なら同じ結果): キャラ (phrases.json の order の順に交代)、台詞・帯の文字・タイトルの候補。
場面は auto/moments.py。使った秒は records/footage_used.csv に書くので、次からは選ばれない。
検査 (checks) に 1 つでも落ちたら、記録を書かずに止まる (終了コード 2)。場面が足りないときは終了コード 3。
"""
import argparse, copy, csv, datetime, hashlib, json, pathlib, re, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent  # promo/
REPO = ROOT.parent
sys.path.insert(0, str(ROOT / "auto"))
sys.path.insert(0, str(ROOT / "build"))
sys.path.insert(0, str(ROOT / "editor"))
import moments  # noqa: E402

PHRASES = json.loads((ROOT / "auto/phrases.json").read_text(encoding="utf-8"))
TEMPLATE = ROOT / "editor/projects/mitsuba-quiz-timing.json"   # 構成の型 (v019)
VIDEOS = ROOT / "records/videos.csv"
USED = ROOT / "records/footage_used.csv"
SLOW = 0.35
T_B, T_S, T_D, T_E, T_F = 1.971, 4.771, 15.571, 17.543, 20.203
SMALL_LEN = 3.6
BIG_POST = 2.8       # 2 番目の崩れ: 打ち返しのあと 2.8 秒
TOP_POST = 2.66      # いちばん大きい崩れ: 打ち返しのあと 2.66 秒
REPLAY = (0.05, 2.228, 0.6)  # もう一度: 打ち返しの 0.05 秒前から 2.228 秒後まで、0.6 倍
ALMOST_ALL = 0.9     # 残りのこの割合以上が崩れたら「ほぼ全部」


class NoMoments(Exception):
    pass


def pick(options, seed, slot):
    h = int(hashlib.sha256(f"{seed}:{slot}".encode()).hexdigest(), 16)
    return options[h % len(options)]


def read_videos():
    with VIDEOS.open(encoding="utf-8-sig", newline="") as f:
        r = csv.DictReader(f)
        return r.fieldnames, list(r)


def next_id(rows):
    nums = [int(m.group(1)) for r in rows if (m := re.fullmatch(r"v(\d+)", r["id"]))]
    return f"v{max(nums) + 1:03d}"


def next_char(rows):
    """前の自動の回 (と v019 のミツバ) の次のキャラ。"""
    order = PHRASES["order"]
    for r in reversed(rows):
        name = r["パターン名"]
        if name.startswith("auto-"):
            return order[(order.index(name.split("-")[-1]) + 1) % len(order)]
        if name == "mitsuba-quiz-timing":
            return order[(order.index("mitsuba") + 1) % len(order)]
    return order[0]


def window(m, kind):
    t = m["parry"]
    if kind == "small":
        return t - moments.SMALL[0], t - moments.SMALL[0] + SMALL_LEN
    if kind == "second":
        return t - moments.PRE, t + BIG_POST
    return t - moments.PRE, t + TOP_POST


def choose_moments():
    """(いちばん大きい, 2 番目, 小さめ 3 つ)。同じ録画の秒が重ならないようにする。"""
    ms = moments.all_moments()
    chosen, taken = [], []

    def free(m, kind):
        a, b = window(m, kind)
        return not any(c == m["capture"] and a < y + 0.3 and b > x - 0.3 for c, x, y in taken)

    def take(m, kind):
        a, b = window(m, kind)
        taken.append((m["capture"], a, b))
        chosen.append(m)

    bigs = [m for m in ms if m["big"] and m["count"] >= 8]
    if len(bigs) < 2:
        raise NoMoments("大きく崩れる場面 (8 個以上) が 2 つ未満")
    top = bigs[0]
    take(top, "top")
    second = next((m for m in bigs[1:] if free(m, "second")), None)
    if not second:
        raise NoMoments("2 番目の大きい場面が見つからない")
    take(second, "second")
    if second["count"] > top["count"]:
        top, second = second, top
    # 小さめは、2 番目の崩れの 6 割以下 (最低 8 個まで) の場面から、多い順に。大きい場面は後の回に残す
    cap = max(8, int(second["count"] * 0.6))
    smalls = []
    for m in ms:
        if len(smalls) == 3:
            break
        if m["small"] and 3 <= m["count"] <= cap and m not in chosen and free(m, "small"):
            take(m, "small")
            smalls.append(m)
    if len(smalls) < 3:
        raise NoMoments("小さめの場面 (3 個以上) が 3 つ未満")
    smalls.sort(key=lambda m: m["count"])
    return top, second, smalls


def peak_at(m, start):
    """揺れを始める時刻 (出力の秒)。崩れ・爆発の出来事がなければ打ち返しの 0.62 秒後。"""
    off = (m["peak"] - m["parry"]) if m["peak"] else 0.62
    return round(start + min(max(off, 0.3), 1.6), 3)


def build_spec(name, project_rel, top, second, smalls, seed):
    b = PHRASES["band"]
    parts = [
        {"src": second["src"], "from": round(second["parry"] - moments.PRE, 3), "to": second["parry"], "speed": SLOW,
         "why": f"冒頭。{second['capture']} R{second['round']} ({second['count']} 個) の打ち返しの直前を 0.35 倍で"},
        {"src": second["src"], "from": second["parry"], "to": round(second["parry"] + BIG_POST, 3),
         "why": f"{second['parry']} の JUST から {second['count']} 個崩れる"},
    ]
    taps = [T_B]
    for i, m in enumerate(smalls):
        a = round(m["parry"] - moments.SMALL[0], 3)
        parts.append({"src": m["src"], "from": a, "to": round(a + SMALL_LEN, 3),
                      "why": f"小さめ {i + 1}。{m['capture']} R{m['round']}、{m['parry']} の JUST、{m['count']} 個"})
        taps.append(round(T_S + i * SMALL_LEN + moments.SMALL[0], 3))
    parts += [
        {"src": top["src"], "from": round(top["parry"] - moments.PRE, 3), "to": top["parry"], "speed": SLOW,
         "why": f"いちばん大きい崩れの直前。{top['capture']} R{top['round']}"},
        {"src": top["src"], "from": top["parry"], "to": round(top["parry"] + TOP_POST, 3),
         "why": f"{top['parry']} の JUST から {top['count']} 個崩れる" + (f" (残り {top['remain']} 個)" if top["remain"] else "")},
        {"src": top["src"], "from": round(top["parry"] - REPLAY[0], 3), "to": round(top["parry"] + REPLAY[1], 3), "speed": REPLAY[2],
         "why": "いちばん大きい崩れを 0.6 倍でもう一度"},
    ]
    taps.append(T_E)
    by_src = {m["src"]: m["crop"] for m in [top, second, *smalls]}
    for part in parts:
        if by_src[part["src"]] != moments.CROP_DEVICE:
            part["crop"] = by_src[part["src"]]
    return {
        "name": name, "project": project_rel,
        "note": "auto/make_short.py が作った台本 (手で直さない)。",
        "parts": parts, "taps": taps, "logo_from": 3.0, "logo_to": 21.0,
        "band": [
            {"from": 0, "to": T_B, "image": pick(b["open"], seed, "band-open")},
            {"from": T_B, "to": T_S, "image": b["just"][0], "max_w": 0.6},
            {"from": T_S, "to": T_D, "image": pick(b["middle"], seed, "band-middle")},
            {"from": T_D, "to": T_E, "image": b["before_big"][0]},
            {"from": T_E, "to": 21.0, "image": b["just"][0], "max_w": 0.6},
            {"from": 21.0, "to": 24.0, "logo_space": False,
             "lines": [{"text": "iOS / Android", "size": 54}, {"text": "ストアで「PARRY BREAK」を検索", "size": 60}]},
        ],
        "slow": [[0, T_B], [T_D, T_E], [T_F, 24.0]],
        "shake": [[peak_at(second, T_B), 0.5, 12], [peak_at(top, T_E), 0.7, 18]],
    }


def build_project(name, char, lines):
    import render
    c = PHRASES["characters"][char]
    p = json.loads(TEMPLATE.read_text(encoding="utf-8"))
    p["name"] = name
    p["voice"] = {"profile": char, "lines": [{"start": t, "text": x} for t, x in zip(PHRASES["line_times"], lines)]}
    colors = {"#E9B400": c["stripe"], "#F2C230": c["dot"]}
    for scene, pose in zip(p["scenes"], c["poses"]):
        clip = f"../../build/out/quiz/{name}/{scene['id']}.mp4"
        scene["background"]["src"] = clip
        for layer in scene["layers"]:
            if layer["type"] == "video":  # 合成した映像 (帯・ゲーム・吹き出し) を載せるレイヤー
                layer["src"] = clip
            if layer["type"] == "rect" and layer.get("color") in colors:
                layer["color"] = layer["fill"] = colors[layer["color"]]
            if layer["type"] == "character":
                layer.update(src=f"../../characters/sheets/{char}_sheet.png", name=c["name"], pose=pose)
            if layer["id"] == "credit":
                layer["text"] = "AivisSpeech:" + render.VOICE_PROFILES[char]["speakerName"]
    return p


def checks_text(title, desc):
    bad = []
    for w in PHRASES["forbidden"]:
        if w in title or w in desc:
            bad.append(f"使わない言葉「{w}」が入っている")
    if len(title) > 100:
        bad.append(f"タイトルが {len(title)} 文字 (上限 100)")
    return bad


def check_video(path):
    bad = []
    dur = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(path)],
                               capture_output=True, text=True, check=True).stdout.strip())
    if abs(dur - 24.0) > 0.15:
        bad.append(f"長さが {dur:.2f} 秒 (24 秒のはず)")
    err = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-f", "null", "-"], capture_output=True, text=True).stderr.strip()
    if err:
        bad.append("最後まで読めない: " + err[:200])
    return bad


def append_csv(path, row, fields=None):
    data = path.read_bytes()
    nl = "\r\n" if b"\r\n" in data else "\n"
    with path.open("a", encoding="utf-8", newline="") as f:
        w = csv.writer(f, lineterminator=nl)
        w.writerow([row.get(k, "") for k in fields] if fields else row)


def make(char=None, dry_run=False, log=print):
    fields, rows = read_videos()
    vid = "dry" if dry_run else next_id(rows)
    char = char or next_char(rows)
    c = PHRASES["characters"][char]
    today = datetime.date.today().isoformat()
    seed = f"{vid}-{char}-{today}"
    name = f"auto-{vid}-{char}"
    top, second, smalls = choose_moments()
    almost = bool(top["ratio"] and top["ratio"] >= ALMOST_ALL)
    lines = [pick(opts, seed, f"line{i}") for i, opts in enumerate(c["lines"])]
    if almost:
        lines[5] = c["almost_all"]
    log(f"{name}: {c['name']}、いちばん大きい崩れ {top['count']} 個 ({top['capture']} {top['parry']} 秒)")

    spec_rel = f"build/quiz/{name}.json"
    project_rel = f"editor/projects/{name}.json"
    spec = build_spec(name, project_rel, top, second, smalls, seed)
    project = build_project(name, char, lines)
    (ROOT / spec_rel).write_text(json.dumps(spec, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (ROOT / project_rel).write_text(json.dumps(project, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    import make_quiz_clips, render
    try:
        make_quiz_clips.build(ROOT / spec_rel)
        result = render.export(project, lambda m, f=None: None)
    except (SystemExit, render.ExportError, render.ProjectError) as e:  # 台詞のはみ出しなど。この 1 本だけ止める
        log(f"検査に落ちた: {e}")
        return {"ok": False, "name": name, "path": "", "problems": [str(e)]}
    out = REPO / result["path"] if not pathlib.Path(result["path"]).is_absolute() else pathlib.Path(result["path"])

    title = pick(PHRASES["titles_almost_all"] if almost else PHRASES["titles"], seed, "title").format(
        count=top["count"], remain=top["remain"] or "")
    desc = PHRASES["description"].format(count=top["count"], name=c["name"],
                                         speaker=render.VOICE_PROFILES[char]["speakerName"])
    problems = [f"{x['name']}: {x['detail']}" for x in result["checks"] if not x["ok"]]
    problems += checks_text(title, desc) + check_video(out)
    if problems:
        log("検査に落ちた: " + " / ".join(problems))
        return {"ok": False, "name": name, "path": str(out), "problems": problems}
    if dry_run:
        log(f"試しの書き出し: {out}")
        return {"ok": True, "id": None, "name": name, "path": str(out), "title": title}

    rel = out.relative_to(REPO).as_posix()
    append_csv(VIDEOS, {"id": vid, "作成日": today, "パターン名": name, "タイトル": title,
                        "説明文": desc.splitlines()[0], "ファイルパス": rel, "長さ(秒)": "24"}, fields)
    for part in spec["parts"]:
        cap = pathlib.Path(part["src"]).parent.name
        append_csv(USED, [cap, part["from"], part["to"], out.stem, vid, part["why"]])
    post = (f"=== YouTube ===\n[タイトル]\n{title}\n\n[説明文]\n{desc}\n\n=== 管理 ===\n管理ID: {vid}\n"
            f"YouTube のタグ欄に入れる: {vid}\n動画ファイル: {rel}(24 秒)\n"
            f"構成: promo/{project_rel}。映像の台本は promo/{spec_rel}\n"
            f"auto/make_short.py が自動で作った回 (v019 の見せる型)。出演: {c['name']}。人の確認はしていない。\n")
    (ROOT / f"posts/{vid}.txt").write_text(post, encoding="utf-8")
    log(f"記録した: {vid} {title}")
    return {"ok": True, "id": vid, "name": name, "path": rel, "title": title}


def check_phrases():
    """台詞の候補を全部声にして、どの組み合わせでも重ならず 24 秒に収まるかを確かめる (AivisSpeech が要る)。
    それぞれの枠の候補を、ほかの枠をいちばん長い候補にした台本に入れて試す。"""
    import render
    bad = 0
    for ch, c in PHRASES["characters"].items():
        slots = [list(o) for o in c["lines"]]
        slots[5] = slots[5] + [c["almost_all"]]
        longest = [max(o, key=len) for o in slots]
        for i, opts in enumerate(slots):
            for x in opts:
                lines = list(longest)
                lines[i] = x
                _, prob = render.voice_timing([{"start": t, "text": s} for t, s in zip(PHRASES["line_times"], lines)],
                                              24.0, profile=ch)
                for p in prob:
                    print(f"{c['name']}「{x}」: {p}")
                    bad += 1
    print("問題なし" if not bad else f"問題 {bad} 件")
    return bad == 0


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--char", choices=PHRASES["order"])
    ap.add_argument("--check-phrases", action="store_true", help="phrases.json の台詞が全部収まるかを確かめるだけ")
    a = ap.parse_args()
    if a.check_phrases:
        sys.exit(0 if check_phrases() else 1)
    try:
        r = make(a.char, a.dry_run)
    except NoMoments as e:
        print(f"場面が足りない: {e}")
        sys.exit(3)
    sys.exit(0 if r["ok"] else 2)
