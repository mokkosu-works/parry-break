import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/difficulty.dart';
import '../render/cosmetics.dart';

/// 端末に保存する設定 (docs/native-app-spec.md 3.3)。
enum ControlScheme {
  /// 画面の左半分をドラッグして移動、右半分をタップしてパリィ。
  zones,

  /// 左の操作レールを横にドラッグ、右の PARRY ボタン。
  railHorizontal,

  /// 左の操作レールを縦にドラッグ、右の PARRY ボタン。
  railVertical,
}

enum GraphicsQuality { high, low }

class Settings {
  const Settings({
    this.controls = ControlScheme.zones,
    this.sensitivity = 2.0,
    this.railSensitivity = 1.0,
    this.timingOffsetMs = 36,
    this.bgmVolume = 0.8,
    this.sfxVolume = 1.0,
    this.haptics = true,
    this.quality = GraphicsQuality.high,
    this.reduceEffects = false,
    this.showTiming = true,
    this.showParryMarker = true,
    this.language,
    this.debugMode = false,
    this.difficulty = Difficulty.normal,
    this.endlessDifficulty = Difficulty.normal,
    this.paddleColor = 'sky',
    this.trailColor = 'standard',
  });

  final ControlScheme controls;

  /// 移動感度 (指の移動量に対するパドルの移動量)。×1.0〜×4.0。
  final double sensitivity;

  /// レール方式の感度 (レールの移動量に対するパドルの移動量)。×1.0 で、レールの端から端がちょうど盤面の端から端。×0.5〜×2.0。
  final double railSensitivity;

  /// 判定タイミング補正 (ms)。入力時刻をこの値だけ早めて扱う。0〜100。
  final int timingOffsetMs;

  final double bgmVolume, sfxVolume;
  final bool haptics;
  final GraphicsQuality quality;

  /// フラッシュ・点滅・画面の揺れを弱める。
  final bool reduceEffects;

  /// パリィの判定の下に、接触とのずれ (EARLY / LATE と ms) を出す。
  final bool showTiming;

  /// 落ちてくるボールが届く位置を、パドルの線に出す。
  final bool showParryMarker;

  /// 'ja' / 'en'。null なら端末の言語。
  final String? language;

  /// 開発者向け: 全ステージを開け、結果を記録・ランキングに残さない。タイトルの版番号を 3 回タップで切り替える。
  final bool debugMode;

  /// ステージモードで最後に選んだ難易度。
  final Difficulty difficulty;

  /// エンドレスで選べる難易度 (NORMAL / EASY。HARD は選べない)。
  static const endlessDifficulties = [Difficulty.easy, Difficulty.normal];

  /// エンドレスで最後に選んだ難易度。ステージの [difficulty] とは別に持つ。
  /// DAILY・練習場は選んだ値にかかわらず NORMAL。
  final Difficulty endlessDifficulty;

  /// 選んだパドルの色とボールの軌跡の色 ([Cosmetics] の id。design.md 9.9)。
  /// まだ解放されていない色を指していても保存はそのままで、使うときに [Cosmetics.resolve] が既定にする。
  final String paddleColor, trailColor;

  Settings copyWith({
    ControlScheme? controls,
    double? sensitivity,
    double? railSensitivity,
    int? timingOffsetMs,
    double? bgmVolume,
    double? sfxVolume,
    bool? haptics,
    GraphicsQuality? quality,
    bool? reduceEffects,
    bool? showTiming,
    bool? showParryMarker,
    String? Function()? language,
    bool? debugMode,
    Difficulty? difficulty,
    Difficulty? endlessDifficulty,
    String? paddleColor,
    String? trailColor,
  }) => Settings(
    controls: controls ?? this.controls,
    sensitivity: sensitivity ?? this.sensitivity,
    railSensitivity: railSensitivity ?? this.railSensitivity,
    timingOffsetMs: timingOffsetMs ?? this.timingOffsetMs,
    bgmVolume: bgmVolume ?? this.bgmVolume,
    sfxVolume: sfxVolume ?? this.sfxVolume,
    haptics: haptics ?? this.haptics,
    quality: quality ?? this.quality,
    reduceEffects: reduceEffects ?? this.reduceEffects,
    showTiming: showTiming ?? this.showTiming,
    showParryMarker: showParryMarker ?? this.showParryMarker,
    language: language != null ? language() : this.language,
    debugMode: debugMode ?? this.debugMode,
    difficulty: difficulty ?? this.difficulty,
    endlessDifficulty: endlessDifficulty ?? this.endlessDifficulty,
    paddleColor: paddleColor ?? this.paddleColor,
    trailColor: trailColor ?? this.trailColor,
  );

