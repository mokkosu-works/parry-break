# 宣伝動画 (promo)

ゲームの機能とは分けて、動画まわりはこの `promo/` の中だけで進める。

**配信の方針** (投稿先・ペース・担当キャラ・ゲスト・通常尺・作る順番) は [design/distribution-plan.md](design/distribution-plan.md) にまとめてある。まずそちらを読む。

```
capture/    実機の画面録画 (capture.sh、capture_mode.sh、capture_long.sh、raw/、apk/)。raw/old/ に使わない録画
characters/ キャラの絵 (sheets/、bust/)、プロフィール、反応集、声の割り当て
assets/     動画に載せるキャラ以外の画像 (文字・吹き出し・タグ・ロゴ)
longform/   通常尺の道具と台本 (README.md: 撮影ログとの時刻合わせ・反応の割り当て・本編の書き出し。bust.py・full.py: 口パク素材。bgm.md: Windows の DAW で BGM を作る手順)。projects/ に台本、projects/old/ に過去の版
editor/     キャラ動画の編集ツール (server.py、render.py、check_layout.py、仕様は editor-spec.md)。projects/ に現役のプロジェクト、projects/old/ に過去の版
build/      動画の組み立て (create_*.py、build.py、specs/、fonts/、assets/、out/)。old/ に使わなくなったスクリプト、out/old/ に過去の書き出し
design/     企画・決めごと・確認画像。old/ に過去の版の記録
upload/     YouTube へのアップロード
auto/       ショートを自動で作って予約公開する仕組み (下の「ショートの自動投稿」)。logs/ に記録 (git 外)
analytics/  アナリティクスの CSV (exports/) と集計
posts/      動画の ID ごとの投稿文、一覧.md
records/    videos.csv、youtube_uploads.csv
```

## 要るもの

Linux (apt) と macOS (Homebrew) で動く (macOS での実行は手元では未確認)。

| 道具 | 使うところ | 版・条件 | apt | Homebrew |
| --- | --- | --- | --- | --- |
| Python | `build/build.py` ほかの `*.py` | 3.8 以上 (`:=` を使う) | `python3` | Command Line Tools の `python3` でよい |
| Pillow | `editor/render.py`・`build/make_quiz_clips.py`・`auto/` (と `tools/make_icons.py`) | `build/build.py` だけなら要らない | `python3 -m pip install Pillow` | 同じ |
| ffmpeg / ffprobe | `build/build.py`・`build/fetch_assets.sh` | `libx264` と、字幕の `drawtext` のための freetype が入ったもの。`fetch_assets.sh` は SVG を読むための librsvg も要る | `ffmpeg` (多くの配布版は 3 つとも入っている) | 下を見る |
| fontconfig (`fc-match`) | `build/build.py` | 既定のフォント (`fetch_assets.sh` で取る) がないときだけ | `fontconfig` | `fontconfig` |
| curl | `build/fetch_assets.sh` | | `curl` | (macOS に入っている) |
| adb | `capture/capture.sh` | | `adb` | `--cask android-platform-tools` |
| scrcpy | `capture/capture.sh` | `--audio-source=playback` と `--no-playback` が使える版 (**2.6 以上** を目安にしたが、何版からかは未確認。足りなければ `capture.sh` の録画が始まらず、ログを出して止まる)。端末は **Android 13 以上** (再生中の音を録る `playback` の条件) | `scrcpy` (版が古ければ GitHub のリリースから入れる) | `scrcpy` |
| timeout | `capture/capture.sh` | | (coreutils に入っている) | `coreutils` (`gtimeout` を使う。`capture.sh` は `timeout` がなければ `gtimeout` を探す) |

```sh
# Linux (Ubuntu / Debian)
sudo apt install -y python3 ffmpeg fontconfig curl adb scrcpy
scrcpy --version    # 古ければ https://github.com/Genymobile/scrcpy/releases から入れる

# macOS
brew uninstall ffmpeg                                       # 本家の ffmpeg が入っていれば外す
brew tap homebrew-ffmpeg/ffmpeg
brew install homebrew-ffmpeg/ffmpeg/ffmpeg --with-librsvg   # 本家の ffmpeg は freetype と librsvg がなく、字幕とバッジが作れない
brew install fontconfig scrcpy coreutils
brew install --cask android-platform-tools
```

