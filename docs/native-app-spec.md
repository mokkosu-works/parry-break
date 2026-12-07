# PARRY BREAK ネイティブアプリ仕様・アーキテクチャ

Oct 4, 2026 · @watsuwo

> 実装済み(第8章に実装の状況、第9章にストア公開までの手順、第10章に残作業をまとめた)。計画から変えた点は各所に「実装メモ」として書いた。

ブラウザ版を Flutter で iOS / Android のネイティブアプリにするための仕様と設計である。ゲームの仕様は [design.md](../design.md) に従い、design.md と実装が食い違う点は **実装を正とする**(design.md 冒頭)。本書はそのうえで、ネイティブ化にあたって変える点と、ステージや機能を後から足せる構造を定める。

## 1. 方針

| 項目 | 決定 |
| --- | --- |
| 対象 | iOS / Android(横画面)。**ブラウザ版(PWA)と iOS の WebView ラッパーは廃止する**。ブラウザ版の `index.html` は移植元として `legacy/` に置き、移植の検証が終わったら削除する(削除済み) |
| 技術 | Flutter(描画は CustomPainter)+ Riverpod(アプリ層の状態)+ flutter_soloud(音)+ games_services(ランキング)+ shared_preferences(保存) |
| ゲームモード | **エンドレス**(現行のアーケード: 60ラウンド + ループ)と、**ステージモード**(新規: チャプター制) |
| オンライン | 初回リリースでは **ランキング**(Game Center / Google Play Games)のみ。クラウドセーブや課金は後から足せる構造にしておく |
| 収益化 | **iOS は有料(買い切り)**で、広告もアプリ内課金もない。**Android は無料で広告のみ**(AdMob)。インタースティシャルだけで、結果画面からタイトル・ステージ選択へ戻るときに、頻度を制限して出す(9.3)。リワード広告と、その報酬にするボス練習モードは次の段階で作る |
| 仕様の正 | 現在の実装。明らかな不具合だけを design.md の記載どおりに直す |

## 2. 現状の実装(移植の対象)

| 領域 | 実装 |
| --- | --- |
| ループ | 60Hz の固定ステップ。ヒットストップ・スローモーション(×0.35)・入力時刻からシミュレーション時刻への換算(`SYNC`)あり |
| 判定 | パリィは、入力イベントの時刻と、サブステップ内で補間した接触時刻の差で判定する(JUST 12ms / PERFECT 30ms / GOOD 100ms)。表示遅延の補正は16ms |
| ブロック | 1文字のIDで表す: `N` 通常 / `T` 砲台 / `R` 反射 / `M` 磁力 / `S` 分裂 / `s` 分裂の子 / `X` 鏡面 / `#` 破壊不可 / `K` 要石 / `B` 爆薬 / `C` ボスのコア。挙動は `ballHits` / `explode` / `updateBullets` などの中で、種類ごとの if 文に分散している |
| ステージ | 学習ラウンドの手作り配置(`HAND`)、mulberry32 によるシード付きの自動生成(`genLayout`)、ボス要塞3種(`BOSS_T`)とコアHP・制限時間の表 |
| システム | コンボ / FEVER TIME、崩落(支点からの幅優先探索)、誘爆、ブレイカー、分身弾、グレイズ、跳弾、ロックオンレーザー、ボスのフェーズ移行 |
| 演出・音 | Canvas の shadowBlur によるグロー、CSS filter による FEVER TIME の画面反転、WebAudio の合成音(効果音約30種、コンボ段階で変化する16ステップの BGM) |
| UI | DOM のタイトル・遊び方・日英切替、左の操作レール(横/縦切替)、PARRY / ポーズボタン |
| 保存 | localStorage(`ro_best` / `ro_bestround` / `ro_language` / `ro_control_axis`) |
| 状態 | すべてグローバルの `G` に集まっている。マルチボールは `G.ball` を差し替えて処理している |

## 3. ネイティブ化で直す・変える仕様

### 3.1 不具合と未実装(移植時に直す)

| # | 内容 | 対応 |
| --- | --- | --- |
| A1 | 分身弾に印が付いておらず、メインのボールと同じ扱いになっている。5秒の寿命、パドルでの自動反射、「落としてもミスにならない」が効かない。メインのボールを落としても、分身弾が残っていればゲームが続く。FEVER TIME が終わっても分身弾が爆発しない(FEVER FINISH の表示だけが出る) | design.md 7.4 のとおりにする。FEVER TIME の終了時(被弾による終了を含む)に分身弾を爆発させる。メインのボールを落としたら、分身弾が残っていてもゲームオーバーにする(Nov 14, 2026 に変更。当初は分身弾の1つをメインに昇格させて続けていた) |
| A2 | `G.ball` を差し替えてマルチボールを処理している | ボールごとに状態(跳弾数、貫通回数、ブレイカー)を持つエンティティにする |
| A3 | ゲーム結果に影響する乱数の一部が `Math.random`(瓦礫の落下位置、分身弾の角度、ボス砲台の初期タイマー) | ラウンドのシードから作る乱数に統一する。リプレイ・ランキングの検証・テストの再現性のため。演出だけの乱数(パーティクルなど)は対象外 |
| A4 | 設定メニュー・振動が未実装(design.md 第9章) | 3.2 の B3・B6 と設定画面で実装する |
| A5 | Orbitron フォントを読み込んでいない | アプリにバンドルする(`ios/fonts/Orbitron.ttf`、OFL) |

### 3.2 ネイティブ化で変える仕様