  Map<String, Object?> toJson() => {
    'controls': controls.name,
    'sensitivity': sensitivity,
    'railSensitivity': railSensitivity,
    'timingOffsetMs': timingOffsetMs,
    'bgmVolume': bgmVolume,
    'sfxVolume': sfxVolume,
    'haptics': haptics,
    'quality': quality.name,
    'reduceEffects': reduceEffects,
    'showTiming': showTiming,
    'showParryMarker': showParryMarker,
    'language': language,
    'debugMode': debugMode,
    'difficulty': difficulty.name,
    'endlessDifficulty': endlessDifficulty.name,
    'paddleColor': paddleColor,
    'trailColor': trailColor,
  };

  factory Settings.fromJson(Map<String, Object?> j) {
    const d = Settings();
    T pick<T extends Enum>(List<T> values, Object? v, T fallback) =>
        values.where((e) => e.name == v).firstOrNull ?? fallback;
    double num_(Object? v, double fallback, double lo, double hi) =>
        v is num ? v.toDouble().clamp(lo, hi) : fallback;
    bool bool_(Object? v, bool fallback) => v is bool ? v : fallback;
    return Settings(
      controls: pick(ControlScheme.values, j['controls'], d.controls),
      sensitivity: num_(j['sensitivity'], d.sensitivity, 1, 4),
      railSensitivity: num_(j['railSensitivity'], d.railSensitivity, 0.5, 2),
      timingOffsetMs: num_(
        j['timingOffsetMs'],
        d.timingOffsetMs.toDouble(),
        0,
        100,
      ).round(),
      bgmVolume: num_(j['bgmVolume'], d.bgmVolume, 0, 1),
      sfxVolume: num_(j['sfxVolume'], d.sfxVolume, 0, 1),
      haptics: bool_(j['haptics'], d.haptics),
      quality: pick(GraphicsQuality.values, j['quality'], d.quality),
      reduceEffects: bool_(j['reduceEffects'], d.reduceEffects),
      showTiming: bool_(j['showTiming'], d.showTiming),
      showParryMarker: bool_(j['showParryMarker'], d.showParryMarker),
      language: switch (j['language']) {
        'ja' => 'ja',
        'en' => 'en',
        _ => null,
      },
      debugMode: bool_(j['debugMode'], d.debugMode),
      difficulty: pick(Difficulty.values, j['difficulty'], d.difficulty),
      // 項目のない古い保存データ・選べない値 (HARD など) は NORMAL
      endlessDifficulty: pick(
        endlessDifficulties,
        j['endlessDifficulty'],
        d.endlessDifficulty,
      ),
      // 項目のない古い保存データ・表にない値は既定の色
      paddleColor: Cosmetics.known(CosmeticKind.paddle, j['paddleColor']),
      trailColor: Cosmetics.known(CosmeticKind.trail, j['trailColor']),
    );
  }
}

/// アプリ起動時に main で差し替える。
final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError(),
);

class SettingsNotifier extends Notifier<Settings> {
  static const _key = 'settings.v1';

  @override
  Settings build() {
    final raw = ref.read(sharedPrefsProvider).getString(_key);
    if (raw == null) return const Settings();
    try {
      return Settings.fromJson(jsonDecode(raw) as Map<String, Object?>);
    } on Object {
      return const Settings();
    }
  }

  void update(Settings Function(Settings) f) {
    state = f(state);
    ref.read(sharedPrefsProvider).setString(_key, jsonEncode(state.toJson()));
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, Settings>(
  SettingsNotifier.new,
);
