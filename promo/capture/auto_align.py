#!/usr/bin/env python3
"""出来事ログと録画の時刻合わせを、映像から自動で決める (align_events.py の基準の秒を人が探す代わり)。

    python3 promo/capture/auto_align.py promo/capture/raw/<録画フォルダ>            # 合わせて events.json を書く
    python3 promo/capture/auto_align.py promo/capture/raw/<録画フォルダ> --check    # ずれを出すだけ (書かない)

JUST で打ち返すと、パドルの上にピンクの「JUST!!」が出る。映像の下半分でピンクの画素が急に増えたコマを全部拾い、
出来事ログの JUST の時刻 (clock_s) の並びと、いちばん多く重なるずれを探す。重なった組のずれの中央値を使う。
重なりが JUST の 6 割に満たなければ、合わせずに止まる (人が align_events.py で合わせる)。
"""
import argparse, json, pathlib, statistics, subprocess, sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1] / "longform"))
from align_events import align  # noqa: E402

FPS = 60
W, H = 380, 110            # 映像の下半分 (録画の x 440〜1960、y 600〜1040) を縮めた大きさ
RISE = 60                  # 「出た」とみなすピンクの画素の数 (縮めた絵の中)


def pink_counts(video):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(video), "-vf",
                          f"fps={FPS},crop=1520:440:440:600,scale={W}:{H}:flags=area,format=rgb24",
                          "-f", "rawvideo", "-"], capture_output=True, check=True).stdout
    n, size = len(raw) // (W * H * 3), W * H * 3
    out = []
    for i in range(n):
        px = raw[i * size:(i + 1) * size]
        out.append(sum(1 for j in range(0, size, 3) if px[j] > 200 and px[j + 1] < 110 and px[j + 2] > 120))
    return out


def onsets(counts):
    """ピンクが少ない状態から RISE 以上に増えたコマの秒。"""
    out, low = [], True
    for i, c in enumerate(counts):
        if low and c >= RISE:
            out.append(i / FPS)
            low = False
        elif c < RISE / 3:
            low = True
    return out


def find_offset(just_clock, seen):
    best = (0, None)
    lo, hi = min(seen) - max(just_clock) - 1, max(seen) - min(just_clock) + 1
    step = 1 / FPS
    k = 0
    while lo + k * step <= hi:
        off = lo + k * step
        hit = sum(1 for c in just_clock if any(-0.03 <= s - (c + off) <= 0.06 for s in seen))
        if hit > best[0]:
            best = (hit, off)
        k += 1
    hits, off = best
    if off is None:
        return 0, None
    pairs = [min((s - (c + off) for s in seen), key=abs) for c in just_clock]
    close = [d for d in pairs if -0.03 <= d <= 0.06]
    return hits, off + statistics.median(close)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("folder", type=pathlib.Path)
    ap.add_argument("--check", action="store_true")
    a = ap.parse_args()
    events = [json.loads(l) for l in (a.folder / "events-raw.jsonl").read_text().splitlines() if l.strip()]
    just = [e for e in events if e["type"] == "parry" and e.get("grade") == "just" and e.get("target") == "ball"]
    if len(just) < 5:
        raise SystemExit("JUST が 5 回未満なので、自動では合わせられない")
    seen = onsets(pink_counts(a.folder / "capture.mp4"))
    hits, off = find_offset([e["clock_s"] for e in just], seen)
    rate = hits / len(just)
    print(f"JUST {len(just)} 回、映像の JUST {len(seen)} 回、重なり {hits} ({rate:.0%})、ずれ {off:+.3f} 秒")
    if off is None or rate < 0.6:
        raise SystemExit("重なりが 6 割未満。自動では合わせない (align_events.py で人が合わせる)")
    anchor = just[0]
    if a.check:
        print(f"基準: seq {anchor['seq']} を {anchor['clock_s'] + off:.3f} 秒に")
        return
    align(a.folder, anchor["seq"], round(anchor["clock_s"] + off, 3),
          note=f"auto_align.py: ピンクの JUST の出始め {hits}/{len(just)} 回と照合 (ずれ {off:+.3f} 秒)")
    print(f"書いた: {a.folder / 'events.json'}")


if __name__ == "__main__":
    main()
