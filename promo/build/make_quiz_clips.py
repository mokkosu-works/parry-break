#!/usr/bin/env python3
"""タイミング問題のショート(実験 1 本目)の、場面ごとのゲーム映像を作る。

編集ツール (promo/editor) は 4 場面 (3・8・8・5 秒) で、1 場面に映像は 1 本、文字は場面の間ずっと出る。
問題 → 答え → スロー、のように場面の中で中身を変えるため、ゲーム映像はここで先につなぎ、
スロー・文字の出し入れも焼き込んでおく。編集ツールは、できた映像を「ゲーム映像」のレイヤーで使う。

    python3 promo/build/make_quiz_clips.py            # 全部の場面を作る
    python3 promo/build/make_quiz_clips.py intro      # 1 場面だけ

出力は promo/build/out/quiz-timing-01/<場面>.mp4 (git 外)。録画と同じ 2400×1080・30fps・48kHz。
文字の座標は録画の画素 (編集ツールの crop の前)。crop は 440,40,1520×1040 にそろえる。
"""
import pathlib, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent  # promo/
RAW = ROOT / "capture/raw"
TEXT = ROOT / "assets/text/shorts-quiz"
OUT = ROOT / "build/out/quiz-timing-01"
DAILY = RAW / "long-daily-mitsuba-mode-daily-02/capture.mp4"   # 1 問目とループ (ミツバのデイリー)
ENDLESS = RAW / "long-endless-akane-pilot05-clean/capture.mp4"  # 2 問目 (エンドレス 5 ラウンド目の頭)
FPS = 30

# 場面: (録画, 開始, 終了, 速さ) をつなぐ。JUST の時刻 (録画の秒) は events.json の parry から:
#   デイリー 24.48 (1 問目)、エンドレス 51.74 (2 問目)
# 文字: (画像, 出す秒, 消す秒, 中心 x, 中心 y, 幅, ポップ) 秒は場面の先頭から。座標は録画の画素
CX = 440 + 1520 // 2  # crop の中心
SCENES = {
    # 0〜3 秒: 迫るボールを半分の速さで (1.86 秒) → JUST の瞬間に「ここっ!」
    "intro": {
        "parts": [(DAILY, 23.55, 24.48, 0.5), (DAILY, 24.48, 25.62, 1.0)],
        "texts": [("q1", 0.0, 1.86, CX, 470, 1000, False),
                  ("koko", 1.84, 3.0, CX, 640, 900, True)],
    },
    # 3〜11 秒: ごほうび (CHAIN BLAST ×2) → 2 問目の前ふり (エンドレスの 5 ラウンド目が始まる)
    "parry": {
        "parts": [(DAILY, 25.62, 30.42, 1.0), (ENDLESS, 48.2, 51.4, 1.0)],
        "texts": [("q2", 4.8, 8.0, CX, 470, 1100, False),
                  ("q1", 6.0, 8.0, CX, 680, 900, False)],
    },
    # 11〜19 秒: 2 問目の答え (0.34 秒) → 4 分の 1 の速さでもう一度 → 崩れる、と問いかけ
    "collapse": {
        "parts": [(ENDLESS, 51.4, 52.0, 1.0), (ENDLESS, 51.1, 51.9, 0.25), (ENDLESS, 51.9, 56.1, 1.0)],
        "texts": [("koko", 0.32, 0.6, CX, 640, 900, True),
                  ("slow", 0.6, 3.8, CX, 470, 1000, False),
                  ("koko", 3.14, 3.8, CX, 640, 900, True),
                  ("ask", 3.8, 8.0, CX, 560, 900, False)],
    },
    # 19〜24 秒: プレイ (JUST → COLLAPSE) に「無料で遊べる!」→ 最後の 1 秒は 1 問目の直前 (冒頭につながる)
    "outro": {
        "parts": [(DAILY, 14.6, 18.6, 1.0), (DAILY, 22.55, 23.55, 1.0)],
        "texts": [("free", 0.0, 4.0, CX, 560, 1000, False)],
    },
}


def run(*args):
    subprocess.run(["ffmpeg", "-v", "error", "-y", *map(str, args)], check=True)


def atempo(speed):
    """atempo は 0.5〜2 の範囲なので、0.25 は 0.5 を 2 回にする。"""
    chain, s = [], speed
    while s < 0.5:
        chain.append("atempo=0.5"); s /= 0.5
    chain.append(f"atempo={s:g}")
    return ",".join(chain)


def build(name, spec):
    OUT.mkdir(parents=True, exist_ok=True)
    parts = []
    for i, (src, a, b, speed) in enumerate(spec["parts"]):
        p = OUT / f".{name}-{i}.mp4"
        dur = (b - a) / speed
        run("-ss", a, "-t", b - a, "-i", src,
            "-vf", f"setpts=(PTS-STARTPTS)/{speed},fps={FPS}", "-af", f"asetpts=PTS-STARTPTS,{atempo(speed)},aresample=48000",
            "-t", f"{dur:.3f}", "-c:v", "libx264", "-crf", "16", "-preset", "fast", "-pix_fmt", "yuv420p",
            "-c:a", "aac", "-b:a", "192k", "-ac", "2", p)
        parts.append(p)
    joined = OUT / f".{name}-joined.mp4"
    n = len(parts)
    inputs = [x for p in parts for x in ("-i", p)]
    run(*inputs, "-filter_complex", "".join(f"[{i}:v][{i}:a]" for i in range(n)) + f"concat=n={n}:v=1:a=1[v][a]",
        "-map", "[v]", "-map", "[a]", "-c:v", "libx264", "-crf", "16", "-preset", "fast", "-pix_fmt", "yuv420p",
        "-c:a", "aac", "-b:a", "192k", joined)
    texts = spec["texts"]
    if not texts:
        joined.rename(OUT / f"{name}.mp4"); return
    inputs, chain, last = ["-i", joined], [], "0:v"
    for k, (img, t0, t1, cx, cy, w, pop) in enumerate(texts, 1):
        inputs += ["-loop", "1", "-i", TEXT / f"quiz_timing_{img}.png"]
        if pop:  # 出た瞬間に 1.25 倍から 0.12 秒で縮む
            scale = f"scale=w='{w}*(1+0.25*max(0,1-(t-{t0})/0.12))':h=-1:eval=frame"
        else:
            scale = f"scale={w}:-1"
        chain.append(f"[{k}:v]format=rgba,{scale}[t{k}]")
        chain.append(f"[{last}][t{k}]overlay=x={cx}-w/2:y={cy}-h/2:eval=frame:shortest=1:enable='between(t,{t0},{t1})'[o{k}]")
        last = f"o{k}"
    run(*inputs, "-filter_complex", ";".join(chain), "-map", f"[{last}]", "-map", "0:a",
        "-c:v", "libx264", "-crf", "16", "-preset", "fast", "-pix_fmt", "yuv420p", "-c:a", "copy", OUT / f"{name}.mp4")
    for p in parts + [joined]:
        p.unlink()


def main():
    names = sys.argv[1:] or list(SCENES)
    for name in names:
        build(name, SCENES[name])
        print(f"{OUT / name}.mp4")


if __name__ == "__main__":
    main()