ffmpeg に要るものが入っているかは、次で確かめられる (3 行とも出れば足りている)。`build.py` と `fetch_assets.sh` も、足りなければ始める前に止まる。

```sh
ffmpeg -hide_banner -filters  | grep -w drawtext
ffmpeg -hide_banner -encoders | grep -w libx264
ffmpeg -hide_banner -decoders | grep -w librsvg
```

アプリのアイコンと日本語フォントを作る道具 (`tools/`) の要るものは、`docs/native-app-spec.md` の 5.3 にある。

## 画像の置き場所

新しい種類の画像を置くときは、この表に 1 行足す。ルール: 種類で分ける、動画の種類ごとにフォルダを分ける、使わなくなったものは同じ場所の `old/` へ(消さない)、ファイル名は変えない、動画は Codex の下書き(`out/`)を直接参照しない。

| 場所 | 中身 | git | 何が作るか |
|---|---|---|---|
| `characters/sheets/` | 全身の 6 枠シート `<名前>_sheet.png`(ショートで使う)、色の一覧 `color_roster.png`。`old/character_sheet_v2.png` は旧ミツバ | 入る | Codex(指示文は残っていない、初期の素材) |
| `characters/sheets/<名前>/` | 全身の口パク・目パチ用シート `closed.png`・`open.png`・`blink.png`(元のシートと同じ大きさ・形)と `regions.json`。ショートと通常尺で共通 | 入る | Codex(`design/codex/sheets-face/`、`run.sh` と指示文) → `longform/sheet_face.py` |
| `characters/bust/` | 通常尺のバストアップ。元のシート `<名前>_bust_sheet{1,2,3}.png`・`<名前>_bust_blink.png` と、合成した `<名前>/<表情>_{closed,open}.png`・`normal_blink.png` | 入る | Codex(`design/codex/longform-akane/`・`longform-bust/`)→ `longform/bust.py` |
| `characters/full/` | **使わなくなった**通常尺専用の全身3ポーズ(アカネだけ残す。構成案が使っているため)。今は `characters/sheets/<名前>/` を使う | 入る | 画像生成(`design/codex/longform-full/ref/` に指示文) → `longform/full.py` |
| `assets/text/shorts-play/` | プレイ紹介の見出し・吹き出し・「ストアで検索」(`<名前>_v05_*.png` など) | 入る | Codex(`design/codex/v05/`) |
| `assets/text/shorts-modes/` | モード紹介の見出し・吹き出し(`<名前>_mode01_*.png`) | 入る | Codex(`design/codex/mode01/`) |
| `assets/text/shorts-quiz/old/` | 型を変える実験の最初の版(v019 e002)で使った文字(`quiz_timing_*.png`)。読みにくいと言われ、フォントで書く作りに替えた(2026-11-24) | 入る | Codex(`design/codex/mitsuba-timing-quiz/`) |
| `assets/text/longform/` | 通常尺の見出し画像。アカネの構成案v01は `akane-{opening,chapter,ending}-v01.png`(本人の確認待ち)。アカネ・シズク・モモカ・ワカナの絵コンテ v01 用は `<名前>-{opening,chNN}-v01.png` と `shizuku-ending-v01.png`(2026-11-18、縁はタグの色。モモカ・ワカナの「ストアで検索」はミツバのものを入れ替えて使う。指示文と切り出しは `design/codex/longform-4chars-headings/`(`run.sh`・`cut.py`))。ミツバは `mitsuba-{opening,ch01〜ch07,ending}-v01.png`(題名・章の札7つ・ストアで検索、縁はタグの濃い茶色。本人の確認待ち、確認画像は `design/checks/mitsuba-headings-v01.jpg`) | 入る | 内蔵画像生成(アカネは `design/codex/longform-scenes/ref/`、ミツバは `design/codex/longform-mitsuba-headings/`(`run.sh`、3行ずつ3枚)に指示文)から切り出し |
| `assets/tags/` | モードのタグ `<名前>_tag_<stage\|endless\|daily\|practice>.png`(5 人 × 4) | 入る | Codex の 5 枚を土台に色を塗り替え |
| `assets/bgm/` | 通常尺の BGM `<名前>-<モード>-bgm-v<版>.flac`(音、一覧は `assets/bgm/README.md`) | 入る | 本人が Windows の DAW で作る(`longform/bgm.md`)。DAW のプロジェクトは Windows に残す |
| `assets/bgm/midi/` | 通常尺の BGM の MIDI のたたき台 `<名前>-<モード>-bgm-v<版>.mid`(Sonar で開いて仕上げる) | 入る | `longform/bgm_midi.py` |
| `assets/logo/title-logo.png` | ゲームの実物のタイトルロゴ | 入る | `build/create_title_logo.py` |
| `design/longform-layout.png`、`design/character-layout-comparison-v01.png` | 画面構成案(通常尺・ショート) | 入る | 手で作った見本 |
| `design/akane-longform-{opening,chapter,ending}-v01.png` | アカネの通常尺の場面構成案(本人の確認待ち) | 入る | `longform/scene_proposals.py` で既存のロゴ・キャラ・録画と見出しを合成 |
| `design/checks/` | 書き出しのコマなどの確認画像。使わなくなったものは `old/` |
| `design/checks/<名前>-storyboard-v01.jpg` | 通常尺の絵コンテの静止画の一覧(アカネ・シズク・モモカ・ワカナ。本人の確認待ち)。コマの指定は `longform/storyboards/<名前>-v01.json`、文書は `design/longform-<名前>-storyboard-v01.md` | 入る | `longform/storyboard.py <名前>`(本番と同じ描き方で合成。上書きしない) | 入る | 確認のたびに |
| `design/codex/<回>/` | Codex の指示文(`ref/*.txt`)。参考画像(`ref/*.png`)と生成の下書き(`out/`) | 指示文だけ | Codex。`old-layout/out/` は以前の作業用の写し(どこからも参照しない) |
| `build/assets/badges/`、`build/fonts/` | ストアの公式バッジ、フォント | 入らない | `build/fetch_assets.sh` |
| `capture/raw/`、`build/out/` | 録画、書き出した動画。不採用の録画は `capture/raw/old/`、過去の版の書き出し (v01/v02/v05/mode01、character-promo、ボット動画、声の聞き比べ、通常尺の旧 e001、ミツバのショート v013 と v014 の試し書き出し、ストア用の動画の前の版、通常尺・ショートの採用前の版 (`-e001` など)、v019 の e001〜e019、確認用の書き出し、自動投稿の試し (`auto-dry/`・`quiz/`)) は `build/out/old/`。不採用の録画 (確かめのテイク `quiz-check-01〜03`、止まった `quiz-stage-s21-just-01`、エミュレーターの最初の試し `emu-test-01`) は `capture/raw/old/` | 入らない | `capture/*.sh`、編集ツール |

