#!/usr/bin/env python3
"""タイミング問題のショート(型を変える実験)の映像を、24 秒ぶん 1 本に合成して、編集ツールの 4 場面に切り分ける。

画面の配分 (design/shorts-modes.md の「画面の配分」。2026-11-24 の e009 で決め直した):
    y=150〜360   文字の帯 (問い・案内。3 秒から右に PARRY BREAK のロゴ)
    y=370〜1110  ゲーム (横幅いっぱい 1080×740、盤面の全体。左右は切らない)。重ねるのはタップの輪・「右側をタップ」・「自動プレイ映像」だけ
    y=1120〜1350 吹き出し (キャラの頭の右、x 390〜880)
    y=1120〜1870 キャラ (編集ツールのレイヤー、高さ 750)。体は下の説明と重なってよい。パドルにかからないよう、ゲームの下から始める
ここで作るのは y=150〜1350 の 1080×1200。キャラと声は編集ツールが付ける。

    python3 promo/build/make_quiz_clips.py promo/build/quiz/mitsuba-quiz-timing.json

台本 (JSON) に、つなぐ録画・帯の文字・タップの輪の時刻・台詞を書く。台詞は編集ツールの構成と同じものを使う。
出力は promo/build/out/quiz/<名前>/{full,intro,parry,collapse,outro}.mp4 (git 外)。
"""
import json, pathlib, subprocess, sys, tempfile
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent  # promo/
FONT = ROOT / "build/fonts/NotoSansCJK-Black.ttc"
LOGO = ROOT / "assets/logo/title-logo.png"
W, H = 1080, 1200            # 合成する絵 (編集ツールでは y=150 に置く)
BG = (0xFD, 0xF3, 0xD3)      # ミツバの地の色
INK = (0x3A, 0x24, 0x14)     # 文字の色
ACCENT = (0xD9, 0x48, 0x0F)  # 「ここっ!」など
BAND = (0, 210)              # 帯 (この絵の中の y)
GAME = (0, 220, 1080, 740)   # ゲームの x, y, 幅, 高さ
CROP = (440, 40, 1520, 1040)  # 録画 (2400×1080) から切る範囲
BUBBLE = (390, 970, 490, 230)  # 吹き出しの x, y, 幅, 高さ。キャラの頭の右。右端 880 は右のボタン列 (x>930) にかからない
SCENES = [("intro", 0, 3), ("parry", 3, 8), ("collapse", 11, 8), ("outro", 19, 5)]
FPS = 30
TOTAL = 24.0


def font(size):
    return ImageFont.truetype(str(FONT), size)


def text_png(path, lines, w, h, sizes, colors, align="center"):
    """帯の文字。lines は行のリスト、sizes と colors は行ごと。"""
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    fonts = [font(s) for s in sizes]
    heights = [d.textbbox((0, 0), t, font=f)[3] - d.textbbox((0, 0), t, font=f)[1] for t, f in zip(lines, fonts)]
    gap = 16
    y = (h - sum(heights) - gap * (len(lines) - 1)) // 2
    for t, f, c, hh in zip(lines, fonts, colors, heights):
        box = d.textbbox((0, 0), t, font=f)
        tw = box[2] - box[0]
        x = (w - tw) // 2 if align == "center" else 0
        d.text((x - box[0], y - box[1]), t, font=f, fill=c)
        y += hh + gap
    im.save(path)


