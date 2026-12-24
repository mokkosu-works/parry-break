import 'package:flutter/material.dart';

import '../core/core.dart';
import '../l10n/app_localizations.dart';
import '../render/palette.dart';
import '../services/records.dart';
import 'widgets.dart';

/// ボス稽古で選べるボスの名前 (エンドレスの R10 / R20 / R30 のボス)。
String bossDrillName(int boss) => switch (boss) {
  10 => 'FORTRESS',
  20 => 'CANNON FORTRESS',
  30 => 'TRIPLE CORE',
  _ => 'BOSS',
};

/// クリア時間の書式 (`1:23.4`)。記録がなければ `--`。
String drillTime(double seconds) {
  if (!(seconds > 0)) return '--';
  final tenths = (seconds * 10).round();
  final m = tenths ~/ 600, rest = tenths % 600;
  return '$m:${(rest ~/ 10).toString().padLeft(2, '0')}.${rest % 10}';
}

/// ボス稽古のボスを選ぶパネル (タイトルの BOSS DRILL から開く)。ボスごとの最短クリア時間を出す。
/// 選んだボスの番号 (10 / 20 / 30) で閉じる。枠の外のタップか CLOSE なら null。
/// 狭い画面では中身が縦に収まらないので、パネルの中だけ送れる。
Future<int?> showBossDrillPanel(BuildContext context, Records records) =>
    showDialog<int>(
      context: context,
      builder: (_) => _BossDrillPanel(records: records),
    );

class _BossDrillPanel extends StatelessWidget {
  const _BossDrillPanel({required this.records});
  final Records records;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: PixelWindow(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.2,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'BOSS DRILL',
                      style: pixelFont(
                        16,
                        color: Palette.main,
                        weight: 800,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l.bossDrillDesc,
                    style: pixelFont(12, color: withAlpha(Palette.pale, 0.85)),
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final boss in BossDrillMode.bosses)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: _row(context, boss),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    child: PixelButton(
                      label: 'CLOSE',
                      fontSize: 16,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, int boss) {
    final best = records.drillOf(boss).bestTime;
    final name = bossDrillName(boss);
    return Semantics(
      button: true,
      label: '$name ${drillTime(best)}',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => Navigator.of(context).pop(boss),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Dot.night,
            border: Border.all(color: Dot.edge, width: 2),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: pixelFont(15, weight: 800, letterSpacing: 1),
                ),
              ),
              Text(
                drillTime(best),
                style: pixelFont(
                  15,
                  color: best > 0 ? Dot.mint : Palette.gray,
                  weight: 800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