キャラクター素材は [characters/README.md](characters/README.md)、性格・口調・表情の使い分けは [characters/profiles.md](characters/profiles.md) を参照する。

## 通常尺 (横長、約 4 分)

作り方と、本人と決めたこと(場面の構成・間・色・台詞の決まり・時刻合わせ・確認の仕方)は [design/longform.md](design/longform.md) にまとめてある。ほかのキャラの回を作るときは、まずそちらを読む。道具の使い方は [longform/README.md](longform/README.md)。

## 現役: キャラ動画 (ショート、縦長 24 秒)

- 採用版は 2 種類で、どちらも 5 人分ある。
  - **モード紹介** `promo/editor/projects/<名前>-modes.json`: 担当のモードを紹介する (ミツバはゲーム全体の案内)。作り方と決めごとは [design/shorts-modes.md](design/shorts-modes.md)。ミツバは冒頭を作り直した `mitsuba-modes-hook.json` (v014) が現役で、v013 の `mitsuba-modes.json` は `projects/old/`。
  - **基本の型** (2026-11-18〜): ミツバの通常尺 l001 とショート v014 の組を手本にする。ショートは最初の 3 秒に、0 秒目から派手なプレイの場面を大きく映す。くわしくは [design/shorts-modes.md](design/shorts-modes.md) の「基本の型」。
  - **型を変える実験** `promo/editor/projects/<名前>-quiz-<遊び>.json` (2026-11-24〜): 見ている人が頭の中で 1 回遊べる作り。映像は台本 `promo/build/quiz/<名前>.json` から `promo/build/make_quiz_clips.py` で合成する(文字の帯・ゲーム・タップの輪・吹き出し)。使った録画の秒は `records/footage_used.csv`。決めごとは [design/shorts-modes.md](design/shorts-modes.md) の「型を変える実験」。
  - **プレイ紹介** `promo/editor/projects/<名前>-play.json`: 打ち返し・崩れの楽しさを見せる。作り方と決めごとは [design/shorts-play.md](design/shorts-play.md)。
  - 以前の名前は、モード紹介が mode01、プレイ紹介が v05。途中の版 v01/v02 と、投稿済みのミツバの動画 (`character-promo*`、v009〜v012) は `projects/old/` にあり、編集ツールの一覧には出ない。
