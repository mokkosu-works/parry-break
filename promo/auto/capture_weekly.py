#!/usr/bin/env python3
"""毎週、ショートを作る前にエミュレーターで録画を足す (人の手を使わずに録画を補充する)。

    python3 promo/auto/capture_weekly.py          # デイリー 2 本とエンドレス 1 本を撮って、時刻を合わせる
    python3 promo/auto/capture_weekly.py --one daily   # 1 本だけ (試し)

- エミュレーターは AVD `promo_2400x1080` (1080×2400、CPU 8 個)。GPU (GALLIUM_DRIVER=d3d12、-gpu host) で描画する。
  CPU で描画 (swiftshader) すると 19fps でかくつくので使わない (2026-11-29 に確かめた)。
- 撮り終えてアプリを閉じるときにエミュレーターが落ちることがあるので、1 本ごとに起動し直す。
- 撮影は capture/capture_long.sh、時刻合わせは capture/auto_align.py。
- 滑らかさの検査: 平均 50fps 以上、0.05 秒を超えるコマの止まりが 30 回以下。落ちた録画は時刻を合わせない
  (events.json がないので、場面探しに使われない)。
- 実機がつながっていても、エミュレーター (ANDROID_SERIAL=emulator-5554) だけを操作する。
"""
import argparse, datetime, json, os, pathlib, subprocess, sys, time

ROOT = pathlib.Path(__file__).resolve().parent.parent  # promo/
REPO = ROOT.parent
SDK = pathlib.Path.home() / "Android/Sdk"
AVD = "promo_2400x1080"
SERIAL = "emulator-5554"
APK = ROOT / "capture/apk/promo_v1.6.0_just_events_x64.apk"
PKG = "com.watsuwo.parrybreak.promo"
TAKES = [("daily", 150), ("endless", 200), ("daily", 150)]
MIN_FPS, MAX_STALLS = 50, 30

ENV = dict(os.environ, ANDROID_SERIAL=SERIAL, GALLIUM_DRIVER="d3d12",
           PATH=f"{SDK}/platform-tools:{pathlib.Path.home()}/.local/bin:{os.environ.get('PATH', '')}")


def adb(*args, check=True):
    return subprocess.run(["adb", *args], env=ENV, capture_output=True, text=True, check=check).stdout.strip()


def emulator_up():
    try:
        return adb("shell", "getprop", "sys.boot_completed", check=False).strip() == "1"
    except OSError:
        return False


def stop_emulator():
    adb("emu", "kill", check=False)
    for _ in range(20):
        if SERIAL not in adb("devices", check=False):
            return
        time.sleep(1)


def start_emulator(log):
    stop_emulator()
    subprocess.Popen([str(SDK / "emulator/emulator"), "-avd", AVD, "-no-window", "-no-snapshot", "-no-boot-anim",
                      "-gpu", "host"], env=ENV, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                     start_new_session=True)
    for _ in range(100):
        if emulator_up():
            break
        time.sleep(3)
    else:
        raise RuntimeError("エミュレーターが 5 分以内に起動しなかった")
    time.sleep(8)
    adb("shell", "svc", "power", "stayon", "true")
    adb("shell", "settings", "put", "system", "screen_off_timeout", "2147483647")
    adb("shell", "settings", "put", "secure", "immersive_mode_confirmations", "confirmed")
    adb("shell", "input", "keyevent", "KEYCODE_WAKEUP")
    if not adb("shell", "pm", "path", PKG, check=False).startswith("package:"):
        adb("install", "-r", str(APK))
        log("撮影用アプリを入れた")
    renderer = adb("shell", "dumpsys", "SurfaceFlinger", check=False)
    if "D3D12" not in renderer:
        raise RuntimeError("エミュレーターが GPU で描画していない (かくつくので撮らない)")


def smoothness(video):
    out = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v", "-show_entries", "frame=pts_time",
                          "-of", "csv=p=0", str(video)], capture_output=True, text=True, check=True).stdout.split()
    t = [float(x) for x in out if x]
    gaps = [b - a for a, b in zip(t, t[1:])]
    return len(t) / max(0.1, t[-1] - t[0]), sum(g > 0.05 for g in gaps)


def take(mode, seconds, name, log):
    folder = ROOT / f"capture/raw/long-{mode}-{name}"
    r = subprocess.run(["bash", str(ROOT / "capture/capture_long.sh"), mode, name, str(seconds)],
                       cwd=REPO, env=ENV, capture_output=True, text=True)
    if not (folder / "capture.mp4").exists() or not (folder / "events-raw.jsonl").exists():
        log(f"撮れなかった ({mode}): {(r.stdout + r.stderr).strip().splitlines()[-1:]}")
        return False
    status = json.loads((folder / "capture.json").read_text()).get("status")
    if status != "recorded_unaligned":
        log(f"撮影が途中で止まった ({folder.name}): {status}")
        return False
    fps, stalls = smoothness(folder / "capture.mp4")
    if fps < MIN_FPS or stalls > MAX_STALLS:
        log(f"かくつくので使わない ({folder.name}): {fps:.1f}fps、止まり {stalls} 回")
        return False
    a = subprocess.run([sys.executable, str(ROOT / "capture/auto_align.py"), str(folder)], capture_output=True, text=True)
    if a.returncode:
        log(f"時刻を合わせられない ({folder.name}): {(a.stdout + a.stderr).strip().splitlines()[-1:]}")
        return False
    log(f"撮った: {folder.name} ({fps:.1f}fps、止まり {stalls} 回、{a.stdout.strip().splitlines()[0]})")
    return True


def capture(log=print, only=None):
    stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M")
    takes = [(only, 150 if only == "daily" else 200)] if only else TAKES
    done = 0
    try:
        for i, (mode, seconds) in enumerate(takes):
            try:
                start_emulator(log)
                done += take(mode, seconds, f"auto-{stamp}-{i + 1}", log)
            except Exception as e:  # 1 本の失敗で、ほかの撮影とショート作りを止めない
                log(f"撮影で問題 ({mode}): {type(e).__name__}: {e}")
    finally:
        stop_emulator()
    return done


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--one", choices=["daily", "endless"])
    a = ap.parse_args()
    print(f"{capture(only=a.one)} 本撮れた")
