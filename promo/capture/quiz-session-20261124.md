# 型を変える実験(タイミング問題)の撮影 2026-11-24

- 端末: moto g66j 5G。**ワイヤレスデバッグ**で接続した(Tailscale 経由の 100.64.x のアドレス)。USB は使っていない。
- アプリ: 撮影用 `.promo` 1.6.0。中身は `apk/promo_v1.6.0_mitsuba_just_events_arm64.apk` と同じ(SHA256 の先頭 18a78196)。P2 だけ雑な版(`..._sloppy_events_arm64.apk`)に入れ替えて撮り、すぐ JUST 版に戻した。
- 道具: `capture_long.sh`。`--bit-rate 8M` で撮った。
  - ワイヤレスで 16M にすると、15 秒で 4 回コマが止まった(最長 0.1 秒)。8M では止まらなかった(確かめのテイク `quiz-check-01〜03`、本番には使わない)。
- 練習場の速さは `--practice-speed`。一時停止 → SPEED → RESUME を自動で押す。
  - SPEED は押すたびに LV1 → LV3 → FEVER と替わる。
  - 練習場は毎回 LV1 で始まる。
  - 切り替えは始まって約 4 秒後なので、その手前は LV1 の映像。
- ステージ 2-1 は、アプリのデバッグモードが切れていて鍵がかかっていた。設定の VER を 3 回押してデバッグモードを入れて撮り、撮影後に切った。
  - 1 本目 `quiz-stage-s21-just-01` は鍵のかかった選択画面のまま止まったので、使わない。
- この撮影の録画は、実験のシリーズ専用。ほかの動画(通常尺・基本の型のショート)には使わない。どの秒をどの動画で使ったかは記録の表に書く。

| # | フォルダ(`raw/` の下) | 長さ | 打ち返し | 崩れ | 気づいたこと |
|---|---|---|---|---|---|
| P1 | `long-practice-quiz-practice-lv1-just-01` | 122 秒 | 36(全部 JUST) | 0 | 1.8 秒にコマの止まり(始まる前なので影響なし) |
| P3 | `long-practice-quiz-practice-lv3-just-01` | 98 秒 | 39 | 0 | 約 4 秒から LV3 |
| P4 | `long-practice-quiz-practice-fever-just-01` | 69 秒 | 41 | 0 | 約 4〜8 秒で FEVER に切り替え |
| P2 | `long-practice-quiz-practice-lv1-sloppy-01` | 89 秒 | 19(GOOD 10・JUST 6・PERFECT 3) | 0 | 雑な版。「早かった/遅かった」の問題に使う |
| R1 | `long-endless-quiz-endless-just-01` | 156 秒 | 72 | 15 | R9 クリアで止まった |
| R2 | `long-daily-quiz-daily-just-20261124` | 119 秒 | 23 | 21 | 61.7 秒にコマの止まり。そこは使わない |
| R3 | `long-stage-quiz-stage-s21-just-02` | 67 秒 | 16(全部 JUST) | 0 | デバッグモードを入れて撮った。6.9 秒(始まる前)にコマの止まり。まとめて崩れる場面は無いので、ごほうびには R1・R2 を使う |

次: 出来事の時刻合わせ(`longform/align_events.py`)をしてから、問題の場面を選ぶ。