- 見出し・吹き出し・タグの文字は画像 (`promo/assets/`) で、文言を変えるときは Codex で作り直す。モードのタグは `<名前>_tag_<stage|endless|daily|practice>.png` (5 人 × 4 モード)。
- 編集ツール (標準ライブラリ + Pillow + ffmpeg。npm などは不要):
  ```sh
  python3 promo/editor/server.py      # http://127.0.0.1:8765/ を開く (127.0.0.1 だけで待ち受ける)
  ```
  「動画を書き出す」で、保存した配置から `promo/build/out/{名前}-e001.mp4` のような新しい名前の動画を作る (既存のファイルは上書きしない)。画面なしなら `python3 promo/editor/render.py promo/editor/projects/mitsuba-modes-hook.json`。台詞と話し始めの時刻は、レイヤーを選んでいないときの右パネルで変えられる (JSON の `voice.lines`)。声は AivisSpeech (キャラごとに `characters/voice-licenses.md` の割り当て、起動は `~/.aivisspeech/engine/Linux-x64/run --host 127.0.0.1 --port 10101`)。24 秒の構成は変えられない。
- 文字とバッジは、ショートの表示領域 (上 約 130px、下 約 480px) を避けて置く。左右 100px と、右のボタン列 (x>930、y>1220。実機で測った値) も避ける。書き出す前に `python3 promo/editor/check_layout.py <プロジェクト名>` で確かめる (キャラと吹き出し・タイトルなどの重なりも見る)。
- 録画は、1.5.0 以降の撮影用アプリ (ストア版と並べて入れる別アプリ) で撮る。モードは `promo/capture/capture_mode.sh`、ステージは `promo/capture/capture.sh` (下の「録画の前に」)。手順は [design/shorts-modes.md](design/shorts-modes.md)。
- 映像は、ボットの自動プレイ。人の腕前に見える言い切り (「神業」など) は避ける。

## 投稿と記録

- 投稿先は **YouTube だけ** (TikTok はやめた。過去の `posts/` にある TikTok 用の文はそのまま残す)。
- 投稿文は `promo/posts/{ID}.txt` (YouTube 用)。ID は YouTube のタグ欄にも入れる。`python3 promo/posts/make_index.py` で、`promo/posts/一覧.md` (ID・投稿日・長さ・字幕の一覧) を作り直せる。
- 再生数と視聴率 (視聴 vs スワイプ) は `promo/records/videos.csv` に手で書く (YouTube Studio の CSV は `promo/analytics/exports/` に置く。`promo/analytics/README.md`)。

## ショートの自動投稿 (`auto/`、2026-11-29〜)

人の手で動画を作らなくなっても投稿が続くように、ショートを自動で作り、自動で予約公開する。本人の確認はない (「全部お任せ」)。