| # | 項目 | ブラウザ版 | ネイティブ版 |
| --- | --- | --- | --- |
| B1 | 画面レイアウト | 1200×720 の固定盤面 + 左右の余白 | 論理解像度は 1200×720(5:3)のまま拡大縮小する。セーフエリア(ノッチ・ホームバー)の内側で盤面を最大化する。操作レールのときだけ左右に操作エリアを残す(画面幅の13%、80〜150pt)。領域方式では左右を空けない(ポーズボタンは HUD の右端に置き、押せる範囲は 44pt 以上にする)。4:3 の iPad では上下に余白が出る(HUD を盤面の外に出す配置は未対応、第10章) |
| B2 | タッチ操作 | 左の操作レール(横/縦切替)+ 右の PARRY ボタン | 標準は「**左半分ドラッグ(相対移動)・右半分タップ**」の領域方式(design.md 第9章)。現行のレール方式は設定で選べる。マルチタッチを確実に扱うため、生のポインターイベントで処理する |
| B3 | 判定タイミング補正 | 16ms 固定 | 設定値にする(初期値はタッチ 36ms / コントローラー 16ms、範囲は0〜100ms)。リズムに合わせてタップし、平均のずれを測る **キャリブレーション画面** を設ける。タッチイベントの時刻をシミュレーション時刻に換算する仕組み(`SYNC`)は移植する |
| B4 | 高リフレッシュレート | 画面の更新頻度に依存 | シミュレーションは 60Hz 固定のまま、描画では前後のステップの間を補間して 90 / 120Hz で表示する |
| B5 | 音 | WebAudio でその場で合成 | ブラウザ版の合成(`tone` / `noise` と biquad フィルタ)を Dart に移植し、**起動時に別 isolate で効果音と BGM を WAV(メモリ上)に書き出して** flutter_soloud で鳴らす。BGM はコンボ段階ごとの4小節ループ(BPM 132〜168)で、段階が変わると次の小節の頭で切り替える。ミスしたら即座に止める(コアピラー4)。タイトル画面とメニュー画面ではタイトル用の BGM を流し、ゲーム画面を開いている間とアプリが背面にある間は止める。**実装メモ**: 計画では WAV を書き出して同梱する予定だったが、起動時に作れば素材の書き出し作業と容量(約4.4MB)が不要になるため変えた。iOS で他アプリの音楽と共存する設定は未対応(第10章) |
| B6 | 振動 | なし | design.md 第9章の振動パターンを、端末の触覚フィードバックで実装する。設定で ON / OFF |
| B7 | 中断・再開 | ウィンドウのフォーカスが外れたらポーズ | アプリがバックグラウンドに回ったら自動でポーズする。再開は「タップで再開 → 1秒のカウントダウン」にする |
| B8 | 描画の負荷 | shadowBlur を多用 | ぼかしのフィルタは重いため、グローは事前に作った画像か加算合成で描く。FEVER TIME は画面反転をやめ、背景の色の入れ替えと電飾で表す(盤面の描画の中で行う)。**画質設定(高 / 低)** を設ける |
| B9 | アクセシビリティ | なし | 「フラッシュ・点滅・画面の揺れを弱める」設定を設ける(光過敏性への配慮) |
| B10 | ポーズ画面 | Canvas の画像を img に写す回避策 | 通常の重ね表示にする |
| B11 | 保存 | localStorage | 設定はキーと値、記録はスキーマのバージョン付き JSON で保存する。記録はモード別・ステージ別に持つ。ブラウザ版の記録は移行しない |
| B12 | 多言語 | メニューだけ日英、ゲーム内は英語のみ | 文言をすべて翻訳ファイル(日本語 / 英語)に移す。ラウンド開始時の説明(`NEW: KEYSTONE …`)も翻訳する。判定やボーナス名(PERFECT、COLLAPSE など)は英語のまま |
| B13 | ランキング | なし | Game Center / Google Play Games に送る(4章)。オフライン時は送信を保留し、次の起動時に送る |
| B14 | 遊び方の導線 | 学習ラウンドで1行の説明を出すだけ | ステージモードの第1章をチュートリアルにする。初回起動時はチュートリアルに案内する |
| B15 | 入力機器 | キーボード・マウス・ゲームパッド | タッチに加えてハードウェアキーボード(←→ / A D で移動、Space / Enter で発射・パリィ、Esc / P でポーズ)に対応。コアへの入力は `PaddleInput`(目標位置 / 方向)と `pressAction`(時刻)に抽象化してあり、ゲームパッドは後から足せる |

### 3.3 設定項目

| 項目 | 初期値 | 範囲 |
| --- | --- | --- |
| 操作方式 | 領域方式 | 領域方式 / 操作レール(横) / 操作レール(縦) |
| 移動感度 | ×2.0(領域方式)/ ×1.0(レール) | 領域方式: ×1.0〜×4.0(`sensitivity`)/ 操作レール: ×0.5〜×2.0(`railSensitivity`。×1.0 でレールの端から端が盤面の端から端)。項目は 1 つで、いま選んでいる操作方法の値を変える |
| 判定タイミング補正 | 36ms(タッチ) | 0〜100ms(キャリブレーションで設定可) |
| BGM 音量 / 効果音音量 | 80% / 100% | 0〜100% |
| 振動 | ON | ON / OFF |
| 画質 | 高 | 高 / 低 |
| 演出を控えめにする | OFF | ON / OFF(フラッシュ・点滅・揺れ・メニューの動き) |
| タイミングの表示 | ON | ON / OFF(パリィの判定の下に、接触とのずれ。項目のない古い保存データはオン) |
| 言語 | 端末の言語 | 日本語 / English |
| パドルの色 / ボールの軌跡の色 | SKY / STANDARD(今までの色) | 6 種ずつ。プレイヤーレベルで解放される(design.md 9.9)。`paddleColor` / `trailColor`(色の id)。項目のない古い保存データ・表にない値・まだ解放されていない値は既定の色。設定の「表示」の分類で選ぶ |
| 難易度(ステージ) | NORMAL | EASY / NORMAL / HARD。設定の画面ではなく、ステージ選択の右上で選ぶ。最後に選んだものを保存する(`difficulty`) |
| 難易度(エンドレス) | NORMAL | EASY / NORMAL(`endlessDifficulty`)。タイトルの左の列で選ぶ。項目のない古い保存データと HARD は NORMAL として読む。DAILY・練習場は常に NORMAL |

設定は `SharedPreferences` の `settings.v1` に JSON で保存する(`lib/services/settings.dart`)。範囲の外の値は読み込むときに範囲へ丸める。ほかに、開発者向けのデバッグモード(タイトルの版番号を 3 回続けてタップで切り替え。全ステージを開け、結果を記録・ランキングに残さない)も同じところに保存する。

