// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get menuStages => 'STAGES';

  @override
  String get menuHowToPlay => 'HOW TO PLAY';

  @override
  String get menuSettings => 'SETTINGS';

  @override
  String get menuHistory => 'HISTORY';

  @override
  String get historyEmpty =>
      'No plays yet. Your results appear here after each game';

  @override
  String get historyCleared => 'CLEAR';

  @override
  String get historyFailed => 'FAILED';

  @override
  String get back => 'BACK';

  @override
  String get helpMoveTitle => 'MOVE';

  @override
  String get helpMoveZones =>
      'Drag on the left half of the screen to move the paddle';

  @override
  String get helpMoveRail => 'Drag the rail on the left to move the paddle';

  @override
  String get helpParryTitle => 'LAUNCH / PARRY';

  @override
  String get helpParryZones =>
      'Tap the right half to launch the ball\nTap just as the ball or an enemy shot hits the paddle to knock it back hard (parry)';

  @override
  String get helpParryRail =>
      'Press PARRY to launch the ball\nPress it just as the ball or an enemy shot hits the paddle to knock it back hard (parry)';

  @override
  String get helpTimingTitle => 'TIMING';

  @override
  String get helpTimingBody =>
      'The closer to the moment of impact, the stronger the hit\nPERFECT: the ball pierces through blocks\nJUST (even closer): its next hit sends out a burst that breaks nearby blocks';

  @override
  String get helpChainTitle => 'CHAIN';

  @override
  String get helpChainBody =>
      'White blocks (keystones) hold up the blocks attached to them. Break one and the whole cluster falls\nOrange striped blocks (explosives) blow up their surroundings, setting off nearby explosives in turn\nKeep parrying in a row and the parry sound climbs higher';

  @override
  String get helpComboTitle => 'COMBO / FEVER TIME';

  @override
  String get helpComboBody =>
      'Land parries and return enemy shots to fill the COMBO meter at the top. Each stage raises your score multiplier (×1 → ×2 → ×4 → ×8) and the ball\'s speed\nFill the meter for FEVER TIME: for a while the ball pierces blocks and the multiplier is ×16\nGetting hit by an enemy shot lowers COMBO';

  @override
  String get helpGrazeTitle => 'GRAZE / RICOCHET';

  @override
  String get helpGrazeBody =>
      'GRAZE: dodge an enemy shot by a hair, without letting it hit the paddle. It raises COMBO\nRICOCHET: break 8 or more blocks before the ball returns to the paddle. The more you break, the higher the score';

  @override
  String get helpItemTitle => 'ITEM';

  @override
  String get helpItemBody =>
      'Breaking blocks sometimes drops a capsule. Catch it with the paddle\nCatch it with a parry for a stronger effect (its name gets a +)\nW: wider paddle  M: extra balls  S: shots on every parry\nB: shockwave on the next hit  G: barrier below  C: slower ball';

  @override
  String get helpOverTitle => 'GAME OVER';

  @override
  String get helpOverBody =>
      'The run ends if the ball falls off the bottom\nIt also ends if the blocks reach the red dotted dead line';

  @override
  String get helpPauseTitle => 'PAUSE';

  @override
  String get helpPauseBody => 'Tap Ⅱ at the top right to pause';

  @override
  String get helpKeysMove => 'Keyboard: ←→ or A / D to move';

  @override
  String get helpKeysParry => 'Keyboard: Space or Enter to launch / parry';

  @override
  String get helpKeysPause => 'Keyboard: Esc or P to pause';

  @override
  String get helpPrev => 'PREV';

  @override
  String get helpNext => 'NEXT';

  @override
  String get bestScoreClearOnly => 'CLEAR ONLY';

  @override
  String get resultCauseBall => 'The ball was dropped';

  @override
  String get resultCauseBreached => 'The blocks reached the bottom';

  @override
  String get resultCauseTime => 'Out of time';

  @override
  String resultCauseDetail(String sec, String tier) {
    return '${sec}s after the last parry, ball at stage $tier';
  }

  @override
  String resultCauseDetailFever(String sec) {
    return '${sec}s after the last parry, during FEVER TIME';
  }

  @override
  String get resultCauseNoParry => 'Without a single parry';

  @override
  String get resultGapTitle => 'SO CLOSE';

  @override
  String resultGapAnnihilate(String n) {
    return 'Blocks left to clear: $n';
  }

  @override
  String resultGapScore(String n) {
    return '$n to the target score';
  }

  @override
  String resultGapSurvive(String n) {
    return '${n}s left to survive';
  }

  @override
  String resultGapBoss(String n) {
    return 'Boss HP left: $n';
  }

  @override
  String resultNearBest(String n) {
    return '$n pts to your best score';
  }

  @override
  String resultNearToday(String n) {
    return '$n pts to today\'s record';
  }

  @override
  String resultNearRankRounds(String rank, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n more rounds',
      one: '1 more round',
    );
    return '$_temp0 to rank $rank';
  }

  @override
  String resultNearRankScore(String rank, String score) {
    return '$score more pts to rank $rank';
  }

  @override
  String resultNearRankBoth(String rank, int n, String score) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n more rounds',
      one: '1 more round',
    );
    return '$_temp0 and $score more pts to rank $rank';
  }

  @override
  String unlockBy(String stage) {
    return 'Clear $stage to unlock';
  }

  @override
  String get starClear => 'Clear';

  @override
  String get starNoHit => 'Clear without getting hit';

  @override
  String starTime(String seconds) {
    return 'Clear within ${seconds}s';
  }

  @override
  String starScore(String value) {
    return 'Score $value+';
  }

  @override
  String starJust(String value) {
    return '$value× JUST';
  }

  @override
  String starPerfect(String value) {
    return '$value× PERFECT or better';
  }

  @override
  String starCollapse(String value) {
    return 'COLLAPSE ×$value+';
  }

  @override
  String starChainBlast(String value) {
    return 'CHAIN BLAST ×$value+';
  }

  @override
  String starReturnKills(String value) {
    return 'Destroy $value blocks with returned shots';
  }

  @override
  String starGraze(String value) {
    return '$value× GRAZE';
  }

  @override
  String starRicochet(String value) {
    return 'RICOCHET ×$value+';
  }

  @override
  String get clearAnnihilate => 'GOAL: CLEAR ALL BLOCKS';

  @override
  String clearScore(String value) {
    return 'GOAL: SCORE $value';
  }

  @override
  String clearSurvive(String seconds) {
    return 'GOAL: SURVIVE ${seconds}s';
  }

  @override
  String get clearBoss => 'GOAL: DESTROY ALL CORES';

  @override
  String get settingsTabControls => 'CONTROLS';

  @override
  String get settingsTabSound => 'SOUND';

  @override
  String get settingsTabDisplay => 'DISPLAY';

  @override
  String get settingsTabOther => 'OTHER';

  @override
  String get settingsControls => 'Controls';

  @override
  String get controlsZones => 'Screen halves';

  @override
  String get controlsRailH => 'Rail (horizontal)';

  @override
  String get controlsRailV => 'Rail (vertical)';

  @override
  String get settingsSensitivity => 'Move sensitivity';

  @override
  String get settingsTiming => 'Timing offset';

  @override
  String get settingsTimingHelp =>
      'Input is treated as this much earlier, to cancel display and touch latency';

  @override
  String get calibrate => 'Calibrate';

  @override
  String get settingsBgm => 'Music volume';

  @override
  String get settingsSfx => 'Sound effects volume';

  @override
  String get settingsHaptics => 'Haptics';

  @override
  String get settingsQuality => 'Graphics';

  @override
  String get qualityHigh => 'High';

  @override
  String get qualityLow => 'Low (battery saver)';

  @override
  String get settingsReduceEffects => 'Reduce effects';

  @override
  String get settingsReduceEffectsHelp =>
      'Tones down flashes, blinking, screen shake and menu animations';

  @override
  String get settingsShowTiming => 'Show timing';

  @override
  String get settingsParryMarker => 'Parry marker';

  @override
  String get settingsParryMarkerHelp =>
      'Shows where the ball will reach the paddle line.';

  @override
  String get settingsShowTimingHelp =>
      'Shows EARLY / LATE and how many ms you were off under each parry';

  @override
  String get practiceHelp =>
      'A dropped ball comes back after 1 second. Practice plays are not recorded';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsAdPrivacy => 'Ad privacy settings';

  @override
  String get settingsDebugMode => 'Debug mode';

  @override
  String get settingsDebugModeHelp =>
      'All stages are playable. Results are not recorded or ranked';

  @override
  String get debugModeOn => 'Debug mode ON';

  @override
  String get debugModeOff => 'Debug mode OFF';

  @override
  String get languageSystem => 'System';

  @override
  String get calibrationTitle => 'TIMING CALIBRATION';

  @override
  String calibrationBody(String count) {
    return 'Tap the moment the shrinking ring meets the center ring ($count times)';
  }

  @override
  String calibrationResult(String ms) {
    return 'Result: ${ms}ms';
  }

  @override
  String get calibrationApply => 'Use this value';

  @override
  String get calibrationRetry => 'Try again';

  @override
  String get calibrationStart => 'Start';

  @override
  String calibrationFailed(String hits, String min) {
    return 'Couldn\'t measure ($hits taps on the beat; at least $min needed). Tap the moment the shrinking ring meets the center ring';
  }

  @override
  String get rankingUnavailable => 'Leaderboards are not available';

  @override
  String get introKeystone => 'NEW: KEYSTONE — BREAK IT TO COLLAPSE BLOCKS';

  @override
  String get introTurret => 'NEW: TURRET — PARRY ITS BULLETS';

  @override
  String get introExplosive =>
      'NEW: EXPLOSIVE — CHAIN BLASTS; PARRY THE DEBRIS';

  @override
  String get introReflector => 'NEW: REFLECTOR — CHANGES BALL TRAJECTORY';

  @override
  String get introMagnet => 'NEW: MAGNET — ATTRACTS THE BALL';

  @override
  String get introSplitter => 'NEW: SPLITTER — SCATTERS SMALL BLOCKS';

  @override
  String get introMirror =>
      'NEW: MIRROR — REFLECTS RETURNED BULLETS. ONLY PIERCE BREAKS IT';

  @override
  String get introResonance =>
      'NEW: RESONANCE BLOCK — BALLS BOUNCE OFF. ONLY RETURNED SHOTS BREAK IT';

  @override
  String get introFuse =>
      'Fuse blocks pass fire to neighbouring fuse blocks when destroyed.';

  @override
  String get introAmp => 'Break it with a returned shot: x2 for 4 s';

  @override
  String get introBlink =>
      'Blink Block: passes through while faded. Parried shots still break it';

  @override
  String get introWall =>
      'NEW: WALL — UNBREAKABLE, NOT NEEDED TO CLEAR. FEVER TIME BREAKS IT';

  @override
  String get introSpread => 'NEW: SPREAD TURRET — PARRY THE WHOLE FAN AT ONCE';

  @override
  String get introGatling => 'NEW: GATLING — A TRACKING BURST; PARRY IN RHYTHM';

  @override
  String get introRing => 'NEW: RING TURRET — SLIP THROUGH THE GAPS';

  @override
  String get introSpiral => 'NEW: SPIRAL TURRET — ATTACK WHILE IT RESTS';

  @override
  String get introSniper =>
      'NEW: SNIPER — WHEN THE SIGHT LOCKS, A FAST SHOT FOLLOWS';

  @override
  String introLoop(String loop) {
    return 'LOOP $loop — SPEED UP';
  }

  @override
  String get introParry => 'TAP AS THE BALL HITS TO PARRY';

  @override
  String get introParryButton => 'PRESS PARRY AS THE BALL HITS';

  @override
  String get introPierce => 'A PERFECT PARRY MAKES A PIERCING SHOT';

  @override
  String get introFeverTime =>
      'CHAIN PERFECTS TO FILL COMBO — FEVER TIME PIERCES EVERYTHING';

  @override
  String get introSurvive => 'HOLD THE BLOCKS ABOVE THE DEAD LINE';

  @override
  String introBeginnerGuard(int n) {
    return 'FIRST $n RUNS HAVE A BARRIER AT THE BOTTOM. IT BOUNCES THE BALL BACK ONCE';
  }

  @override
  String get introItem =>
      'NEW: ITEMS — CATCH FALLING CAPSULES WITH THE PADDLE. PARRY THEM FOR A STRONGER EFFECT';

  @override
  String introScore(String value) {
    return 'REACH SCORE $value';
  }

  @override
  String get bannerBoss =>
      'HIT CORES WITH PARRIED RED BULLETS AND PIERCING SHOTS';

  @override
  String get bannerFeverTime => 'FULL PIERCE ×16 — PERFECT SPAWNS PHANTOMS';

  @override
  String get bannerPhase2 => 'MIRROR SHIELDS — LOCK-ON LASERS';

  @override
  String get bannerPhase3 => 'FORTRESS EXPANDS — BULLET STORM';

  @override
  String get bannerTimeOver => 'FORTRESS DIVING';

  @override
  String get endingSub => 'NEXT LOOP — SPEED KEEPS RISING';

  @override
  String get difficulty => 'Difficulty';

  @override
  String get endlessDifficulty => 'Endless difficulty';

  @override
  String get difficultyEasy =>
      'Fewer, slower bullets. Wider parry timing and more time for bosses';

  @override
  String get difficultyNormal => 'Standard difficulty';

  @override
  String get difficultyHard =>
      'Bullet hell. More bullets, and broken blocks shoot back';

  @override
  String get startupErrorTitle => 'Couldn\'t start';

  @override
  String get startupErrorBody =>
      'The game data could not be loaded. Please close the app and open it again. If this keeps happening, update the app to the latest version.';

  @override
  String get chapterPrev => 'Previous chapter';

  @override
  String get chapterNext => 'Next chapter';

  @override
  String get stepDown => 'Decrease';

  @override
  String get stepUp => 'Increase';

  @override
  String get open => 'Open';

  @override
  String get pauseGame => 'Pause';

  @override
  String stageTileCleared(String id, String title, String got, String total) {
    return '$id $title, cleared, $got of $total stars';
  }

  @override
  String stageTileNotCleared(
    String id,
    String title,
    String got,
    String total,
  ) {
    return '$id $title, not cleared, $got of $total stars';
  }

  @override
  String stageTileLocked(String id) {
    return '$id, locked';
  }

  @override
  String dailyFirst(int n) {
    return 'Saved as today\'s record · $n-day streak';
  }

  @override
  String dailyUpdated(int n) {
    return 'New record for today · $n-day streak';
  }

  @override
  String get bossRushName => 'BOSS RUSH';

  @override
  String get bossRushDesc => 'BEAT 3 BOSSES IN A ROW. ONE MISS ENDS IT';

  @override
  String get bossRushClear => 'BOSS RUSH CLEAR';

  @override
  String get bossRushBosses => 'BOSSES';

  @override
  String get bossDrillDesc => 'Pick one boss and take it on';

  @override
  String get bossDrillClear => 'BOSS DRILL CLEAR';

  @override
  String get bossDrillBest => 'BEST TIME';

  @override
  String get sprintDesc => 'EARN IN 90 SECONDS. CLEAR +5S, MISS -5S';

  @override
  String get sprintTimeUp => 'TIME UP';

  @override
  String get sprintRounds => 'ROUNDS';

  @override
  String get sprintBest => 'BEST';

  @override
  String dailyKept(int n) {
    return 'Today\'s record stands · $n-day streak';
  }

  @override
  String resultLevelSemantics(int level, int xp) {
    return 'Gained $xp XP, level $level';
  }

  @override
  String titleLevelSemantics(int level) {
    return 'Player level $level';
  }

  @override
  String get settingsPaddleColor => 'Paddle color';

  @override
  String get settingsTrailColor => 'Ball trail color';

  @override
  String cosmeticLocked(int level) {
    return 'Unlocks at LV $level';
  }

  @override
  String cosmeticNewPaddle(String name) {
    return 'NEW: Paddle color $name';
  }

  @override
  String cosmeticNewTrail(String name) {
    return 'NEW: Trail color $name';
  }

  @override
  String cosmeticNewMore(int n) {
    return '+$n more';
  }

  @override
  String questPlays(String n) {
    return 'Play $n times in total';
  }

  @override
  String get questDaily => 'Play DAILY once';

  @override
  String questPerfect(String n) {
    return 'Land $n PERFECT or better parries in total';
  }

  @override
  String questJust(String n) {
    return 'Land $n JUST parries in total';
  }

  @override
  String questFever(String n) {
    return 'Enter FEVER TIME $n times in total';
  }

  @override
  String questRound(String n) {
    return 'Reach round $n in one ENDLESS run';
  }

  @override
  String questStage(String n) {
    return 'Clear $n stages in total';
  }

  @override
  String questReturn(String n) {
    return 'Destroy $n blocks with returned shots in total';
  }

  @override
  String questScore(String n) {
    return 'Score $n in one ENDLESS run';
  }

  @override
  String questAllBonus(int xp) {
    return 'All 3 done: +$xp XP';
  }

  @override
  String get questDone => 'DONE';

  @override
  String questMore(String n) {
    return '+$n more';
  }

  @override
  String questTagSemantics(int done, int total) {
    return 'Today\'s quests, $done of $total done';
  }

  @override
  String titlesCount(int earned, int total) {
    return '$earned/$total';
  }

  @override
  String get titleFirstStepName => 'FIRST STEP';

  @override
  String get titleFirstStepDesc => 'Clear a stage';

  @override
  String get titleStarCollectorName => 'STAR COLLECTOR';

  @override
  String get titleStarCollectorDesc => 'Earn 30 stars in total';

  @override
  String get titleRound10Name => 'ROUND 10';

  @override
  String get titleRound10Desc => 'Reach round 10 in ENDLESS';

  @override
  String get titleChainMasterName => 'CHAIN MASTER';

  @override
  String get titleChainMasterDesc => 'Set off a chain of 5 or more blasts';

  @override
  String get titleCollapseKingName => 'COLLAPSE KING';

  @override
  String get titleCollapseKingDesc =>
      'Bring down 5 or more blocks in one collapse';

  @override
  String get titleRicochetAceName => 'RICOCHET ACE';

  @override
  String get titleRicochetAceDesc => 'Ricochet 5 or more times in one shot';

  @override
  String get titleBossHunterName => 'BOSS HUNTER';

  @override
  String get titleBossHunterDesc => 'Defeat 3 bosses in BOSS RUSH';

  @override
  String get titleMillionName => 'MILLION';

  @override
  String get titleMillionDesc => 'Score 1,000,000 in ENDLESS';

  @override
  String get menuDex => 'BLOCK DEX';

  @override
  String get dexUnknown => '???';

  @override
  String get dexDefeated => 'BROKEN';

  @override
  String get dexNew => 'NEW';

  @override
  String dexCount(int found, int defeated, int total) {
    return 'FOUND $found/$total ・ BROKEN $defeated/$total';
  }

  @override
  String get dexNameNormal => 'NORMAL';

  @override
  String get dexDescNormal => 'Break it for points';

  @override
  String get dexNameTurret => 'TURRET';

  @override
  String get dexDescTurret => 'Parry its bullets back to score';

  @override
  String get dexNameSpread => 'SPREAD TURRET';

  @override
  String get dexDescSpread => 'Parry the whole fan of bullets at once';

  @override
  String get dexNameGatling => 'GATLING';

  @override
  String get dexDescGatling => 'A tracking burst. Parry in rhythm';

  @override
  String get dexNameRing => 'RING TURRET';

  @override
  String get dexDescRing => 'Slip through the gaps in the ring';

  @override
  String get dexNameSpiral => 'SPIRAL TURRET';

  @override
  String get dexDescSpiral => 'Attack while it rests';

  @override
  String get dexNameSniper => 'SNIPER';

  @override
  String get dexDescSniper => 'When the sight locks, a fast shot follows';

  @override
  String get dexNameReflector => 'REFLECTOR';

  @override
  String get dexDescReflector => 'Changes the ball\'s direction';

  @override
  String get dexNameMagnet => 'MAGNET';

  @override
  String get dexDescMagnet => 'Pulls the ball toward it';

  @override
  String get dexNameSplitter => 'SPLITTER';

  @override
  String get dexDescSplitter => 'Scatters small blocks when broken';

  @override
  String get dexNameMirror => 'MIRROR';

  @override
  String get dexDescMirror => 'Bounces returned bullets. Pierce breaks it';

  @override
  String get dexNameKeystone => 'KEYSTONE';

  @override
  String get dexDescKeystone => 'Break it and what it holds up collapses';

  @override
  String get dexNameExplosive => 'EXPLOSIVE';

  @override
  String get dexDescExplosive => 'Blows up its surroundings';

  @override
  String get dexNameResonance => 'Resonance Block';

  @override
  String get dexDescResonance =>
      'Balls bounce off. Only returned shots break it.';

  @override
  String get dexNameBlink => 'Blink Block';

  @override
  String get dexDescBlink =>
      'Fades every 2 seconds. Passes through while faded. Returned shots still break it.';

  @override
  String get dexNameAmp => 'Amp Block';

  @override
  String get dexDescAmp =>
      'Break it with a returned shot to double the base points of every block for 4 seconds.';

  @override
  String get dexNameFuse => 'Fuse Block';

  @override
  String get dexDescFuse =>
      'When destroyed, fire runs to the fuse blocks next to it, and they break one after another.';

  @override
  String get dexNameWall => 'WALL';

  @override
  String get dexDescWall => 'Unbreakable. Only FEVER TIME breaks it';
}
