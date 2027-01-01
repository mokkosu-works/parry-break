import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'settings.dart';

/// ブロック図鑑に並べる種類の ID (表示順)。通常・砲台系・反射・磁力・分裂・鏡面・要石・爆薬・共鳴・明滅・増幅・導火線・破壊不可。
/// 分裂の子 (`s`)・位相をずらした明滅 (`l`)・ボスのコア (`C`) は載せない。
const dexBlockIds = [
  'N',
  'T',
  'F',
  'G',
  'O',
  'Z',
  'P',
  'R',
  'M',
  'S',
  'X',
  'K',
  'B',
  'Q',
  'L',
  'A',
  'D',
  '#',
];

/// 図鑑の記録。見つけた種類・倒した種類・図鑑で見せた (NEW を消した) 種類。
class Dex {
  const Dex({
    this.seen = const {},
    this.defeated = const {},
    this.viewed = const {},
  });

  final Set<String> seen, defeated, viewed;

  static const version = 1;

  static bool isTracked(String id) => dexBlockIds.contains(id);

  /// 見つけたのに、図鑑でまだ見せていない種類。
  Set<String> get fresh => seen.difference(viewed);

  Map<String, Object?> toJson() => {
    'version': version,
    'seen': seen.toList()..sort(),
    'defeated': defeated.toList()..sort(),
    'viewed': viewed.toList()..sort(),
  };

  static Set<String> _ids(Object? v) => {
    if (v is List)
      for (final e in v)
        if (e is String && isTracked(e)) e,
  };

  /// 保存した文字列を読む。壊れていれば、何も見つけていない状態。
  static Dex decode(String raw) {
    final Object? json;
    try {
      json = jsonDecode(raw);
    } on FormatException {
      return const Dex();
    }
    if (json is! Map<String, Object?>) return const Dex();
    final seen = _ids(json['seen']);
    // 倒したものは、見つけたことにもなる
    final defeated = _ids(json['defeated']);
    return Dex(
      seen: {...seen, ...defeated},
      defeated: defeated,
      viewed: _ids(json['viewed']),
    );
  }
}

class DexNotifier extends Notifier<Dex> {
  static const key = 'dex.v1';

  @override
  Dex build() {
    final raw = ref.read(sharedPrefsProvider).getString(key);
    return raw == null ? const Dex() : Dex.decode(raw);
  }

  void _save() =>
      ref.read(sharedPrefsProvider).setString(key, jsonEncode(state.toJson()));

  /// 盤面に [ids] の種類が置かれた。
  void markSeen(Iterable<String> ids) {
    final add = ids.where((i) => Dex.isTracked(i) && !state.seen.contains(i));
    if (add.isEmpty) return;
    state = Dex(
      seen: {...state.seen, ...add},
      defeated: state.defeated,
      viewed: state.viewed,
    );
    _save();
  }

  /// [id] の種類を初めて壊した (破壊不可は、ボールが当たった)。
  void markDefeated(String id) {
    if (!Dex.isTracked(id) || state.defeated.contains(id)) return;
    state = Dex(
      seen: {...state.seen, id},
      defeated: {...state.defeated, id},
      viewed: state.viewed,
    );
    _save();
  }

  /// 図鑑を開いた。見つけた種類をすべて「見た」にする (NEW を消す)。
  void markViewed() {
    if (state.fresh.isEmpty) return;
    state = Dex(
      seen: state.seen,
      defeated: state.defeated,
      viewed: {...state.viewed, ...state.seen},
    );
    _save();
  }
}

final dexProvider = NotifierProvider<DexNotifier, Dex>(DexNotifier.new);
