// Issue #320: 称号の一覧が、文字を大きくしてもはみ出さない・NEW の出方
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parry_break/main.dart';
import 'package:parry_break/services/content.dart';
import 'package:parry_break/services/leaderboard.dart';
import 'package:parry_break/services/records.dart';
import 'package:parry_break/services/settings.dart';
import 'package:parry_break/ui/titles_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pump(
    WidgetTester tester, {
    required Records records,
    required String lang,
    required Size size,
    double scale = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    SharedPreferences.setMockInitialValues({
      'records': jsonEncode(records.toJson()),
      'settings.v1': jsonEncode(Settings(language: lang).toJson()),
    });
    final prefs = await SharedPreferences.getInstance();
    final content = (await tester.runAsync(
      () => GameContent.load(rootBundle),
    ))!;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          contentProvider.overrideWithValue(content),
          leaderboardProvider.overrideWithValue(DisabledLeaderboard()),
        ],
        child: const ParryBreakApp(home: TitlesScreen()),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
  }

  final all = Records(
    endless: const EndlessRecord(
      bestScore: 1000000,
      bestRound: 12,
      bestCollapse: 6,
      bestBlast: 6,
      bestRicochet: 6,
    ),
    stages: {
      for (var i = 0; i < 10; i++)
        's$i': const StageRecord(cleared: true, stars: [true, true, true]),
    },
    bossRush: const BossRushRecord(bestBosses: 3, bestScore: 1),
  );

  for (final size in const [Size(667, 375), Size(844, 390)]) {
    for (final lang in const ['ja', 'en']) {
      for (final scale in const [1.0, 2.0]) {
        for (final full in const [false, true]) {
          testWidgets(
            'はみ出さない ($lang ${size.width.toInt()} x$scale ${full ? '獲得済み' : '未獲得'})',
            (tester) async {
              await pump(
                tester,
                records: full ? all : const Records(),
                lang: lang,
                size: size,
                scale: scale,
              );
              expect(tester.takeException(), isNull);
              expect(find.byKey(const Key('titles-count')), findsOneWidget);
            },
          );
        }
      }
    }
  }

  testWidgets('記録なしは 0/8 で ???、獲得すると NEW が付く', (tester) async {
    await pump(
      tester,
      records: const Records(),
      lang: 'en',
      size: const Size(844, 390),
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('titles-count'))).data,
      '0/8',
    );
    expect(find.text('???'), findsNWidgets(8));
    expect(find.text('NEW'), findsNothing);
  });

  testWidgets('全部獲得すると 8/8 で、8 つとも NEW', (tester) async {
    await pump(tester, records: all, lang: 'en', size: const Size(844, 390));
    expect(
      tester.widget<Text>(find.byKey(const Key('titles-count'))).data,
      '8/8',
    );
    expect(find.text('???'), findsNothing);
    expect(find.text('NEW'), findsNWidgets(8));
  });
}