## 4. ステージモードとランキング

### 4.1 ステージモード

- ステージは、1つ以上のラウンド、クリア条件、評価条件の組み合わせとする。
- クリア条件: 全消し / ボス撃破 / 目標スコア到達 / 制限時間まで生存。
- 星3つで評価する。1つめはクリアで、残り2つの条件(例: 被弾なし、JUST を N 回、M 秒以内)はステージごとにデータで決める。
- チャプター単位で解禁する(前のチャプターの最終ステージをクリアすると次が開く)。
- 第1章(10ステージ前後)は既存の学習ラウンド(R1 / 2 / 4 / 6 / 8 / 14 / 20 / 26)とボス1をもとにしたチュートリアルにする。
- 記録とランキングはエンドレスとは別に持つ。

練習場(`PracticeMode`、タイトルの PRACTICE)はブロックのない 1 ラウンドを終わりなく続けるモードで、ボールを落としても出直す。記録・ランキング・履歴・広告の回数・評価の依頼には数えない(`game_screen.dart` の `_onFinished` で何もしない。ゲームオーバーにもならない)。直近 20 回の判定は `PracticeLog` に持ち、保存しない。

デイリーチャレンジ(`DailyMode`、タイトルの DAILY)は、`DailyChallenge`(UTC の日付 → 1970-01-01 からの日数 → 種 → 始まりのラウンド)が決めたエンドレスの 5 ラウンドを遊ぶ(`GameMode.firstRound` から始め、`roundAt` は範囲の外で null)。難易度は NORMAL 固定。記録は `lib/services/daily.dart` の `DailyRecord` を `daily.v1` に保存し(`records`・`history.v1`・`settings.v1` は変えない)、何回遊んでもその日の最高得点を記録にし、ランキングには毎回送る。履歴の行には `"daily": true` を足す(古い版のアプリはエンドレスとして読む)。広告の回数はエンドレス・ステージと同じく結果画面の数に数える。

プレイヤーレベル(design.md 9.9)の累計 XP は、`lib/services/progress.dart` の `Progress` を `progress.v1`(`{"version":1,"xp":N}`)に保存する(`records`・`daily.v1`・`settings.v1`・`history.v1` は変えない)。レベルは累計 XP から計算し、壊れたデータは 0 として読んで `progress.broken` に退避する。エンドレス・DAILY・ステージの結果画面が出た回に `game_screen.dart` の `_onFinished` が加える(練習場・デバッグモードでは加えない)。見た目の解放(パドルの色・軌跡の色。`lib/render/cosmetics.dart`)は、このレベルだけで決め、解放した状態は保存しない(選んだ色の id だけ `settings.v1` に持つ)。

今日のお題(design.md 9.10)は、`lib/services/quests.dart` の `QuestBoard`(その日の日付 = DAILY と同じ UTC の日数・3 つのお題の種類と難しさ・進み・達成済みか)を `quests.v1`(`{"version":1,"day":N,"quests":[{"kind":"perfect","tier":0,"progress":7,"done":false}, …]}`)に保存する(`records`・`daily.v1`・`settings.v1`・`history.v1`・`progress.v1` は変えない)。目標の値は表(`QuestKind`)から引き、保存しない。日付が今日と違うデータ・壊れたデータは今日の新しいお題にして、壊れたものは `quests.broken` に退避する。エンドレス・DAILY・ステージの結果画面が出た回に `game_screen.dart` の `_onFinished` が数え(練習場・デバッグモードでは数えない)、達成の XP はプレイの XP と合わせて `ProgressNotifier.award` に 1 回で渡す。

### 4.2 ランキング

| ボード | 値 |
| --- | --- |
| エンドレス: スコア | 1回のプレイの最終スコア |
| エンドレス: 到達ラウンド | 最終ラウンド番号 |
| ステージ: 合計スコア | 全ステージの最高スコアの合計(ステージごとにボードを作るとボード数が増え続けるため、合計にした) |
| デイリー: スコア | デイリーチャレンジのスコア (毎回送り、ストアの「最高スコア」で残す)。ボードは 1 つで、日ごとの区切りはストアの「今日」の表示に任せる。送れなかったときは保留しない(後日に送ると別の日に入るため) |

ストアでボードを作るまでの ID は仮の値にし、`LeaderboardConfig.placeholders` に入れておく。入っているボードには送らない(保留もしない)。作り方は [app-store.md](app-store.md) と [play-store.md](play-store.md) の「デイリーのランキング」。

不正対策として、乱数の固定(A3)により「シード + 入力ログ」からスコアを再現できる構造にしておく。サーバーでの検証は将来の課題とする。

## 5. アーキテクチャ

### 5.1 原則

1. **コアのシミュレーションは Flutter に依存しない純粋な Dart にする。** 60Hz 固定・決定的に動き、単体テストで検証できるようにする。
2. **コアは描画・音・振動を直接呼ばない。** 出来事を `GameEvent` として発行し、描画・音・振動・統計がそれを購読する(ブラウザ版の `SFX.x()` や `burst()` の直接呼び出しを置き換える)。
3. **種類の違いはレジストリで、数値と配置はデータ(JSON)で扱う。** ブロック・ボスの攻撃・ステージ・モードを、既存コードの if 文を増やさずに追加できるようにする。
4. **数値は Tuning に集める。** 既定値は `core/config/tuning.dart`、ラウンド・ステージごとの上書きはステージデータの `tuning` に書く。降下速度・砲台の発射間隔・弾速などの計算式も Tuning にまとめた。
5. **描画は状態を読むだけにする。** ゲームの状態はコアが持ち、描画(`FieldPainter`)は毎フレームその状態を読んで描く。

**実装メモ(Flame を使わなかった理由)**: コアがすべての状態を持ち、毎フレームその状態をそのまま描く作りのため、Flame のコンポーネントの木を作るとコアの状態を二重に持つことになる。CustomPainter で即時描画(ブラウザ版の Canvas と同じ書き方)にした。描画が重くなった場合や、スプライト・パーティクルの仕組みが必要になった場合に Flame を検討する。

### 5.2 層の構成

