// Issue #301: ブロック図鑑の記録・保存・読み込み
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parry_break/core/core.dart';
import 'package:parry_break/services/dex.dart';
import 'package:parry_break/services/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<(ProviderContainer, SharedPreferences)> load([
    Map<String, Object> prefs = const {},
  ]) async {
    SharedPreferences.setMockInitialValues(prefs);
    final sp = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(sp)],
    );
    addTearDown(c.dispose);
    return (c, sp);
  }

  test('16 枠の ID が、実装が持つブロックの種類と食い違わない', () {
    final all = standardBlocks().all.map((b) => b.id).toSet();
    // 分裂の子とボスのコアは図鑑に載せない。それ以外は、足したら図鑑にも足す
    expect(
      {...dexBlockIds, 's', 'l', 'C'},
      all,
      reason: 'ブロックを足したら dexBlockIds にも足す',
    );
    expect(dexBlockIds.toSet().length, 16);
    expect(dexBlockIds.every(all.contains), isTrue);
  });

  test('保存データが空なら、何も見つけていない', () async {
    final (c, _) = await load();
    final d = c.read(dexProvider);
    expect(d.seen, isEmpty);
    expect(d.defeated, isEmpty);
    expect(d.fresh, isEmpty);
  });

  test('同じ種類を何度見ても 1 回。保存して読み直せる', () async {
    final (c, sp) = await load();
    final n = c.read(dexProvider.notifier);
    n.markSeen(['N', 'N', 'T']);
    n.markSeen(['N']);
    n.markDefeated('N');
    n.markDefeated('N');
    final d = c.read(dexProvider);
    expect(d.seen, {'N', 'T'});
    expect(d.defeated, {'N'});
    expect(d.fresh, {'N', 'T'});
    final raw = sp.getString(DexNotifier.key)!;
    expect((jsonDecode(raw) as Map)['version'], 1);
    final c2 = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(sp)],
    );
    addTearDown(c2.dispose);
    expect(c2.read(dexProvider).seen, {'N', 'T'});
    expect(c2.read(dexProvider).defeated, {'N'});
  });

  test('図鑑にない種類 (分裂の子・コア・知らない ID) は数えない', () async {
    final (c, sp) = await load();
    final n = c.read(dexProvider.notifier);
    n.markSeen(['s', 'C', 'zzz']);
    n.markDefeated('s');
    expect(c.read(dexProvider).seen, isEmpty);
    expect(sp.getString(DexNotifier.key), isNull);
  });

  test('倒した種類は見つけたことにもなる', () async {
    final (c, _) = await load();
    c.read(dexProvider.notifier).markDefeated('#');
    expect(c.read(dexProvider).seen, {'#'});
  });

  test('開くと NEW が消える (見つけたあとに開くまでは残る)', () async {
    final (c, _) = await load();
    final n = c.read(dexProvider.notifier);
    n.markSeen(['N']);
    expect(c.read(dexProvider).fresh, {'N'});
    n.markViewed();
    expect(c.read(dexProvider).fresh, isEmpty);
    n.markSeen(['N', 'R']);
    expect(c.read(dexProvider).fresh, {'R'});
  });

  test('キーがない・壊れた・形が違う保存データは、何も見つけていない / 読める分だけ読む', () async {
    for (final raw in ['', 'not json', '[1,2]', '{"seen":5}', 'null']) {
      final (c, _) = await load({DexNotifier.key: raw});
      expect(c.read(dexProvider).seen, isEmpty, reason: raw);
    }
    final (c, _) = await load({
      DexNotifier.key: jsonEncode({
        'version': 1,
        'seen': ['N', 3, 'zzz', 'T'],
        'defeated': ['T', null],
        'viewed': 'x',
      }),
    });
    final d = c.read(dexProvider);
    expect(d.seen, {'N', 'T'});
    expect(d.defeated, {'T'});
    expect(d.viewed, isEmpty);
  });
}