- **いつ**: Windows のタスクスケジューラ (タスク名 `ParryBreakAutoShorts`、登録は `promo/auto/install_task.sh`) が、毎週日曜 12:00 に `auto/weekly.sh` を動かす。PC が切れていたら、次にサインインしたときに動く。
- **何を**: これから 8 日のうち、まだ予約のない火・金 19:30 に 1 本ずつ。公開まで 20 時間以上ある枠だけ使う (気になれば YouTube Studio で取り消せる)。
- **中身**: v019 の「見せる型」。`auto/moments.py` が録画の出来事ログから崩れる場面を探し (ラウンドの案内の帯が映る秒は映像から見つけて外す。結果は録画の隣の `panels.json`)、`auto/make_short.py` が台本・構成を作って書き出す。キャラは 5 人で交代。台詞・帯の文字・タイトルの候補は `auto/phrases.json`。仕組みの中では Claude も Codex も呼ばない。
- **検査** (落ちたら上げずに、その枠は休む): 台詞の重なり・はみ出し、書き出し後の尺・解像度・クレジット、動画を最後まで読めるか、タイトルと説明文の使わない言葉 (「無料」など)、タイトルの長さ。
- **記録**: `records/videos.csv`・`youtube_uploads.csv`・`footage_used.csv`・`posts/<ID>.txt` に足す (コミットはしない)。動きの記録は `auto/logs/`。
- **止める**: `promo/auto/STOP` というファイルを置く (消せば再開)。タスクごと消すなら `promo/auto/install_task.sh --remove`。
- **録画の補充** (2026-11-29〜): 作る前に、エミュレーターでデイリー 2 本とエンドレス 1 本を撮る (`auto/capture_weekly.py`)。デイリーは毎日配置が変わるので、毎週ちがう場面になる。使った秒は `footage_used.csv` で二度と選ばれない。
  - エミュレーター: AVD `promo_2400x1080` (1080×2400、density 400、RAM 4G、CPU 8 個)。`GALLIUM_DRIVER=d3d12` と `-gpu host` で GPU (Radeon RX 570) に描画させる。CPU で描画 (swiftshader) すると 19fps でかくつく。CPU 4 個だと 48fps で止まりが多い。8 個で 56fps (実機は 58fps)。
  - 撮影アプリ: `capture/build_emulator.py` で作る x86_64 版 (`capture/apk/promo_v1.6.0_just_events_x64.apk`)。中身は実機の JUST 版と同じ。
  - 1 本ごとにエミュレーターを起動し直す (撮り終えてアプリを閉じるときに落ちることがあるため)。滑らかさ (50fps 以上、止まり 30 回以下) を満たさない録画は使わない。
  - 時刻合わせは `capture/auto_align.py` (ピンクの「JUST!!」が出たコマと出来事ログの JUST を照合。11/24 の録画で、手で合わせた値と 0.003〜0.03 秒の差)。
  - エミュレーターの盤面は実機より 57px 左にあるので、切り出す範囲を変える (`auto/moments.py` の `CROP_EMULATOR`)。
  - ボスのラウンドは場面から外す (デイリーの 2 ラウンド目がボスの日がある)。エンドレスは R10 より前だけ。
  - 撮れなくても、いまある録画で作る。場面が足りなくなると、記録に「場面が足りない」と書いて休む。
- **台詞を足したら**: `python3 promo/auto/make_short.py --check-phrases` で、全部の候補が時間に収まるかを確かめる (AivisSpeech が要る)。試しの 1 本は `--dry-run --char <名前>` (記録を書かない)。

## YouTube への自動投稿 (`upload_youtube.py`)

標準ライブラリだけで動く。準備と使い方は、ファイルの冒頭に書いてある。注意:

- 投稿できるのは、チャンネルの**オーナー**の許可だけ。「チャンネルの権限」で共有された管理者は、YouTube API を使えない。オーナーが遠い場合は `auth-start` と `auth-finish` で、リンクを開いてもらうだけで許可できる。
- 鍵 (`client_secret.json`、`token.json`) は `~/.config/parry-break/youtube/` に置く。リポジトリには入れない。
- `--yes` を付けない限り、何も送らない (予行)。公開の範囲の既定は限定公開。

## 撮影用アプリと録画の前に (`capture.sh`)

