import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ja.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ja'),
  ];

  /// No description provided for @menuStages.
  ///
  /// In ja, this message translates to:
  /// **'ステージ'**
  String get menuStages;

  /// No description provided for @menuHowToPlay.
  ///
  /// In ja, this message translates to:
  /// **'遊び方'**
  String get menuHowToPlay;

  /// No description provided for @menuSettings.
  ///
  /// In ja, this message translates to:
  /// **'設定'**
  String get menuSettings;

  /// No description provided for @menuHistory.
  ///
  /// In ja, this message translates to:
  /// **'プレイ記録'**
  String get menuHistory;

  /// No description provided for @historyEmpty.
  ///
  /// In ja, this message translates to:
  /// **'まだ記録がありません。結果画面まで遊ぶと、ここに残ります'**
  String get historyEmpty;

  /// No description provided for @historyCleared.
  ///
  /// In ja, this message translates to:
  /// **'クリア'**
  String get historyCleared;

  /// No description provided for @historyFailed.
  ///
  /// In ja, this message translates to:
  /// **'未クリア'**
  String get historyFailed;

  /// No description provided for @back.
  ///
  /// In ja, this message translates to:
  /// **'戻る'**
  String get back;

  /// No description provided for @helpMoveTitle.
  ///
  /// In ja, this message translates to:
  /// **'移動'**
  String get helpMoveTitle;

  /// No description provided for @helpMoveZones.
  ///
  /// In ja, this message translates to:
  /// **'画面の左半分をドラッグして、パドルを左右に動かす'**
  String get helpMoveZones;

  /// No description provided for @helpMoveRail.
  ///
  /// In ja, this message translates to:
  /// **'左のレールをドラッグして、パドルを左右に動かす'**
  String get helpMoveRail;

  /// No description provided for @helpParryTitle.
  ///
  /// In ja, this message translates to:
  /// **'発射・パリィ'**
  String get helpParryTitle;

  /// No description provided for @helpParryZones.
  ///
  /// In ja, this message translates to:
  /// **'画面の右半分をタップすると、ボールを打ち出す\nボールや敵の弾がパドルに当たる瞬間にタップすると、強く弾き返せる(パリィ)'**
  String get helpParryZones;

  /// No description provided for @helpParryRail.
  ///
  /// In ja, this message translates to:
  /// **'PARRY ボタンを押すと、ボールを打ち出す\nボールや敵の弾がパドルに当たる瞬間に押すと、強く弾き返せる(パリィ)'**
  String get helpParryRail;

  /// No description provided for @helpTimingTitle.
  ///
  /// In ja, this message translates to:
  /// **'タイミング'**
  String get helpTimingTitle;

  /// No description provided for @helpTimingBody.
  ///
  /// In ja, this message translates to:
  /// **'当たる瞬間にぴったり合わせるほど、弾き返したボールが強くなる\nPERFECT:ボールがブロックを突き抜けて進む\nJUST(さらにぴったり):次に当たった所で衝撃波が出て、周りのブロックもまとめて壊す'**
  String get helpTimingBody;

  /// No description provided for @helpChainTitle.
  ///
  /// In ja, this message translates to:
  /// **'連鎖'**
  String get helpChainTitle;

  /// No description provided for @helpChainBody.
  ///
  /// In ja, this message translates to:
  /// **'白いブロック(要石)は、つながったブロックの塊を支えている。壊すと、支えを失った塊がまとめて崩れ落ちる\nオレンジのしま模様のブロック(爆薬)は、壊すと周りを吹き飛ばす。近くの爆薬にも次々に燃え移る\nパリィが続くと、パリィの音が 1 段ずつ高くなる'**
  String get helpChainBody;

  /// No description provided for @helpComboTitle.
  ///
  /// In ja, this message translates to:
  /// **'COMBO・FEVER TIME'**
  String get helpComboTitle;

  /// No description provided for @helpComboBody.
  ///
  /// In ja, this message translates to:
  /// **'パリィや敵弾の撃ち返しを決めると、上の COMBO メーターが満ちていく。段階が上がるほど、得点の倍率(×1 → ×2 → ×4 → ×8)とボールの速さが上がる\nメーターが満ちると FEVER TIME。しばらくの間、ボールがブロックを貫き、倍率は ×16\n敵の弾に当たると、COMBO は下がる'**
  String get helpComboBody;

  /// No description provided for @helpGrazeTitle.
  ///
  /// In ja, this message translates to:
  /// **'GRAZE・RICOCHET'**
  String get helpGrazeTitle;

  /// No description provided for @helpGrazeBody.
  ///
  /// In ja, this message translates to:
  /// **'GRAZE:敵の弾をパドルに当てず、すれすれでよけると決まる。COMBO が上がる\nRICOCHET:ボールがパドルに戻るまでに、続けて 8 個以上壊すと決まる。数が多いほど高得点'**
  String get helpGrazeBody;

  /// No description provided for @helpItemTitle.
  ///
  /// In ja, this message translates to:
  /// **'ITEM'**
  String get helpItemTitle;

  /// No description provided for @helpItemBody.
  ///
  /// In ja, this message translates to:
  /// **'ブロックを壊すと、ときどきカプセルが落ちてくる。パドルで受けると取れる\nパリィで受けると、効果が強くなる(名前に + が付く)\nW:パドルが広がる M:分身弾が出る S:パリィのたびに弾を撃つ\nB:次に当たった所で衝撃波 G:下に防壁ができる C:ボールが遅くなる'**
  String get helpItemBody;

  /// No description provided for @helpOverTitle.
  ///
  /// In ja, this message translates to:
  /// **'ゲームオーバー'**
  String get helpOverTitle;

  /// No description provided for @helpOverBody.
  ///
  /// In ja, this message translates to:
  /// **'ボールを画面の下に落とすと終わり\nブロックが赤い点線(デッドライン)まで下りてきても終わり'**
  String get helpOverBody;

  /// No description provided for @helpPauseTitle.
  ///
  /// In ja, this message translates to:
  /// **'一時停止'**
  String get helpPauseTitle;

  /// No description provided for @helpPauseBody.
  ///
  /// In ja, this message translates to:
  /// **'右上の Ⅱ をタップすると、一時停止する'**
  String get helpPauseBody;

  /// No description provided for @helpKeysMove.
  ///
  /// In ja, this message translates to:
  /// **'キーボード:←→ か A / D で移動'**
  String get helpKeysMove;

  /// No description provided for @helpKeysParry.
  ///
  /// In ja, this message translates to:
  /// **'キーボード:Space か Enter で発射・パリィ'**
  String get helpKeysParry;

  /// No description provided for @helpKeysPause.
  ///
  /// In ja, this message translates to:
  /// **'キーボード:Esc か P で一時停止'**
  String get helpKeysPause;

  /// No description provided for @helpPrev.
  ///
  /// In ja, this message translates to:
  /// **'前へ'**
  String get helpPrev;

  /// No description provided for @helpNext.
  ///
  /// In ja, this message translates to:
  /// **'次へ'**
  String get helpNext;

  /// No description provided for @bestScoreClearOnly.
  ///
  /// In ja, this message translates to:
  /// **'クリアした回のみ記録'**
  String get bestScoreClearOnly;

  /// No description provided for @resultCauseBall.
  ///
  /// In ja, this message translates to:
  /// **'ボールを落とした'**
  String get resultCauseBall;

  /// No description provided for @resultCauseBreached.
  ///
  /// In ja, this message translates to:
  /// **'ブロックが下まで来た'**
  String get resultCauseBreached;

  /// No description provided for @resultCauseTime.
  ///
  /// In ja, this message translates to:
  /// **'時間切れ'**
  String get resultCauseTime;

  /// No description provided for @resultCauseDetail.
  ///
  /// In ja, this message translates to:
  /// **'最後のパリィから{sec}秒・ボールは段階{tier}'**
  String resultCauseDetail(String sec, String tier);

  /// No description provided for @resultCauseDetailFever.
  ///
  /// In ja, this message translates to:
  /// **'最後のパリィから{sec}秒・FEVER TIME 中'**
  String resultCauseDetailFever(String sec);

  /// No description provided for @resultCauseNoParry.
  ///
  /// In ja, this message translates to:
  /// **'一度もパリィしないまま'**
  String get resultCauseNoParry;

  /// No description provided for @resultGapTitle.
  ///
  /// In ja, this message translates to:
  /// **'あと少し'**
  String get resultGapTitle;

  /// No description provided for @resultGapAnnihilate.
  ///
  /// In ja, this message translates to:
  /// **'全消しまで残り{n}個'**
  String resultGapAnnihilate(String n);

  /// No description provided for @resultGapScore.
  ///
  /// In ja, this message translates to:
  /// **'目標スコアまで残り{n}'**
  String resultGapScore(String n);

  /// No description provided for @resultGapSurvive.
  ///
  /// In ja, this message translates to:
  /// **'生き残りまで残り{n}秒'**
  String resultGapSurvive(String n);

  /// No description provided for @resultGapBoss.
  ///
  /// In ja, this message translates to:
  /// **'ボスの残り HP {n}'**
  String resultGapBoss(String n);

  /// No description provided for @resultNearBest.
  ///
  /// In ja, this message translates to:
  /// **'自己ベストまであと{n}点'**
  String resultNearBest(String n);

  /// No description provided for @resultNearToday.
  ///
  /// In ja, this message translates to:
  /// **'今日の記録まであと{n}点'**
  String resultNearToday(String n);

  /// No description provided for @resultNearRankRounds.
  ///
  /// In ja, this message translates to:
  /// **'{rank} ランクまであと{n}ラウンド'**
  String resultNearRankRounds(String rank, int n);

  /// No description provided for @resultNearRankScore.
  ///
  /// In ja, this message translates to:
  /// **'{rank} ランクまであと{score}点'**
  String resultNearRankScore(String rank, String score);

  /// No description provided for @resultNearRankBoth.
  ///
  /// In ja, this message translates to:
  /// **'{rank} ランクまであと{n}ラウンド・あと{score}点'**
  String resultNearRankBoth(String rank, int n, String score);

  /// No description provided for @unlockBy.
  ///
  /// In ja, this message translates to:
  /// **'{stage} をクリアすると開く'**
  String unlockBy(String stage);

  /// No description provided for @starClear.
  ///
  /// In ja, this message translates to:
  /// **'クリア'**
  String get starClear;

  /// No description provided for @starNoHit.
  ///
  /// In ja, this message translates to:
  /// **'一度も被弾せずにクリア'**
  String get starNoHit;

  /// No description provided for @starTime.
  ///
  /// In ja, this message translates to:
  /// **'{seconds}秒以内にクリア'**
  String starTime(String seconds);

  /// No description provided for @starScore.
  ///
  /// In ja, this message translates to:
  /// **'スコア {value} 以上'**
  String starScore(String value);

  /// No description provided for @starJust.
  ///
  /// In ja, this message translates to:
  /// **'JUST を {value} 回出す'**
  String starJust(String value);

  /// No description provided for @starPerfect.
  ///
  /// In ja, this message translates to:
  /// **'PERFECT 以上を {value} 回出す'**
  String starPerfect(String value);

  /// No description provided for @starCollapse.
  ///
  /// In ja, this message translates to:
  /// **'COLLAPSE ×{value} 以上を決める'**
  String starCollapse(String value);

  /// No description provided for @starChainBlast.
  ///
  /// In ja, this message translates to:
  /// **'CHAIN BLAST ×{value} 以上を決める'**
  String starChainBlast(String value);

  /// No description provided for @starReturnKills.
  ///
  /// In ja, this message translates to:
  /// **'撃ち返した弾でブロックを {value} 個壊す'**
  String starReturnKills(String value);

  /// No description provided for @starGraze.
  ///
  /// In ja, this message translates to:
  /// **'GRAZE を {value} 回決める'**
  String starGraze(String value);

  /// No description provided for @starRicochet.
  ///
  /// In ja, this message translates to:
  /// **'RICOCHET ×{value} 以上を決める'**
  String starRicochet(String value);

  /// No description provided for @clearAnnihilate.
  ///
  /// In ja, this message translates to:
  /// **'目標: ブロックをすべて壊す'**
  String get clearAnnihilate;

  /// No description provided for @clearScore.
  ///
  /// In ja, this message translates to:
  /// **'目標: スコア {value} に到達'**
  String clearScore(String value);

  /// No description provided for @clearSurvive.
  ///
  /// In ja, this message translates to:
  /// **'目標: {seconds}秒間耐え抜く'**
  String clearSurvive(String seconds);

  /// No description provided for @clearBoss.
  ///
  /// In ja, this message translates to:
  /// **'目標: コアをすべて破壊'**
  String get clearBoss;

  /// No description provided for @settingsTabControls.
  ///
  /// In ja, this message translates to:
  /// **'操作'**
  String get settingsTabControls;

  /// No description provided for @settingsTabSound.
  ///
  /// In ja, this message translates to:
  /// **'サウンド'**
  String get settingsTabSound;

  /// No description provided for @settingsTabDisplay.
  ///
  /// In ja, this message translates to:
  /// **'表示'**
  String get settingsTabDisplay;

  /// No description provided for @settingsTabOther.
  ///
  /// In ja, this message translates to:
  /// **'その他'**
  String get settingsTabOther;

  /// No description provided for @settingsControls.
  ///
  /// In ja, this message translates to:
  /// **'操作方法'**
  String get settingsControls;

  /// No description provided for @controlsZones.
  ///
  /// In ja, this message translates to:
  /// **'画面の左右'**
  String get controlsZones;

  /// No description provided for @controlsRailH.
  ///
  /// In ja, this message translates to:
  /// **'レール(横)'**
  String get controlsRailH;

  /// No description provided for @controlsRailV.
  ///
  /// In ja, this message translates to:
  /// **'レール(縦)'**
  String get controlsRailV;

  /// No description provided for @settingsSensitivity.
  ///
  /// In ja, this message translates to:
  /// **'移動感度'**
  String get settingsSensitivity;

  /// No description provided for @settingsTiming.
  ///
  /// In ja, this message translates to:
  /// **'判定タイミング補正'**
  String get settingsTiming;

  /// No description provided for @settingsTimingHelp.
  ///
  /// In ja, this message translates to:
  /// **'画面表示やタッチの遅れを補正するため、入力をこの時間だけ早く受け付けたものとして扱います'**
  String get settingsTimingHelp;

  /// No description provided for @calibrate.
  ///
  /// In ja, this message translates to:
  /// **'測定する'**
  String get calibrate;

  /// No description provided for @settingsBgm.
  ///
  /// In ja, this message translates to:
  /// **'BGM の音量'**
  String get settingsBgm;

  /// No description provided for @settingsSfx.
  ///
  /// In ja, this message translates to:
  /// **'効果音の音量'**
  String get settingsSfx;

  /// No description provided for @settingsHaptics.
  ///
  /// In ja, this message translates to:
  /// **'振動'**
  String get settingsHaptics;

  /// No description provided for @settingsQuality.
  ///
  /// In ja, this message translates to:
  /// **'画質'**
  String get settingsQuality;

  /// No description provided for @qualityHigh.
  ///
  /// In ja, this message translates to:
  /// **'高'**
  String get qualityHigh;

  /// No description provided for @qualityLow.
  ///
  /// In ja, this message translates to:
  /// **'低(省電力)'**
  String get qualityLow;

  /// No description provided for @settingsReduceEffects.
  ///
  /// In ja, this message translates to:
  /// **'演出を控えめにする'**
  String get settingsReduceEffects;

  /// No description provided for @settingsReduceEffectsHelp.
  ///
  /// In ja, this message translates to:
  /// **'フラッシュ・点滅・画面の揺れと、メニューの動きを抑えます'**
  String get settingsReduceEffectsHelp;

  /// No description provided for @settingsShowTiming.
  ///
  /// In ja, this message translates to:
  /// **'タイミングの表示'**
  String get settingsShowTiming;

  /// No description provided for @settingsParryMarker.
  ///
  /// In ja, this message translates to:
  /// **'パリィの目印'**
  String get settingsParryMarker;

  /// No description provided for @settingsParryMarkerHelp.
  ///
  /// In ja, this message translates to:
  /// **'ボールが届く位置を、パドルの線に出す'**
  String get settingsParryMarkerHelp;

  /// No description provided for @settingsShowTimingHelp.
  ///
  /// In ja, this message translates to:
  /// **'パリィの判定の下に、早い (EARLY)・遅い (LATE) とずれ (ms) を出します'**
  String get settingsShowTimingHelp;

  /// No description provided for @practiceHelp.
  ///
  /// In ja, this message translates to:
  /// **'ボールは落としても 1 秒で出直します。ここでのプレイは記録に残りません'**
  String get practiceHelp;

  /// No description provided for @settingsLanguage.
  ///
  /// In ja, this message translates to:
  /// **'言語'**
  String get settingsLanguage;

  /// No description provided for @settingsAdPrivacy.
  ///
  /// In ja, this message translates to:
  /// **'広告のプライバシー設定'**
  String get settingsAdPrivacy;

  /// No description provided for @settingsDebugMode.
  ///
  /// In ja, this message translates to:
  /// **'デバッグモード'**
  String get settingsDebugMode;

  /// No description provided for @settingsDebugModeHelp.
  ///
  /// In ja, this message translates to:
  /// **'すべてのステージを遊べます。スコアは記録されず、ランキングにも登録されません'**
  String get settingsDebugModeHelp;

  /// No description provided for @debugModeOn.
  ///
  /// In ja, this message translates to:
  /// **'デバッグモード ON'**
  String get debugModeOn;

  /// No description provided for @debugModeOff.
  ///
  /// In ja, this message translates to:
  /// **'デバッグモード OFF'**
  String get debugModeOff;

  /// No description provided for @languageSystem.
  ///
  /// In ja, this message translates to:
  /// **'端末の設定に合わせる'**
  String get languageSystem;

  /// No description provided for @calibrationTitle.
  ///
  /// In ja, this message translates to:
  /// **'判定タイミングの測定'**
  String get calibrationTitle;

  /// No description provided for @calibrationBody.
  ///
  /// In ja, this message translates to:
  /// **'縮んでくる輪が、中央の輪に重なる瞬間にタップしてください({count}回)'**
  String calibrationBody(String count);

  /// No description provided for @calibrationResult.
  ///
  /// In ja, this message translates to:
  /// **'測定結果: {ms}ms'**
  String calibrationResult(String ms);

  /// No description provided for @calibrationApply.
  ///
  /// In ja, this message translates to:
  /// **'この値を使う'**
  String get calibrationApply;

  /// No description provided for @calibrationRetry.
  ///
  /// In ja, this message translates to:
  /// **'測り直す'**
  String get calibrationRetry;

  /// No description provided for @calibrationStart.
  ///
  /// In ja, this message translates to:
  /// **'スタート'**
  String get calibrationStart;

  /// No description provided for @calibrationFailed.
  ///
  /// In ja, this message translates to:
  /// **'うまく測れませんでした(輪に合ったタップ: {hits}回。{min}回以上必要です)。縮んでくる輪が、中央の輪に重なる瞬間にタップしてください'**
  String calibrationFailed(String hits, String min);

  /// No description provided for @rankingUnavailable.
  ///
  /// In ja, this message translates to:
  /// **'ランキングは現在利用できません'**
  String get rankingUnavailable;

  /// No description provided for @introKeystone.
  ///
  /// In ja, this message translates to:
  /// **'NEW: 要石 — 壊すと、支えていたブロックが崩れ落ちる'**
  String get introKeystone;

  /// No description provided for @introTurret.
  ///
  /// In ja, this message translates to:
  /// **'NEW: 砲台 — 弾をパリィで撃ち返せ'**
  String get introTurret;

  /// No description provided for @introExplosive.
  ///
  /// In ja, this message translates to:
  /// **'NEW: 爆薬 — 周りを巻き込んで誘爆する。破片も撃ち返せる'**
  String get introExplosive;

  /// No description provided for @introReflector.
  ///
  /// In ja, this message translates to:
  /// **'NEW: 反射板 — 当たるとボールの向きが変わる'**
  String get introReflector;

  /// No description provided for @introMagnet.
  ///
  /// In ja, this message translates to:
  /// **'NEW: 磁石 — 近くのボールを引き寄せる'**
  String get introMagnet;

  /// No description provided for @introSplitter.
  ///
  /// In ja, this message translates to:
  /// **'NEW: 分裂 — 壊すと小さなブロックが飛び散る'**
  String get introSplitter;

  /// No description provided for @introMirror.
  ///
  /// In ja, this message translates to:
  /// **'NEW: 鏡 — 撃ち返した弾をさらに跳ね返す。貫通弾でしか壊れない'**
  String get introMirror;

  /// No description provided for @introResonance.
  ///
  /// In ja, this message translates to:
  /// **'NEW: 共鳴ブロック — ボールは効かない。撃ち返した弾で壊れる'**
  String get introResonance;

  /// No description provided for @introFuse.
  ///
  /// In ja, this message translates to:
  /// **'導火線ブロックは、壊すと隣の導火線ブロックへ火が走る'**
  String get introFuse;

  /// No description provided for @introAmp.
  ///
  /// In ja, this message translates to:
  /// **'撃ち返しで壊すと 4 秒間 × 2'**
  String get introAmp;

  /// No description provided for @introBlink.
  ///
  /// In ja, this message translates to:
  /// **'明滅ブロック: 消えている間は素通り。撃ち返した弾なら壊せる'**
  String get introBlink;

  /// No description provided for @introWall.
  ///
  /// In ja, this message translates to:
  /// **'NEW: 壊せない壁 — 全消しには数えない。FEVER TIME 中だけ壊せる'**
  String get introWall;

  /// No description provided for @introSpread.
  ///
  /// In ja, this message translates to:
  /// **'NEW: 拡散砲台 — 扇状の弾。まとめてパリィで撃ち返せ'**
  String get introSpread;

  /// No description provided for @introGatling.
  ///
  /// In ja, this message translates to:
  /// **'NEW: 連射砲台 — 追いかけてくる連射。リズムよくパリィ'**
  String get introGatling;

  /// No description provided for @introRing.
  ///
  /// In ja, this message translates to:
  /// **'NEW: 全方位砲台 — 輪の弾の隙間をくぐれ'**
  String get introRing;

  /// No description provided for @introSpiral.
  ///
  /// In ja, this message translates to:
  /// **'NEW: 回転砲台 — 渦巻く弾幕。休む間に攻めろ'**
  String get introSpiral;

  /// No description provided for @introSniper.
  ///
  /// In ja, this message translates to:
  /// **'NEW: 狙撃砲台 — 照準線が固まったら速い弾が来る'**
  String get introSniper;

  /// No description provided for @introLoop.
  ///
  /// In ja, this message translates to:
  /// **'{loop}周目 — スピードアップ'**
  String introLoop(String loop);

  /// No description provided for @introParry.
  ///
  /// In ja, this message translates to:
  /// **'ボールが当たる瞬間にタップしてパリィ'**
  String get introParry;

  /// No description provided for @introParryButton.
  ///
  /// In ja, this message translates to:
  /// **'ボールが当たる瞬間に PARRY を押してパリィ'**
  String get introParryButton;

  /// No description provided for @introPierce.
  ///
  /// In ja, this message translates to:
  /// **'PERFECT でパリィすると貫通弾。まとめて撃ち抜け'**
  String get introPierce;

  /// No description provided for @introFeverTime.
  ///
  /// In ja, this message translates to:
  /// **'PERFECT を重ねてコンボを貯めると FEVER TIME。全弾貫通で一気に崩せ'**
  String get introFeverTime;

  /// No description provided for @introSurvive.
  ///
  /// In ja, this message translates to:
  /// **'ブロックをデッドラインまで下ろさずに耐え抜け'**
  String get introSurvive;

  /// No description provided for @introBeginnerGuard.
  ///
  /// In ja, this message translates to:
  /// **'はじめの{n}回は防壁つき・1回だけボールを跳ね返します'**
  String introBeginnerGuard(int n);

  /// No description provided for @introItem.
  ///
  /// In ja, this message translates to:
  /// **'NEW: アイテム — 落ちてくるカプセルをパドルで取れ。パリィで取ると効果が強くなる'**
  String get introItem;

  /// No description provided for @introScore.
  ///
  /// In ja, this message translates to:
  /// **'スコア {value} に到達すればクリア'**
  String introScore(String value);

  /// No description provided for @bannerBoss.
  ///
  /// In ja, this message translates to:
  /// **'赤い弾をパリィで撃ち返し、貫通弾でコアを狙え'**
  String get bannerBoss;

  /// No description provided for @bannerFeverTime.
  ///
  /// In ja, this message translates to:
  /// **'全弾貫通 ×16 — PERFECT で分身弾'**
  String get bannerFeverTime;

  /// No description provided for @bannerPhase2.
  ///
  /// In ja, this message translates to:
  /// **'鏡のシールド展開 — ロックオンレーザーに注意'**
  String get bannerPhase2;

  /// No description provided for @bannerPhase3.
  ///
  /// In ja, this message translates to:
  /// **'要塞が変形 — 弾幕に備えろ'**
  String get bannerPhase3;

  /// No description provided for @bannerTimeOver.
  ///
  /// In ja, this message translates to:
  /// **'要塞が急降下してくる'**
  String get bannerTimeOver;

  /// No description provided for @endingSub.
  ///
  /// In ja, this message translates to:
  /// **'次の周回へ — さらに加速する'**
  String get endingSub;

  /// No description provided for @difficulty.
  ///
  /// In ja, this message translates to:
  /// **'難易度'**
  String get difficulty;

  /// No description provided for @endlessDifficulty.
  ///
  /// In ja, this message translates to:
  /// **'エンドレスの難易度'**
  String get endlessDifficulty;

  /// No description provided for @difficultyEasy.
  ///
  /// In ja, this message translates to:
  /// **'弾が少なく遅い。パリィの判定が広く、ボス戦の時間も長い'**
  String get difficultyEasy;

  /// No description provided for @difficultyNormal.
  ///
  /// In ja, this message translates to:
  /// **'標準の難しさ'**
  String get difficultyNormal;

  /// No description provided for @difficultyHard.
  ///
  /// In ja, this message translates to:
  /// **'弾幕モード。弾が増え、壊したブロックが撃ち返してくる'**
  String get difficultyHard;

  /// No description provided for @startupErrorTitle.
  ///
  /// In ja, this message translates to:
  /// **'起動できませんでした'**
  String get startupErrorTitle;

  /// No description provided for @startupErrorBody.
  ///
  /// In ja, this message translates to:
  /// **'ゲームのデータを読み込めませんでした。アプリを終了して、もう一度起動してください。直らないときは、アプリを最新版に更新してください。'**
  String get startupErrorBody;

  /// No description provided for @chapterPrev.
  ///
  /// In ja, this message translates to:
  /// **'前の章'**
  String get chapterPrev;

  /// No description provided for @chapterNext.
  ///
  /// In ja, this message translates to:
  /// **'次の章'**
  String get chapterNext;

  /// No description provided for @stepDown.
  ///
  /// In ja, this message translates to:
  /// **'下げる'**
  String get stepDown;

  /// No description provided for @stepUp.
  ///
  /// In ja, this message translates to:
  /// **'上げる'**
  String get stepUp;

  /// No description provided for @open.
  ///
  /// In ja, this message translates to:
  /// **'開く'**
  String get open;

  /// No description provided for @pauseGame.
  ///
  /// In ja, this message translates to:
  /// **'一時停止する'**
  String get pauseGame;

  /// No description provided for @stageTileCleared.
  ///
  /// In ja, this message translates to:
  /// **'{id} {title}、クリア済み、星 {got} / {total}'**
  String stageTileCleared(String id, String title, String got, String total);

  /// No description provided for @stageTileNotCleared.
  ///
  /// In ja, this message translates to:
  /// **'{id} {title}、未クリア、星 {got} / {total}'**
  String stageTileNotCleared(String id, String title, String got, String total);

  /// No description provided for @stageTileLocked.
  ///
  /// In ja, this message translates to:
  /// **'{id}、未解放'**
  String stageTileLocked(String id);

  /// No description provided for @dailyFirst.
  ///
  /// In ja, this message translates to:
  /// **'今日の記録として残しました・{n}日連続プレイ中'**
  String dailyFirst(int n);

  /// No description provided for @dailyUpdated.
  ///
  /// In ja, this message translates to:
  /// **'今日の記録を更新しました・{n}日連続プレイ中'**
  String dailyUpdated(int n);

  /// No description provided for @bossRushName.
  ///
  /// In ja, this message translates to:
  /// **'ボスラッシュ'**
  String get bossRushName;

  /// No description provided for @bossRushDesc.
  ///
  /// In ja, this message translates to:
  /// **'ボス 3 体を続けて倒す。ミスしたら終わり'**
  String get bossRushDesc;

  /// No description provided for @bossRushClear.
  ///
  /// In ja, this message translates to:
  /// **'ボスラッシュ クリア'**
  String get bossRushClear;

  /// No description provided for @bossRushBosses.
  ///
  /// In ja, this message translates to:
  /// **'倒したボス'**
  String get bossRushBosses;

  /// No description provided for @bossDrillDesc.
  ///
  /// In ja, this message translates to:
  /// **'ボスを 1 体選んで挑む'**
  String get bossDrillDesc;

  /// No description provided for @bossDrillClear.
  ///
  /// In ja, this message translates to:
  /// **'BOSS DRILL CLEAR'**
  String get bossDrillClear;

  /// No description provided for @bossDrillBest.
  ///
  /// In ja, this message translates to:
  /// **'最短'**
  String get bossDrillBest;

  /// No description provided for @sprintDesc.
  ///
  /// In ja, this message translates to:
  /// **'90 秒で稼ぐ。クリアで +5 秒、ミスで -5 秒'**
  String get sprintDesc;

  /// No description provided for @sprintTimeUp.
  ///
  /// In ja, this message translates to:
  /// **'タイムアップ'**
  String get sprintTimeUp;

  /// No description provided for @sprintRounds.
  ///
  /// In ja, this message translates to:
  /// **'ROUNDS'**
  String get sprintRounds;

  /// No description provided for @sprintBest.
  ///
  /// In ja, this message translates to:
  /// **'BEST'**
  String get sprintBest;

  /// No description provided for @dailyKept.
  ///
  /// In ja, this message translates to:
  /// **'今日の記録は更新ならず・{n}日連続プレイ中'**
  String dailyKept(int n);

  /// No description provided for @resultLevelSemantics.
  ///
  /// In ja, this message translates to:
  /// **'XP が {xp} 入り、レベル {level}'**
  String resultLevelSemantics(int level, int xp);

  /// No description provided for @titleLevelSemantics.
  ///
  /// In ja, this message translates to:
  /// **'プレイヤーレベル {level}'**
  String titleLevelSemantics(int level);

  /// No description provided for @settingsPaddleColor.
  ///
  /// In ja, this message translates to:
  /// **'パドルの色'**
  String get settingsPaddleColor;

  /// No description provided for @settingsTrailColor.
  ///
  /// In ja, this message translates to:
  /// **'ボールの軌跡の色'**
  String get settingsTrailColor;

  /// No description provided for @cosmeticLocked.
  ///
  /// In ja, this message translates to:
  /// **'LV {level} で解放'**
  String cosmeticLocked(int level);

  /// No description provided for @cosmeticNewPaddle.
  ///
  /// In ja, this message translates to:
  /// **'NEW: パドルの色 {name}'**
  String cosmeticNewPaddle(String name);

  /// No description provided for @cosmeticNewTrail.
  ///
  /// In ja, this message translates to:
  /// **'NEW: ボールの軌跡の色 {name}'**
  String cosmeticNewTrail(String name);

  /// No description provided for @cosmeticNewMore.
  ///
  /// In ja, this message translates to:
  /// **'ほか {n}'**
  String cosmeticNewMore(int n);

  /// No description provided for @questPlays.
  ///
  /// In ja, this message translates to:
  /// **'合計 {n} 回遊ぶ'**
  String questPlays(String n);

  /// No description provided for @questDaily.
  ///
  /// In ja, this message translates to:
  /// **'DAILY を 1 回遊ぶ'**
  String get questDaily;

  /// No description provided for @questPerfect.
  ///
  /// In ja, this message translates to:
  /// **'PERFECT 以上のパリィを合計 {n} 回'**
  String questPerfect(String n);

  /// No description provided for @questJust.
  ///
  /// In ja, this message translates to:
  /// **'JUST を合計 {n} 回'**
  String questJust(String n);

  /// No description provided for @questFever.
  ///
  /// In ja, this message translates to:
  /// **'FEVER TIME に合計 {n} 回入る'**
  String questFever(String n);

  /// No description provided for @questRound.
  ///
  /// In ja, this message translates to:
  /// **'エンドレス 1 回でラウンド {n} に届く'**
  String questRound(String n);

  /// No description provided for @questStage.
  ///
  /// In ja, this message translates to:
  /// **'ステージを合計 {n} 個クリア'**
  String questStage(String n);

  /// No description provided for @questReturn.
  ///
  /// In ja, this message translates to:
  /// **'撃ち返した弾でブロックを合計 {n} 個壊す'**
  String questReturn(String n);

  /// No description provided for @questScore.
  ///
  /// In ja, this message translates to:
  /// **'エンドレス 1 回で {n} 点を取る'**
  String questScore(String n);

  /// No description provided for @questAllBonus.
  ///
  /// In ja, this message translates to:
  /// **'3 つ全部で +{xp} XP'**
  String questAllBonus(int xp);

  /// No description provided for @questDone.
  ///
  /// In ja, this message translates to:
  /// **'達成'**
  String get questDone;

  /// No description provided for @questMore.
  ///
  /// In ja, this message translates to:
  /// **'ほか {n}'**
  String questMore(String n);

  /// No description provided for @questTagSemantics.
  ///
  /// In ja, this message translates to:
  /// **'今日のお題、{done} / {total} 達成'**
  String questTagSemantics(int done, int total);

  /// No description provided for @titlesCount.
  ///
  /// In ja, this message translates to:
  /// **'{earned}/{total}'**
  String titlesCount(int earned, int total);

  /// No description provided for @titleFirstStepName.
  ///
  /// In ja, this message translates to:
  /// **'はじめの一歩'**
  String get titleFirstStepName;

  /// No description provided for @titleFirstStepDesc.
  ///
  /// In ja, this message translates to:
  /// **'ステージを 1 つクリアする'**
  String get titleFirstStepDesc;

  /// No description provided for @titleStarCollectorName.
  ///
  /// In ja, this message translates to:
  /// **'星あつめ'**
  String get titleStarCollectorName;

  /// No description provided for @titleStarCollectorDesc.
  ///
  /// In ja, this message translates to:
  /// **'ステージの星を合計 30 個とる'**
  String get titleStarCollectorDesc;

  /// No description provided for @titleRound10Name.
  ///
  /// In ja, this message translates to:
  /// **'10 ラウンドへ'**
  String get titleRound10Name;

  /// No description provided for @titleRound10Desc.
  ///
  /// In ja, this message translates to:
  /// **'エンドレスで 10 ラウンドに届く'**
  String get titleRound10Desc;

  /// No description provided for @titleChainMasterName.
  ///
  /// In ja, this message translates to:
  /// **'連鎖の達人'**
  String get titleChainMasterName;

  /// No description provided for @titleChainMasterDesc.
  ///
  /// In ja, this message translates to:
  /// **'誘爆を 5 連鎖以上つなげる'**
  String get titleChainMasterDesc;

  /// No description provided for @titleCollapseKingName.
  ///
  /// In ja, this message translates to:
  /// **'崩落の王'**
  String get titleCollapseKingName;

  /// No description provided for @titleCollapseKingDesc.
  ///
  /// In ja, this message translates to:
  /// **'1 度の崩落で 5 個以上崩す'**
  String get titleCollapseKingDesc;

  /// No description provided for @titleRicochetAceName.
  ///
  /// In ja, this message translates to:
  /// **'跳弾の名手'**
  String get titleRicochetAceName;

  /// No description provided for @titleRicochetAceDesc.
  ///
  /// In ja, this message translates to:
  /// **'1 発の跳弾を 5 回以上つなげる'**
  String get titleRicochetAceDesc;

  /// No description provided for @titleBossHunterName.
  ///
  /// In ja, this message translates to:
  /// **'ボスハンター'**
  String get titleBossHunterName;

  /// No description provided for @titleBossHunterDesc.
  ///
  /// In ja, this message translates to:
  /// **'ボスラッシュで 3 体を倒す'**
  String get titleBossHunterDesc;

  /// No description provided for @titleMillionName.
  ///
  /// In ja, this message translates to:
  /// **'ミリオン'**
  String get titleMillionName;

  /// No description provided for @titleMillionDesc.
  ///
  /// In ja, this message translates to:
  /// **'エンドレスで 1,000,000 点に届く'**
  String get titleMillionDesc;

  /// No description provided for @menuDex.
  ///
  /// In ja, this message translates to:
  /// **'ブロック図鑑'**
  String get menuDex;

  /// No description provided for @dexUnknown.
  ///
  /// In ja, this message translates to:
  /// **'???'**
  String get dexUnknown;

  /// No description provided for @dexDefeated.
  ///
  /// In ja, this message translates to:
  /// **'撃破'**
  String get dexDefeated;

  /// No description provided for @dexNew.
  ///
  /// In ja, this message translates to:
  /// **'NEW'**
  String get dexNew;

  /// No description provided for @dexCount.
  ///
  /// In ja, this message translates to:
  /// **'見つけた {found}/{total} ・ 撃破 {defeated}/{total}'**
  String dexCount(int found, int defeated, int total);

  /// No description provided for @dexNameNormal.
  ///
  /// In ja, this message translates to:
  /// **'通常'**
  String get dexNameNormal;

  /// No description provided for @dexDescNormal.
  ///
  /// In ja, this message translates to:
  /// **'壊すと点になる、ふつうのブロック'**
  String get dexDescNormal;

  /// No description provided for @dexNameTurret.
  ///
  /// In ja, this message translates to:
  /// **'砲台'**
  String get dexNameTurret;

  /// No description provided for @dexDescTurret.
  ///
  /// In ja, this message translates to:
  /// **'パリィで撃ち返すと稼げる'**
  String get dexDescTurret;

  /// No description provided for @dexNameSpread.
  ///
  /// In ja, this message translates to:
  /// **'拡散砲台'**
  String get dexNameSpread;

  /// No description provided for @dexDescSpread.
  ///
  /// In ja, this message translates to:
  /// **'扇状の弾をまとめてパリィで撃ち返せ'**
  String get dexDescSpread;

  /// No description provided for @dexNameGatling.
  ///
  /// In ja, this message translates to:
  /// **'連射砲台'**
  String get dexNameGatling;

  /// No description provided for @dexDescGatling.
  ///
  /// In ja, this message translates to:
  /// **'追いかけてくる連射。リズムよくパリィ'**
  String get dexDescGatling;

  /// No description provided for @dexNameRing.
  ///
  /// In ja, this message translates to:
  /// **'全方位砲台'**
  String get dexNameRing;

  /// No description provided for @dexDescRing.
  ///
  /// In ja, this message translates to:
  /// **'輪の弾の隙間をくぐれ'**
  String get dexDescRing;

  /// No description provided for @dexNameSpiral.
  ///
  /// In ja, this message translates to:
  /// **'回転砲台'**
  String get dexNameSpiral;

  /// No description provided for @dexDescSpiral.
  ///
  /// In ja, this message translates to:
  /// **'渦巻く弾幕。休む間に攻めろ'**
  String get dexDescSpiral;

  /// No description provided for @dexNameSniper.
  ///
  /// In ja, this message translates to:
  /// **'狙撃砲台'**
  String get dexNameSniper;

  /// No description provided for @dexDescSniper.
  ///
  /// In ja, this message translates to:
  /// **'照準線が固まったら速い弾が来る'**
  String get dexDescSniper;

  /// No description provided for @dexNameReflector.
  ///
  /// In ja, this message translates to:
  /// **'反射板'**
  String get dexNameReflector;

  /// No description provided for @dexDescReflector.
  ///
  /// In ja, this message translates to:
  /// **'当たるとボールの向きが変わる'**
  String get dexDescReflector;

  /// No description provided for @dexNameMagnet.
  ///
  /// In ja, this message translates to:
  /// **'磁石'**
  String get dexNameMagnet;

  /// No description provided for @dexDescMagnet.
  ///
  /// In ja, this message translates to:
  /// **'近くのボールを引き寄せる'**
  String get dexDescMagnet;

  /// No description provided for @dexNameSplitter.
  ///
  /// In ja, this message translates to:
  /// **'分裂'**
  String get dexNameSplitter;

  /// No description provided for @dexDescSplitter.
  ///
  /// In ja, this message translates to:
  /// **'壊すと小さなブロックが飛び散る'**
  String get dexDescSplitter;

  /// No description provided for @dexNameMirror.
  ///
  /// In ja, this message translates to:
  /// **'鏡面'**
  String get dexNameMirror;

  /// No description provided for @dexDescMirror.
  ///
  /// In ja, this message translates to:
  /// **'撃ち返した弾を跳ね返す。貫通弾で壊れる'**
  String get dexDescMirror;

  /// No description provided for @dexNameKeystone.
  ///
  /// In ja, this message translates to:
  /// **'要石'**
  String get dexNameKeystone;

  /// No description provided for @dexDescKeystone.
  ///
  /// In ja, this message translates to:
  /// **'壊すと支えていたブロックが崩れ落ちる'**
  String get dexDescKeystone;

  /// No description provided for @dexNameExplosive.
  ///
  /// In ja, this message translates to:
  /// **'爆薬'**
  String get dexNameExplosive;

  /// No description provided for @dexDescExplosive.
  ///
  /// In ja, this message translates to:
  /// **'周りを巻き込んで誘爆する'**
  String get dexDescExplosive;

  /// No description provided for @dexNameResonance.
  ///
  /// In ja, this message translates to:
  /// **'共鳴ブロック'**
  String get dexNameResonance;

  /// No description provided for @dexDescResonance.
  ///
  /// In ja, this message translates to:
  /// **'ボールは効かない。撃ち返した弾で壊れる'**
  String get dexDescResonance;

  /// No description provided for @dexNameBlink.
  ///
  /// In ja, this message translates to:
  /// **'明滅ブロック'**
  String get dexNameBlink;

  /// No description provided for @dexDescBlink.
  ///
  /// In ja, this message translates to:
  /// **'2 秒ごとに消える。消えている間は素通り。撃ち返した弾なら壊せる'**
  String get dexDescBlink;

  /// No description provided for @dexNameAmp.
  ///
  /// In ja, this message translates to:
  /// **'増幅ブロック'**
  String get dexNameAmp;

  /// No description provided for @dexDescAmp.
  ///
  /// In ja, this message translates to:
  /// **'撃ち返した弾で壊すと、4 秒間、ブロックの基本点が 2 倍になる'**
  String get dexDescAmp;

  /// No description provided for @dexNameFuse.
  ///
  /// In ja, this message translates to:
  /// **'導火線ブロック'**
  String get dexNameFuse;

  /// No description provided for @dexDescFuse.
  ///
  /// In ja, this message translates to:
  /// **'壊すと、隣の導火線ブロックへ火が走り、つながった順に壊れていく'**
  String get dexDescFuse;

  /// No description provided for @dexNameWall.
  ///
  /// In ja, this message translates to:
  /// **'破壊不可'**
  String get dexNameWall;

  /// No description provided for @dexDescWall.
  ///
  /// In ja, this message translates to:
  /// **'壊せない。FEVER TIME 中だけ壊せる'**
  String get dexDescWall;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ja'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ja':
      return AppLocalizationsJa();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