```
UI(Flutter: タイトル / モード選択 / ステージ選択 / 設定 / リザルト)
  │  Riverpod
  ▼
Session(1回のプレイ: GameMode + World + 入力 + 時刻換算)
  │                         ▲
  ▼                         │ GameEvent
Core World(純粋 Dart: エンティティ + System 列 + レジストリ)
  │
  ├─▶ Render(CustomPainter: 状態を読んで描く、イベントでエフェクトを出す)
  ├─▶ Audio(イベント → 効果音、コンボ段階 → BGM)
  ├─▶ Haptics(イベント → 振動パターン)
  └─▶ Services(記録の保存、ランキング、設定)
```

### 5.3 ディレクトリ構成

Flutter プロジェクトはリポジトリ直下の `app/` に置く。アイコンの元画像は `app/branding/icons/` に置く。ストアへ出す fastlane は `app/android/fastlane/` と `app/ios/fastlane/` にあり、その `Gemfile` はリポジトリ直下に置く(Bundler は上のディレクトリをたどって見つける)。

```
app/
  lib/
    core/                         # 純粋 Dart(flutter を import しない)。core.dart でまとめて公開
      sim/        session.dart(実時間 → 固定ステップ), time_sync.dart, rng.dart(mulberry32 互換), geom.dart
      config/     field.dart(盤面の座標), tuning.dart(バランス値), difficulty.dart(難易度 EASY / NORMAL / HARD の倍率)
      entities/   entities.dart(Block, Ball, Bullet, Laser, …)
      blocks/     block_behavior.dart(抽象 + BlockRegistry), standard_blocks.dart(登録一覧),
                  normal / turret / reflector(反射・磁力) / splitter / mirror / wall / keystone / explosive / core_block.dart
      world/      world.dart(状態・公開操作・step)
        systems/  round_system / ball_system / parry_system / block_system / collapse_system /
                  bullet_system / boss_system / item_system.dart(World の part。システムごとに分割)
      stages/     round_spec.dart(RoundSpec + クリア条件), procedural_generator.dart,
                  boss_def.dart(BossDef + 攻撃パターン + BossPatternRegistry),
                  content.dart(JSON の読み込み: EndlessContent / Campaign / StageDef / 星の条件)
      modes/      game_mode.dart(GameMode + EndlessMode + StageMode + PracticeMode・PracticeLog)
      events/     game_event.dart
    app/          providers.dart(音・振動・デバッグモードなど、画面をまたいで使う Provider)
    game/         game_controller.dart(実時間で進め、イベントを演出・音・振動へ配る), game_screen.dart,
                  result_overlay.dart(結果画面), autoplay_bot.dart(撮影用ビルドだけの自動プレイ。promo/ で使う)
    render/       field_painter.dart(盤面・HUD), block_painters.dart(種類ごとの描き方の登録簿), item_painter.dart(アイテムのカプセル), cosmetics.dart(パドル・軌跡の色の表と解放のレベル),
                  fx.dart(パーティクル・ポップアップ・コールアウトなど), pixel.dart(ドット絵の部品), text_cache.dart, palette.dart(16 色のパレットと画面の 3 色)
    audio/        synth.dart(WebAudio 合成の移植), sound_bank.dart(効果音・BGM の定義), audio_service.dart
    haptics/      haptics_service.dart
    input/        input_clock.dart(タッチの時刻の換算), touch_controls.dart(領域方式・レール・PARRY)
    services/     settings.dart(`paddleColor` / `trailColor` を含む), records.dart(記録。`endless` は NORMAL、`endlessEasy` は EASY のエンドレスの記録。`plays` はエンドレスを遊び終えた回数で、古いデータは 0 として読む), beginner_guard.dart(はじめの防壁を付けるかの判定), history.dart(最近のプレイの履歴), progress.dart(プレイヤーレベル。XP の計算 `XpRules`・レベルの曲線 `LevelCurve`・累計 XP の保存), content.dart, leaderboard.dart,
                  ads.dart(インタースティシャル広告と頻度の制限), review.dart(評価の依頼), error_log.dart(予期しない例外の記録)
    ui/           stage_select / help / history / settings / calibration _screen.dart, widgets.dart, stage_text.dart,
                  arcade.dart(タイトル・結果・ポーズで使うドット絵の部品), pixel_icons.dart(ドット絵のアイコン),
                  help_diagram.dart(遊び方の動く図)
      title/      title_screen.dart, title_logo.dart, attract_demo.dart(背景のデモプレイ)
    l10n/         app_ja.arb(テンプレート), app_en.arb
  assets/
    stages/endless.json               # エンドレス: 手作り配置・説明・自動生成の解禁・ボス
    stages/campaign.json              # ステージモード: 章・ステージ・星の条件
    fonts/                            # Silkscreen(英数字)、DotGothic16(日本語。使っている文字だけ)
  branding/icons/                     # アイコンの元画像(flutter_launcher_icons で各サイズを作る)
  test/core/                          # コアの単体テスト。golden/layouts.json はブラウザ版から書き出した配置
  test/app/                           # 画面のテスト(偽の時刻でアプリ全体を動かす)と画面写真
  test/render/                        # 盤面の描画のテストと画面写真
  test/audio/                         # 効果音・BGM の書き出しのテスト
  test/services/                      # 記録・履歴・設定・広告・ランキング・評価の依頼のテスト
  test/game/ test/ui/                 # 結果画面・キャリブレーションなどの画面部品のテスト
  test/l10n/                          # 翻訳ファイル(日本語 / 英語)のキーが揃っているかのテスト
  test/balance/                       # 難易度の確認用。全ステージを自動プレイし、クリア率などを出す(flutter test で明示して動かす)
  integration_test/                   # 実機・エミュレーターで動かすテスト(flutter drive)。smoke_test.dart は CI の e2e が使う
tools/
  subset_jp_font.sh  # 日本語のドット文字 (DotGothic16) を使っている文字だけに絞る。fonttools (pyftsubset) が要る
  make_icons.py      # アプリのアイコンと起動画面の画像をドット絵で描く。Python 3 と Pillow が要る
promo/               # 宣伝動画まわりすべて(promo/README.md)。ゲームの機能とは分けて進める
  capture/           #   実機の画面録画 (capture.sh)
  build/             #   動画の組み立て (build.py、specs/)
  upload/            #   YouTube へのアップロード
  analytics/         #   アナリティクスの CSV (exports/) と集計
  posts/             #   動画の ID ごとの投稿文と 一覧.md
  records/           #   videos.csv (作成日・投稿日・媒体・再生数など)
```