撮影用ビルド (自動プレイ入り) を実機に入れて録画する。
```sh
cd app
flutter build apk --release --dart-define=PROMO_AUTOPLAY=true            # 下手なプレイ (既定)
flutter build apk --release --dart-define=PROMO_AUTOPLAY=true \
  --dart-define=PROMO_SIGMA=0.006 --dart-define=PROMO_SPEED=1500 \
  --dart-define=PROMO_BIAS=0 --dart-define=PROMO_LAG_COMP=true          # JUST を狙うプレイ
adb install -r build/app/outputs/flutter-apk/app-release.apk
```
ストア版と並べて入れる別アプリ (`.promo`、広告オフ) にする手順は [design/shorts-modes.md](design/shorts-modes.md)。実機で設定画面の `VER` を 3 回タップしてデバッグモードにすると、全ステージを選べる (撮影用ビルドでは、DEBUG の帯は出ない)。
`promo/capture/capture.sh <ステージ 例 2-7> <ラベル 例 just> <テイク 例 01>` で、ステージを選んで録画する (scrcpy と adb が要る。撮影用アプリは `PROMO_PKG=com.watsuwo.parrybreak.promo`)。ボスのステージは撮らない。

`capture.sh` は画面の決まった位置をタップして進めるので、端末を次の状態にしておく。合わないときは、録画を始める前にエラーで止まる (解像度・章の数・ボスのステージ)。

- **解像度**: 2400x1080 (`adb shell wm size` が `2400x1080` か `1080x2400`)。タップの座標はこの解像度の値。ほかの解像度の端末では止まるので、同じ縦横比なら `adb shell wm size 1080x2400` で合わせる (戻すときは `adb shell wm size reset`)。
- **向き**: アプリは横画面で開く。端末を横に置いて、画面が横向きになっていることを確かめる。
- **デバッグモード**: 設定画面の `VER` を 3 回タップしておく (全ステージを選べる)。オフだと、まだ開いていないステージを押しても始まらない。
- **章**: ステージ選択は「まだクリアしていない最初のステージ」の章で開くので、`capture.sh` は ← キー (`KEYCODE_DPAD_LEFT`) で第1章へ戻してから、「次の章へ」で目的の章へ進める。普段遊んでいる端末でもそのまま撮れる。
- **端末は 1 台だけ** つなぐ (`adb devices`)。
- 録画に失敗すると (scrcpy が始まらない・終わり方がおかしい・ファイルが空)、scrcpy のログの末尾を出して 0 以外で終わる。ログは `promo/capture/raw/<録画と同じ名前>.log` に残る。

## 過去の形式

### ボット動画 (v005〜v008、`build.py`)

実機の画面録画から、縦動画 (9:16、15〜30秒) を作る。冒頭 3 秒だけ違う A / B / C の 3 本を、同じ映像から作る (A=惜しい失敗、B=見栄えのする場面、C=結果の瞬間)。冒頭以外 (本編と最後の 2 秒) は 3 本で同じ。最後の 2 秒に、アプリ名・「ストアで検索」・公式のストアバッジを出す。
```sh
promo/build/fetch_assets.sh                # 初回だけ: フォントとストアの公式バッジを取る (git に入れない素材)
python3 promo/build/build.py promo/build/specs/spec.x.json   # promo/build/out/{パターン名}_{A|B|C}.mp4 と、promo/records と promo/posts への追記
```
`--dry-run` で長さの確認だけ、`--no-record` で記録なしの試験出力、`--posts-only` で投稿文だけを作る。既存のファイルは上書きしない。字幕は、気取らない話し言葉で 11 文字以内。最初のフレームから出す。音は、ゲーム内の BGM と効果音 (自作の合成音) だけ。長さは `build.py` が `promo/records/videos.csv` の「長さ(秒)」に書く。

### ミツバの動画 (v009〜v012)

`promo/build/old/character_promo.py` が v12 (VOICEVOX:春歌ナナ) を再現する記録。編集ツールの元になった。プロジェクトは `promo/editor/projects/old/character-promo*.json`、投稿文は `promo/posts/v009.txt`〜`v012.txt` と `character-promo-v12.txt`。

### キャラ動画の途中の版 (v01/v02)

記録は `promo/design/old/`、生成スクリプトは `promo/build/old/`、プロジェクトは `promo/editor/projects/old/`。

## 入れていないもの (`.gitignore`)

`promo/capture/raw/` (録画)、`promo/capture/apk/` (撮影用アプリ)、`promo/build/out/` (出力動画)、`promo/build/fonts/` と `promo/build/assets/` (`fetch_assets.sh` で取る素材)。
