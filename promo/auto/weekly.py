#!/usr/bin/env python3
"""毎週の自動投稿の入口。Windows のタスクスケジューラが auto/weekly.sh 経由で毎週日曜 12:00 に動かす。

    python3 promo/auto/weekly.py             # これから 8 日のうち、まだ予約のない火・金 19:30 に 1 本ずつ作って予約公開する
    python3 promo/auto/weekly.py --dry-run   # 枠を数えて表示するだけ (作らない・送らない)

決めごと:
- promo/auto/STOP というファイルがあれば、何もしない (止めたいときに置く)。
- 公開まで 20 時間以上ある枠だけを使う (あとから気づいて YouTube Studio で取り消せるように)。
- records/youtube_uploads.csv にすでに予約のある時刻は使わない。
- 検査に落ちた回・場面が足りない回は、上げずに記録だけ残して、その枠は休む。
- 作る前に、エミュレーターでデイリー 2 本とエンドレス 1 本を撮って録画を足す (auto/capture_weekly.py)。
- 記録は promo/auto/logs/<日付>.log (git 外)。コミットはしない。
"""
import argparse, csv, datetime, fcntl, json, pathlib, subprocess, sys, time, urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent  # promo/
REPO = ROOT.parent
sys.path.insert(0, str(ROOT / "auto"))
import make_short  # noqa: E402

JST = datetime.timezone(datetime.timedelta(hours=9))
SLOTS = {1: "火", 4: "金"}  # 曜日 (月=0) と表示
HOUR, MINUTE = 19, 30
AHEAD = datetime.timedelta(hours=20)
SPAN = datetime.timedelta(days=8)
ENGINE = pathlib.Path.home() / ".aivisspeech/engine/Linux-x64/run"
ENGINE_URL = "http://127.0.0.1:10101/version"
LOGS = ROOT / "auto/logs"


def log(msg):
    line = f"{datetime.datetime.now(JST):%Y-%m-%d %H:%M:%S} {msg}"
    print(line, flush=True)
    LOGS.mkdir(exist_ok=True)
    with (LOGS / f"{datetime.date.today():%Y-%m}.log").open("a", encoding="utf-8") as f:
        f.write(line + "\n")


def booked():
    with (ROOT / "records/youtube_uploads.csv").open(encoding="utf-8-sig", newline="") as f:
        return {r["公開予約"] for r in csv.DictReader(f) if r["公開予約"]}


def free_slots(now):
    taken, out = booked(), []
    day = now.date()
    for i in range(10):
        d = day + datetime.timedelta(days=i)
        if d.weekday() not in SLOTS:
            continue
        when = datetime.datetime(d.year, d.month, d.day, HOUR, MINUTE, tzinfo=JST)
        if now + AHEAD <= when <= now + SPAN and when.isoformat() not in taken:
            out.append(when)
    return out


def engine_up():
    try:
        with urllib.request.urlopen(ENGINE_URL, timeout=3):
            return True
    except OSError:
        return False


def start_engine():
    """AivisSpeech が止まっていれば起動する。起動したプロセスを返す (もとから動いていれば None)。"""
    if engine_up():
        return None
    p = subprocess.Popen([str(ENGINE), "--host", "127.0.0.1", "--port", "10101"],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    for _ in range(90):
        if engine_up():
            return p
        time.sleep(2)
    p.terminate()
    raise RuntimeError("AivisSpeech が 3 分以内に起動しなかった")


def upload(vid, when):
    r = subprocess.run([sys.executable, str(ROOT / "upload/upload_youtube.py"), "upload", vid, "--yes",
                        "--publish-at", when.isoformat()], cwd=REPO, capture_output=True, text=True)
    tail = (r.stdout + r.stderr).strip().splitlines()[-2:]
    return r.returncode == 0, " / ".join(tail)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--no-capture", action="store_true", help="エミュレーターで録画を足さない (いまある録画だけで作る)")
    a = ap.parse_args()
    if (ROOT / "auto/STOP").exists():
        log("auto/STOP があるので、何もしない")
        return
    lock = open(ROOT / "auto/.lock", "w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        log("ほかの実行が動いているので、何もしない")
        return
    now = datetime.datetime.now(JST)
    slots = free_slots(now)
    log("予約する枠: " + (", ".join(f"{w:%m/%d}({SLOTS[w.weekday()]}) {w:%H:%M}" for w in slots) or "なし"))
    if a.dry_run or not slots:
        return
    if not a.no_capture:
        # 作る前に、エミュレーターで録画を足す (失敗しても、いまある録画で作る)
        import capture_weekly
        try:
            log(f"エミュレーターで録画を {capture_weekly.capture(log)} 本足した")
        except Exception as e:
            log(f"エミュレーターで撮れなかった ({type(e).__name__}): {e}。いまある録画で作る")
    engine = start_engine()
    try:
        for when in slots:
            try:
                r = make_short.make(log=log)
            except make_short.NoMoments as e:
                log(f"場面が足りないので休む: {e}。録画を足すまで、自動の投稿は止まる")
                break
            except Exception as e:  # 1 本の失敗で全体を止めない
                log(f"作れなかった ({type(e).__name__}): {e}")
                continue
            if not r["ok"]:
                log(f"{when:%m/%d} の枠は休む (検査に落ちた: {r['path']})")
                continue
            ok, detail = upload(r["id"], when)
            log(f"{r['id']} を {when:%m/%d %H:%M} に予約" + ("した: " if ok else "できなかった: ") + detail)
    finally:
        if engine:
            engine.terminate()


if __name__ == "__main__":
    main()