`tools/` の 2 つが要る Python のパッケージは `python3 -m pip install Pillow fonttools` で入る(Pillow は `make_icons.py`、fonttools は `subset_jp_font.sh` の `pyftsubset`)。どちらも Linux と macOS で動く。`promo/` の道具の要るものは `promo/README.md` の「要るもの」にある。

### 5.4 コアの主要な型

```dart
// ブロックの種類ごとの振る舞い (core/blocks/block_behavior.dart)。既定は「通常ブロック」の振る舞い
abstract class BlockBehavior {
  String get id;                        // 'N', 'T', … (配置の文字。legend で読み替え可)
  int get hp;
  int basePoints(Block b, World w);     // 通常ブロックは高さで変わる
  bool get clearable => true;           // 全消しの対象か
  bool get structural => true;          // 崩落の支え合いに含むか
  bool get anchor => false;             // 支点か (要石・コア)
  HitResult onBall(World w, Block b, BallHit hit);              // pass / bounce
  void afterBounce(World w, Block b, Ball ball, double nx, double ny) {}  // 反射ブロックのずれ
  void onBlast(World w, Block b, {required bool breaker});
  bool onReturnedBullet(World w, Block b, Bullet u);            // 弾が消えるなら true
  bool onShot(World w, Block b);                                 // アイテムの SHOT の弾。既定は 1 ダメージ
  bool get dropsItem => true;                                    // アイテムの抽選の対象か (分裂の子は false)
  void onDestroyed(World w, Block b, double cx, double cy) {}   // 誘爆・分裂など
  void onRoundStart(World w, Block b) {}                         // 砲台の初期タイマー
  void onFell(World w, Block b, double cx, double cy) {}        // 崩落した爆薬の爆発
  void update(World w, Block b, double dt) {}                   // 砲台の発射
  void influenceBall(World w, Block b, Ball ball, double dt) {} // 磁力
}

// 1回のプレイの進め方 (core/modes/game_mode.dart)
abstract class GameMode {
  String get recordKey;                 // 記録・ランキングの保存先
  RoundSpec? roundAt(int number);         // null ならモード終了 (ステージクリア)
}

// ラウンド (core/stages/round_spec.dart): 中身 (配置 / ボス)、難易度、周回倍率、クリア条件、Tuning の上書き
// ボスの攻撃 (core/stages/boss_def.dart): BossPattern を実装して BossPatternRegistry に登録する

// コアが発行する出来事 (core/events/game_event.dart)。描画・音・振動・統計が購読する
sealed class GameEvent {}
// RoundStarted, ParrySucceeded, BlockDestroyed, CollapseStarted, BlockFell, BlastExploded,
// PlayerHurt, FeverTimeStarted, BossPhaseChanged, RoundCleared, GameOver, StageCompleted,
// ItemSpawned, ItemTaken, ShotFired, GuardBounced … (約45種)
```

System は `World` が決まった順に呼ぶ(入力 → パドル → パリィの窓 → 降下 / ボス → コンボ → ボール → 砲台 → 弾 → レーザー → 爆発 → 崩落 → クリア判定)。この順序はブラウザ版の `updatePlay` に合わせる。

### 5.5 データ形式

**エンドレス**(`assets/stages/endless.json`)

```json
{
  "roundsPerLoop": 60, "bossEvery": 10, "loopSpeedup": 0.15, "loopIntro": "intro.loop",
  "generator": { "unlock": { "N": 1, "K": 2, "T": 4, "B": 6, "R": 8, "M": 14, "S": 20, "X": 26 } },
  "handcrafted": {
    "2": { "rows": ["...K......K...", "...N......N...", ".NNNNN..NNNNN.", ".NNNNN..NNNNN.", "..NNN....NNN.."],
           "intro": "intro.keystone" }
  },
  "bosses": [
    { "template": ["#T#####T#", "NNNNNNNNN", "NNN.C.NNN", "#NN...NN#"], "coreHp": 8, "timeLimit": 90,
      "patterns": [{ "type": "fan", "from": 1 }, { "type": "aimed3", "from": 2 },
                   { "type": "laser", "from": 2 }, { "type": "spiral", "from": 3 }] }
  ]
}
```

**ステージモード**(`assets/stages/campaign.json`)

```json
{
  "chapters": [{
    "id": "ch01", "title": { "ja": "第1章 基礎訓練", "en": "CHAPTER 1  BASICS" },
    "stages": [{
      "id": "1-7", "title": { "ja": "防衛線", "en": "HOLD THE LINE" },
      "rounds": [{ "endless": 11, "intro": "intro.survive",
                  "clear": { "type": "survive", "value": 40 }, "tuning": { "descentBase": 7 } }],
      "stars": [{ "type": "clear" }, { "type": "graze", "value": 5 }, { "type": "noHit" }]
    }]
  }]
}
```

- ラウンドは `rows`(配置を直接書く。`legend` で文字をブロック ID に読み替え可)/ `endless`(エンドレスの W 番号の中身)/ `boss`(ボス番号)のどれかで書く。共通で `difficulty`・`clear`・`tuning`・`intro` を書ける。
- アイテム(design.md 7.10): 章・ステージ・ラウンドに `"items": false` を書くと、その範囲では出ない(内側の指定が優先。既定は出す。第1章は章ごと `false`)。エンドレスは `itemsFromRound`(既定 3。0 なら出ない)から出る。数値(`itemChance` など)は `tuning` で上書きできる。
- クリア条件 `clear.type`: `annihilate`(既定。ボス戦はコア全破壊)/ `score` / `survive`。
- 星 `stars[].type`: `clear` / `noHit` / `time`(秒以内)/ `score` / `just` / `perfect` / `collapse` / `chainBlast` / `returnKills` / `graze` / `ricochet`。
- 自動生成(`genLayout`)は Dart に移植した。解禁ラウンドは JSON、形の候補・出現率・上限数はコード(`procedural_generator.dart`)にある。mulberry32 は 32bit 整数演算を再現しており、ブラウザ版と同じ配置になることをテストで保証している。