def band_png(path, b, w, h):
    """帯の 1 枚。"image" があれば、ミツバの飾り文字の画像を枠に収める。"sub" は下に小さくフォントで添える。
    "image" が無ければ、"lines" をフォントで書く (小さな注記などに使う)。"""
    if "image" not in b:
        rows = b["lines"]
        text_png(path, [r["text"] for r in rows], w, h, [r.get("size", 80) for r in rows],
                 [ACCENT if r.get("accent") else INK for r in rows])
        return
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sub_h = 0
    if b.get("sub"):
        f = font(b.get("sub_size", 30))
        d = ImageDraw.Draw(im)
        box = d.textbbox((0, 0), b["sub"], font=f)
        sub_h = box[3] - box[1] + 12
        d.text(((w - (box[2] - box[0])) / 2 - box[0], h - sub_h - box[1]), b["sub"], font=f, fill=INK)
    art = Image.open(ROOT / b["image"]).convert("RGBA")
    art = art.crop(art.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox())
    k = min(w * b.get("max_w", 0.95) / art.width, (h - sub_h - 8) * b.get("max_h", 1.0) / art.height)
    art = art.resize((max(1, int(art.width * k)), max(1, int(art.height * k))), Image.LANCZOS)
    im.alpha_composite(art, ((w - art.width) // 2, (h - sub_h - art.height) // 2))
    im.save(path)


TAIL_PAD = 70            # 吹き出しの画像の左に足す余白 (しっぽがキャラの頭の方へ伸びるため)
TAIL_TIP = (352, 1188)   # しっぽの先 (合成する絵の中の座標)。キャラの頭の右上 (リボンの右) のすぐ手前。どのポーズでも頭の位置はほぼ同じ


def bubble_png(path, text):
    """吹き出し: 白の楕円に濃い茶の縁。しっぽは楕円の左下から、キャラの頭の右上へ斜めに伸ばす。文字は 1〜2 行。
    画像は左に TAIL_PAD だけ広い (重ねる位置は BUBBLE の x から TAIL_PAD を引く)。"""
    import math
    w, h, L = BUBBLE[2], BUBBLE[3], TAIL_PAD
    im = Image.new("RGBA", (w + L, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx, cy = L + (40 + w - 6) / 2, h / 2
    rx, ry = (w - 46) / 2, (h - 12) / 2
    tip = (TAIL_TIP[0] - BUBBLE[0] + L, TAIL_TIP[1] - BUBBLE[1])

    def on_ellipse(deg, k=1.0):
        a = math.radians(deg)
        return (cx + (rx * k) * math.cos(a), cy + (ry * k) * math.sin(a))

    outer = [on_ellipse(176), tip, on_ellipse(142)]
    d.polygon(outer, fill=INK)
    d.ellipse((L + 40, 6, L + w - 6, h - 6), fill=INK)
    # 白い内側のしっぽ: 縁の太さぶん、先を内側へ詰める
    gx = sum(p[0] for p in outer) / 3
    gy = sum(p[1] for p in outer) / 3
    inner_tip = (tip[0] + (gx - tip[0]) * 0.16, tip[1] + (gy - tip[1]) * 0.16)
    d.polygon([on_ellipse(174, 0.93), inner_tip, on_ellipse(144, 0.93)], fill="white")
    d.ellipse((L + 48, 14, L + w - 14, h - 14), fill="white")
    # 句読点のあとで 2 行に分ける (長いときだけ)。句読点が無ければ、言葉の途中では切らずに文字を小さくする
    f = font(54)
    lines = [text]
    # 「!?」や「。…」のように記号が続く所では切らない (2 行目が記号だけになるため)
    cuts = [i for i, ch in enumerate(text[:-1]) if ch in "、。? !" and text[i + 1] not in "、。?!？！…"]
    if d.textlength(text, font=f) > w - 130 and cuts:
        cut = max(cuts, key=lambda i: -abs(i - len(text) / 2))
        lines = [text[:cut + 1].strip(), text[cut + 1:].strip()]
    while max(d.textlength(t, font=f) for t in lines) > w - 120:
        f = font(f.size - 2)
    lh = f.size + 14
    y = (h - lh * len(lines)) // 2 + 4
    for t in lines:
        tw = d.textlength(t, font=f)
        d.text((L + 48 + (w - 62 - tw) / 2, y), t, font=f, fill=INK)
        y += lh
    im.save(path)


def ring_png(path):
    """タップの輪: 白の点と細い円に、細い暗い縁。100px の正方形 (広がる大きさの上限)。"""
    s = 400  # 大きく描いて縮める
    im = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((4, 4, s - 4, s - 4), outline=(30, 20, 20, 230), width=26)
    d.ellipse((12, 12, s - 12, s - 12), outline="white", width=12)
    r = 26
    d.ellipse((s / 2 - r - 6, s / 2 - r - 6, s / 2 + r + 6, s / 2 + r + 6), fill=(30, 20, 20, 230))
    d.ellipse((s / 2 - r, s / 2 - r, s / 2 + r, s / 2 + r), fill="white")
    im.resize((100, 100), Image.LANCZOS).save(path)


def label_png(path, text, size=26):
    f = font(size)
    tmp = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
    box = tmp.textbbox((0, 0), text, font=f)
    w, h = box[2] - box[0] + 24, box[3] - box[1] + 16
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((0, 0, w - 1, h - 1), radius=8, fill=(20, 14, 18, 190))
    d.text((12 - box[0], 8 - box[1]), text, font=f, fill="white")
    im.save(path)


def run(*args):
    subprocess.run(["ffmpeg", "-v", "error", "-y", *map(str, args)], check=True)


def atempo(speed):
    chain, s = [], speed
    while s < 0.5:
        chain.append("atempo=0.5"); s /= 0.5
    chain.append(f"atempo={s:g}")
    return ",".join(chain)


def game_track(spec, work):
    """録画をつないで GAME の大きさ・30fps・48kHz の 24 秒にする。"""
    parts = []
    for i, p in enumerate(spec["parts"]):
        src, a, b, speed = ROOT / p["src"], p["from"], p["to"], p.get("speed", 1.0)
        out = work / f"part{i}.mp4"
        x, y, w, h = p.get("crop", CROP)  # エミュレーターの録画は盤面の位置が違う (auto/moments.py の crop_for)
        run("-ss", a, "-t", b - a, "-i", src,
            "-vf", f"crop={w}:{h}:{x}:{y},scale={GAME[2]}:{GAME[3]}:flags=neighbor,setpts=(PTS-STARTPTS)/{speed},fps={FPS}",
            "-af", f"asetpts=PTS-STARTPTS,{atempo(speed)},aresample=48000,volume={p.get('volume', 1.0)}",
            "-t", f"{(b - a) / speed:.3f}", "-c:v", "libx264", "-crf", "14", "-preset", "fast", "-pix_fmt", "yuv420p",
            "-c:a", "pcm_s16le", "-ac", "2", out.with_suffix(".mkv"))
        parts.append(out.with_suffix(".mkv"))
    n = len(parts)
    out = work / "game.mkv"
    run(*[x for p in parts for x in ("-i", p)], "-filter_complex",
        "".join(f"[{i}:v][{i}:a]" for i in range(n)) + f"concat=n={n}:v=1:a=1[v][a]",
        "-map", "[v]", "-map", "[a]", "-t", TOTAL, "-c:v", "libx264", "-crf", "14", "-preset", "fast",
        "-pix_fmt", "yuv420p", "-c:a", "pcm_s16le", out)
    return out


def tap_sound(path):
    """「トッ」: 短く乾いた音 (0.06 秒)。この道具で作る (外の素材は使わない)。"""
    run("-f", "lavfi", "-i",
        "aevalsrc='0.55*sin(2*PI*1400*t)*exp(-t*90)+0.35*sin(2*PI*320*t)*exp(-t*60)':s=48000:d=0.08",
        "-ac", "2", path)


def shake_expr(spec, base, freq):
    """崩れる瞬間の短い揺れ。spec["shake"] = [[秒, 長さ, 振れ幅px (省略時 10)], ...]。振れ幅から 0 へ減る。"""
    terms = [f"between(t,{x[0]},{x[0] + x[1]})*{x[2] if len(x) > 2 else 10}*(1-(t-{x[0]})/{x[1]})*sin((t-{x[0]})*{freq}*6.283)"
             for x in spec.get("shake", [])]
    return f"{base}+" + "+".join(terms) if terms else str(base)


def build(spec_path):
    spec = json.loads(pathlib.Path(spec_path).read_text(encoding="utf-8"))
    project = json.loads((ROOT / spec["project"]).read_text(encoding="utf-8"))
    sys.path.insert(0, str(ROOT / "editor"))
    import render
    lines, problems = render.voice_timing(project["voice"]["lines"], TOTAL, profile=project["voice"]["profile"])
    if problems:
        raise SystemExit("台詞の時刻に問題があります: " + " / ".join(problems))
    out_dir = ROOT / "build/out/quiz" / spec["name"]
    out_dir.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        work = pathlib.Path(tmp)
        game = game_track(spec, work)
        # 重ねる絵と時刻: (png, x, y, 出す秒, 消す秒, 動き)
        overlays = []
        bx, by, bw, bh = 40, BAND[0], 1000, BAND[1] - BAND[0]
        for i, b in enumerate(spec["band"]):
            p = work / f"band{i}.png"
            band_png(p, b, bw - (230 if b.get("logo_space", True) else 0), bh)
            overlays.append((p, bx, by, b["from"], b["to"], None))
        logo = work / "logo.png"
        Image.open(LOGO).convert("RGBA").resize((220, 110), Image.LANCZOS).save(logo)
        overlays.append((logo, W - 40 - 220, (BAND[1] - 110) // 2, spec["logo_from"], spec.get("logo_to", TOTAL), None))
        auto = work / "auto.png"
        label_png(auto, "自動プレイ映像", 22)
        overlays.append((auto, GAME[0] + GAME[2] - Image.open(auto).width - 12, GAME[1] + GAME[3] - 46, 0, TOTAL, None))
        slow = work / "slow.png"
        label_png(slow, "スロー", 24)
        for t0, t1 in spec.get("slow", []):
            overlays.append((slow, GAME[0] + 12, GAME[1] + GAME[3] - 46, t0, t1, None))
        ring, tap_label = work / "ring.png", work / "tap.png"
        ring_png(ring)
        label_png(tap_label, "右側をタップ", 28)
        rx, ry = GAME[0] + int(GAME[2] * 0.80), GAME[1] + int(GAME[3] * 0.62)
        for t in spec["taps"]:
            overlays.append((ring, rx, ry, t, t + 0.28, "ring"))
            overlays.append((tap_label, rx - 90, ry + 62, t, t + 0.5, None))
        for i, line in enumerate(lines):
            p = work / f"bubble{i}.png"
            bubble_png(p, line["text"])
            end = min(line["end"] + 0.25, lines[i + 1]["start"] if i + 1 < len(lines) else TOTAL)
            overlays.append((p, BUBBLE[0] - TAIL_PAD, BUBBLE[1], line["start"], end, None))
        tap = work / "tap.wav"
        tap_sound(tap)
        # 合成
        gx, gy, gw, gh = GAME
        inputs = ["-f", "lavfi", "-i", f"color=c=0x{BG[0]:02X}{BG[1]:02X}{BG[2]:02X}:s={W}x{H}:r={FPS}:d={TOTAL}", "-i", game]
        chain = [f"[0:v]drawbox=x={gx - 8}:y={gy - 8}:w={gw + 16}:h={gh + 16}:color=0x1E1B24:t=fill[bg]",
                 "[bg][1:v]overlay=x='%s':y='%s':eval=frame[v0]" % (shake_expr(spec, gx, 13), shake_expr(spec, gy, 17))]
        last = "v0"
        for k, (png, x, y, t0, t1, motion) in enumerate(overlays):
            idx = k + 2
            inputs += ["-loop", "1", "-framerate", str(FPS), "-t", str(TOTAL), "-i", png]
            if motion == "ring":  # 60px → 100px に広がりながら消える (0.28 秒)
                pre = (f"[{idx}:v]format=rgba,scale=w='60+40*min(1,max(0,(t-{t0})/0.28))':h=-1:eval=frame,"
                       f"colorchannelmixer=aa=1[o{k}]")
                chain.append(pre)
                chain.append(f"[{last}][o{k}]overlay=x={x}-w/2:y={y}-h/2:eval=frame:enable='gte(t,{t0})*lt(t,{t1})'[m{k}]")
            else:
                chain.append(f"[{idx}:v]format=rgba[o{k}]")
                chain.append(f"[{last}][o{k}]overlay=x={x}:y={y}:enable='gte(t,{t0:.3f})*lt(t,{t1:.3f})'[m{k}]")
            last = f"m{k}"
        tap_idx = len(overlays) + 2
        inputs += ["-i", tap]
        delays = "".join(f"[{tap_idx}:a]adelay={int(t * 1000)}|{int(t * 1000)},volume=0.8[t{i}];" for i, t in enumerate(spec["taps"]))
        mix = "[1:a]" + "".join(f"[t{i}]" for i in range(len(spec["taps"])))
        chain.append(delays + mix + f"amix=inputs={len(spec['taps']) + 1}:duration=first:normalize=0[a]")
        full = out_dir / "full.mp4"
        run(*inputs, "-filter_complex", ";".join(chain), "-map", f"[{last}]", "-map", "[a]", "-t", TOTAL,
            "-c:v", "libx264", "-crf", "16", "-preset", "medium", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", full)
    for name, start, dur in SCENES:
        run("-ss", start, "-t", dur, "-i", full, "-c:v", "libx264", "-crf", "16", "-preset", "medium",
            "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", out_dir / f"{name}.mp4")
    print(out_dir)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    build(sys.argv[1])