### 5.6 拡張の手順

| 追加するもの | 手順 |
| --- | --- |
| ブロック | `BlockBehavior` を実装して `standard_blocks.dart` に登録する → 描き方を `BlockPainterRegistry` に登録する(省くと標準の描き方)→ 色を `Palette.blocks` に足す → 配置の文字として使う。自動生成に入れる場合は `endless.json` の `generator.unlock` と `procedural_generator.dart` の出現率に足す |
| ステージ | `campaign.json` に追記するだけ(コードの変更は不要)。章を足せば自動で解禁の順番に入る |
| ボス | `endless.json` の `bosses` に追記する。新しい攻撃が必要なら `BossPattern` を実装して `BossPatternRegistry.standard` に登録する |
| モード | `GameMode` を実装し、タイトル画面にボタンを足す(例: デイリーチャレンジ、ボスラッシュ) |
| 効果音 | `sound_bank.dart` に合成の定義を足し、`audio_service.dart` でイベントに結びつける |
| 機能 | System を1つ追加して `World` の更新順に差し込み、必要なら `GameEvent` を追加する。演出・音・振動はイベントの購読を足す |
| オンライン機能 | `services/` にインターフェースを置き、実装を差し替える(例: クラウドセーブ、課金) |

## 6. 実装の進め方

| フェーズ | 内容 | 完了の目安 |
| --- | --- | --- |
| 0 | 本書の作成、design.md を実装に合わせて更新 | 本書と design.md 第8章(当時の 8.3 / 8.4 は、のちに本文と第9章へ取り込んだ) |
| 1 | Flutter SDK の導入と `app/` の作成、コアの移植(A1〜A3 の修正を含む)、配置の一致テスト | `flutter test` で R1〜60 の配置がブラウザ版と一致する |
| 2 | 描画(CustomPainter)、タッチ操作、HUD・演出、エンドレスモード | シミュレーター / 実機でエンドレスを通しで遊べる |
| 3 | 音、振動、設定、キャリブレーション、ポーズ・中断、画質・アクセシビリティ設定、多言語化 | ブラウザ版と同等以上の体験になる |
| 4 | 配置・ボスを JSON に出し、ステージモード(第1章、星評価、解禁)を作る | ステージ選択から第1章を遊べる |
| 5 | ランキング、アイコン・起動画面、ストア用ビルド。`legacy/` を削除する | TestFlight / Play の内部テストに出せる |

## 7. 検証

- 単体テスト(`flutter test`)
  - 配置の一致: ブラウザ版から書き出した配置(`test/core/golden/layouts.json`)と Dart の生成結果が R1〜60 で完全に一致する。
  - パリィ判定の境界: 接触時刻との差が ±12 / 30 / 100ms ちょうどのときの判定。
  - 崩落: 要石の破壊、つながりの切断で、期待どおりのブロックが崩れる。
  - スコア: 崩落・連鎖爆発・跳弾のボーナス計算。
  - 決定性: 同じシードと同じ入力ログから、同じスコアになる。アイテムの抽選は専用の乱数で行い、ほかの乱数を引く回数を変えない(`test/core/items_test.dart`)。はじめの防壁(design.md 7.10)は `World.beginnerGuard`(外から渡すフラグ)だけで決まり、乱数を引かない(`test/core/beginner_guard_test.dart`)。
  - バランス: `test/balance/balance_report.dart`(難易度ごとのクリア率)と `test/balance/item_report.dart`(アイテムなし / あり / 全部取るの比較)。どちらも手で流す(`flutter test test/balance/...`。CI では `_test.dart` でないので動かない)。
- `flutter analyze` で警告がない。
- iOS シミュレーターと Android エミュレーターで R1〜R10(ボス1)を通しで遊び、ブラウザ版と並べて挙動・数値・演出を比べる。
- 実機で、FEVER TIME 中や大崩落の最中も 60fps 以上を保つことを確認する。
- キャリブレーションで測った補正値で、判定が体感と合うことを確認する。
- ランキングは TestFlight と Play の内部テストトラックで、送信と表示を確認する。

## 8. 実装の状況

フェーズ 0〜5 のコードは実装済みで、iOS(App Store)と Android(Google Play)に公開している。今の版は `app/pubspec.yaml` の `version` と GitHub の Releases(`vX.Y.Z`)を見る。版ごとの確認は次のように分けている。

| 確認 | どこで |
| --- | --- |
| `flutter analyze`・`flutter test` | CI の `check.yml`(PR ごととリリースの前)。テストは `app/test/` の `*_test.dart`(件数は増え続けるので書かない。数えるときは `flutter test` の最後の行を見る) |
| エミュレーターでのスモークテスト | CI の `pr.yml` の `e2e`(`integration_test/smoke_test.dart`)と、Issue から実装するときの `implement.yml`。どの PR で動くかは [release-flow.md](release-flow.md) 第2章 |
| 実機での確認 | テスト配信(TestFlight / Play の内部テスト)のあとに人が行う([release-flow.md](release-flow.md) 第8章) |
| 画面写真 | `test/app/screenshots/` と `test/render/screenshots/` に、テストで描いた画面の写真がある(作り直すには `flutter test test/app test/render --dart-define=screenshots=true --update-goldens`) |
| Web ビルド | `flutter build web` が通る(開発中に Chrome で確認するためだけに使う。ストアには出さない。音とランキングは無効) |

### 実行のしかた

```sh
cd app
flutter pub get
flutter run                 # 接続した端末 / シミュレーターで起動
flutter test                # テスト
flutter build ipa --release # iOS (要: 署名の設定、第9章)
flutter build appbundle     # Android (要: key.properties、第9章)
```

## 9. ストア公開までの手順

この章は最初の公開の手順。2回目以降のビルドとアップロードは CI で行う([release-flow.md](release-flow.md))。

掲載文・スクリーンショット・審査メモなど、App Store Connect に入力する内容は [app-store.md](app-store.md) にまとめた。Google Play Console に入力する内容は [play-store.md](play-store.md) にまとめた。

### 9.1 アプリ側で設定済みのもの

| 項目 | 設定 |
| --- | --- |
| バンドル ID | `com.watsuwo.parrybreak`(iOS / Android 共通。旧 WebView 版の `com.watsuwo.ricochet` は App Store に登録していなかったため、アプリ名に合わせて変えた) |
| 画面 | 横画面固定・全画面・ステータスバー非表示・120Hz(`CADisableMinimumFrameDurationOnPhone`) |
| 言語 | `Info.plist` の `CFBundleLocalizations` に en / ja。これがないと App Store で対応言語が英語だけになる |
| 暗号化 | `ITSAppUsesNonExemptEncryption = false`(輸出コンプライアンスの質問が出ない) |
| Game Center | `ios/Runner/Runner.entitlements`(`com.apple.developer.game-center`)を Runner の全構成に設定済み |
| ランキング | `LeaderboardConfig.iosEnabled = true`。ID は `com.watsuwo.parrybreak.endless_score` / `.endless_wave` / `.stages_total`。デイリーの `.daily_score` は App Store Connect で作るまで仮(`placeholders`)で送らない。Android は `androidEnabled = false` のまま |
| 評価の依頼 | ステージを星3つでクリアして結果画面から戻るときに、OS 標準の評価ダイアログを出す(`lib/services/review.dart`、`in_app_review`)。クリア済みが5面以上、前回から60日以上、通算3回まで。出したときはその回の広告は出さない。データは集めないので、プライバシーの申告は変わらない |
| アイコン・起動画面 | 16 色のドット絵で、`python3 tools/make_icons.py` が描く(元画像の `branding/icons/` と、iOS / Android / Web の各サイズをまとめて書き出す)。元画像だけ変えたときは `dart run flutter_launcher_icons`、`dart run flutter_native_splash:create` でも作り直せる |
| ポリシー・サポート | 別のリポジトリ `watsuwo/watsuwo.github.io` の `parry-break/privacy.html` と `parry-break/support.html` を GitHub Pages で公開している(https://watsuwo.github.io/parry-break/privacy と https://watsuwo.github.io/parry-break/support)。広告(AdMob)の `app-ads.txt` も同じリポジトリにある |

### 9.2 iOS の公開手順

1. **署名**: Xcode → Settings → Accounts に Apple ID を追加する。`app/ios/Runner.xcworkspace` を開き、Runner → Signing & Capabilities で Team を選ぶ。自動署名で Bundle ID が登録され、Game Center も有効になる。
2. **App Store Connect** → マイ App → 新規 App。プラットフォーム iOS、名前 PARRY BREAK、プライマリ言語は日本語、バンドル ID `com.watsuwo.parrybreak`、SKU `parrybreak`。
3. **Game Center**: リーダーボードを3つ作る(クラシック、整数、大きいほど上位、名前は日本語と英語)。ID は 9.1 の表のとおり。一度作った ID は削除しても使い回せない。バージョンのページの Game Center 欄で、3つをこのバージョンに含める。

   | ID | 内容 | 名前 |
   | --- | --- | --- |
   | `com.watsuwo.parrybreak.endless_score` | エンドレスの最終スコア | エンドレス: スコア / Endless: Score |
   | `com.watsuwo.parrybreak.endless_wave` | エンドレスの到達ラウンド | エンドレス: 到達ラウンド / Endless: Round |
   | `com.watsuwo.parrybreak.stages_total` | 全ステージの最高スコアの合計 | ステージ: 合計スコア / Stages: Total Score |

4. **ビルドとアップロード**: `cd app && flutter build ipa --release`。できた `build/ios/archive/Runner.xcarchive` を Xcode の Organizer で開き、Distribute App → App Store Connect でアップロードする。これは最初の公開の手順。2回目以降は CI(`release.yml`)がビルドしてアップロードし、ビルド番号には `release.yml の実行番号 + 100` を付ける([release-flow.md](release-flow.md) 第1章)。`pubspec.yaml` の `+` の後ろは手元のビルド用で、ストアには使わない。
5. **TestFlight**: 実機で、操作感・判定・音・振動・Game Center(サインイン、スコアの送信、ランキング画面)を確かめる。iOS は広告を出さないので、トラッキング許可のダイアログも同意の画面も出ず、広告も出ない(9.3)。
6. **審査に出す**: [app-store.md](app-store.md) の内容(App のプライバシーは「データの収集なし」)を入力し、スクリーンショットを載せて提出する。

### 9.3 広告の設定

広告の処理は `lib/services/ads.dart` にある。**広告を出すのは Android だけ**。iOS は有料(買い切り)にしたので出さない(`AdsConfig.iosEnabled` が `false`。`createAdsService` が `DisabledAds` を返し、同意の画面・トラッキング許可のダイアログも出さず、SDK も初期化しない)。以下の頻度の制限・読み込みは Android の話。

**出すタイミング**: 結果画面の TITLE / STAGE SELECT で戻るときだけ出す。RETRY・NEXT STAGE・ポーズ中のメニュー・プレイ中には出さない。デバッグモードのプレイの後にも出さない。

**頻度の制限**(`InterstitialPolicy`)

| 制限 | 値 |
| --- | --- |
| 遊び始めの猶予 | 結果画面を3回見るまで。この間は広告を出さない(読み込みもしない)。4回目の結果画面から戻るときから出せる。デバッグモードのプレイは数えない。同意の画面(EU の同意)は猶予に関係なく最初の起動で出す(iOS で広告を出していたころは、審査でトラッキング許可のダイアログを確かめられるようにするためでもあった)。デバッグビルドでは猶予なし(最初の結果画面から出せる) |
| 前回からの間隔 | 3分以上 |
| 1日の上限 | 8回 |

端末の時計が戻されて前回の表示が未来の時刻になったときは、間隔の制限を満たしたものとして扱う。

**読み込み**(`AdMobAds`)

- 結果画面が出たとき(デバッグモードのプレイを除く)と、アプリが前面に戻ったときに読み込んでおく(猶予の間は読み込まない)。戻るボタンを押した時点で読み込み済みの広告だけを出す
- 読み込んでから50分たった広告は捨てて読み込み直す(AdMob の広告は約1時間で期限が切れる)
- 読み込みに失敗したら、30秒・1分・2分・4分の間隔で再試行する。使い切ったら、次に結果画面が出るまで試さない
- その日の上限(8回)まで出したら、日付が変わるまで読み込まない(結果画面・前面復帰・再試行のどれでも)。出せない広告を読み込むと表示率が下がり、通信量も無駄になるため。日付が変わったあとの結果画面や前面復帰で、また読み込む。前回から3分たっていないときは、待たずに先に読み込んでおく(読み込みに時間がかかるため)
- 起動時に同意の更新や SDK の初期化でつまずいたら、前面に戻ったときにやり直す。同意の更新が済んでいれば、同意の画面は出し直さない
- SDK の呼び出しは `AdsSdk` にまとめてあり、テストでは偽物に差し替える(`test/services/ads_test.dart`)

**リリース前の作業**

1. AdMob でアプリ(iOS / Android)とインタースティシャルの広告ユニットを作る。
2. テスト用の ID を本番の ID に置き換える: `AdsConfig` の広告ユニット ID、`ios/Runner/Info.plist` の `GADApplicationIdentifier`、`android/app/src/main/AndroidManifest.xml` の `com.google.android.gms.ads.APPLICATION_ID`。**置き換え済み**。iOS はアプリ `ca-app-pub-4435922675604695~8150605646`、インタースティシャル `ca-app-pub-4435922675604695/2233314968`。Android はアプリ `ca-app-pub-4435922675604695~7228403610`、インタースティシャル `ca-app-pub-4435922675604695/7946499628`。デバッグビルドでは、本番の ID があってもテスト用の広告ユニットを使う。
3. AdMob の「プライバシーとメッセージ」で、EU 向けの同意メッセージを作る。ATT の許可ダイアログはアプリが同意の流れのあと、AdMob を初期化する前に直接出す(UMP の IDFA の説明メッセージ任せにすると、設定や地域によってダイアログが出ず、審査で Guideline 2.1 の指摘を受けた)。
4. `Info.plist` の `SKAdNetworkItems` に、Google が公開している一覧を入れる(いまは Google のものだけ)。`NSUserTrackingUsageDescription` の日本語は `ios/Runner/ja.lproj/InfoPlist.strings` にある。
5. App Store Connect の「App のプライバシー」と、Google Play の「データ セーフティ」に広告の利用を書く。

広告を止めるときは `AdsConfig.androidEnabled` / `AdsConfig.iosEnabled` を `false` にする。iOS で出し直すときに戻すもの(`Info.plist` のトラッキング許可の説明・`SKAdNetworkItems`、App のプライバシーの申告)は [app-store.md](app-store.md) の「App のプライバシー」にある。

### 9.4 Android

- **ランキング**: Google Play Console で Play Games サービスを設定し、リーダーボードを3つ作る。リーダーボード ID を `LeaderboardConfig.android` に、プロジェクト ID を `android/app/src/main/res/values/games-ids.xml` の `app_id` に書き、`LeaderboardConfig.androidEnabled` を `true` にする。設定するまで、Android ではランキングのボタンが出ず、スコアも送らない。
- **ビルド環境**: JDK 17 以上と Android SDK(platform 36、NDK 28.2)が要る。`flutter doctor` の Android toolchain に ✓ が付けばよい。初回のビルドでは、足りない SDK の部品(platform 35、CMake)を Gradle が自動で入れる。
- **署名**: Play には、アップロード鍵で署名した App Bundle を上げる。Play アプリ署名(Play App Signing)により、ストアで配るアプリは Google が管理する鍵で署名し直される。そのため、アップロード鍵をなくしても、Play Console から作り直しを申請できる。
  1. 鍵を作る。鍵はリポジトリの外に置く。PKCS12 では鍵のパスワードがキーストアのパスワードと同じになる。

     ```sh
     keytool -genkeypair -keystore ~/keys/parrybreak/upload-keystore.jks -storetype PKCS12 \
       -keyalg RSA -keysize 2048 -validity 10000 -alias upload
     ```

  2. `app/android/key.properties`(git には入れない)に書く。`storeFile` は絶対パスで書く(相対パスだと `android/app/` から探される)。このファイルがないと、リリースビルドもデバッグ鍵で署名され、Play には上げられない。

     ```properties
     storeFile=/home/<ユーザー名>/keys/parrybreak/upload-keystore.jks
     storePassword=<パスワード>
     keyAlias=upload
     keyPassword=<パスワード>
     ```

  3. 鍵ファイルとパスワードを、別々の場所にバックアップする。

  いまのアップロード鍵は iliveoyama-creator が保管している(`CN=watsuwo, O=watsuwo, C=JP`、SHA-256 `11:AE:30:B4:E2:C8:D9:86:D1:B9:73:FF:E9:FE:87:68:1B:D4:A9:19:A1:9C:7A:C0:BC:E1:3A:C7:43:EE:3E:8F`)。
- **ビルド**: `cd app && flutter build appbundle`。できた `build/app/outputs/bundle/release/app-release.aab` を Play Console に上げる。`keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab` の Owner と SHA-256 がアップロード鍵と同じなら、正しく署名できている。2回目以降は、iOS と同じく CI(`release.yml`)がビルドしてアップロードし、ビルド番号を付ける([release-flow.md](release-flow.md) 第1章)。

## 10. 残作業

| 項目 | 内容 |
| --- | --- |
| Android のランキング | Play Games サービスの設定(9.4)。設定するまで `LeaderboardConfig.androidEnabled` は `false` のまま |
| iPad のレイアウト | 4:3 では上下に余白が出る。HUD を盤面の外に出す配置は未対応 |
| 音の共存 | iOS で他アプリの音楽を流しながら遊ぶ設定は未対応(オーディオセッションの設定が必要) |
| ゲームパッド | 入力は抽象化済み。ゲームパッドの読み取りは未実装 |
| 広告 | リワード広告とボス練習モード |

