import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../render/palette.dart';
import '../services/records.dart';
import '../services/titles.dart';
import 'widgets.dart';

/// 称号の一覧。獲得済みは名前と説明と金色の札、未獲得は `???` と獲得の条件。
class TitlesScreen extends ConsumerStatefulWidget {
  const TitlesScreen({super.key});

  @override
  ConsumerState<TitlesScreen> createState() => _TitlesScreenState();
}

class _TitlesScreenState extends ConsumerState<TitlesScreen> {
  /// 開いた時点で、前回見たあとに獲得していた称号 (NEW を付ける)。
  late final Set<String> _fresh;

  @override
  void initState() {
    super.initState();
    final earned = earnedTitles(ref.read(recordsProvider));
    final viewed = ref.read(titlesViewedProvider);
    _fresh = {
      for (final t in earned)
        if (!viewed.contains(t.id)) t.id,
    };
    Future.microtask(() {
      if (mounted) ref.read(titlesViewedProvider.notifier).markViewed(earned);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final earned = earnedTitles(ref.watch(recordsProvider));
    final total = GameTitle.values.length;
    return ScreenFrame(
      title: 'TITLES',
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  l.titlesCount(earned.length, total),
                  key: const Key('titles-count'),
                  maxLines: 1,
                  style: pixelFont(
                    16,
                    color: earned.length == total ? Palette.main : Palette.pale,
                  ),
                ),
              ),
            ),
            Expanded(
              child: PixelWindow(
                padding: const EdgeInsets.all(8),
                child: LayoutBuilder(
                  builder: (context, c) {
                    const gap = 8.0;
                    final cols = c.maxWidth >= 560 ? 2 : 1;
                    final w = (c.maxWidth - gap * (cols - 1)) / cols;
                    return SingleChildScrollView(
                      child: Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (final t in GameTitle.values)
                            SizedBox(
                              width: w,
                              child: TitleCard(
                                title: t,
                                earned: earned.contains(t),
                                isNew: _fresh.contains(t.id),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 称号の名前と説明 (獲得の条件を兼ねる)。
(String, String) titleText(AppLocalizations l, GameTitle t) => switch (t) {
  GameTitle.firstStep => (l.titleFirstStepName, l.titleFirstStepDesc),
  GameTitle.starCollector => (
    l.titleStarCollectorName,
    l.titleStarCollectorDesc,
  ),
  GameTitle.round10 => (l.titleRound10Name, l.titleRound10Desc),
  GameTitle.chainMaster => (l.titleChainMasterName, l.titleChainMasterDesc),
  GameTitle.collapseKing => (l.titleCollapseKingName, l.titleCollapseKingDesc),
  GameTitle.ricochetAce => (l.titleRicochetAceName, l.titleRicochetAceDesc),
  GameTitle.bossHunter => (l.titleBossHunterName, l.titleBossHunterDesc),
  GameTitle.million => (l.titleMillionName, l.titleMillionDesc),
};

/// 称号の 1 枠。
class TitleCard extends StatelessWidget {
  const TitleCard({
    super.key,
    required this.title,
    required this.earned,
    required this.isNew,
  });
  final GameTitle title;
  final bool earned, isNew;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (name, desc) = titleText(l, title);
    return Container(
      key: Key('title-card-${title.id}'),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Dot.night,
        border: Border.all(color: earned ? Palette.main : Dot.edge, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                earned ? name : l.dexUnknown,
                style: pixelFont(
                  14,
                  color: earned ? Palette.main : Palette.gray,
                ),
              ),
              if (isNew)
                Container(
                  key: Key('title-new-${title.id}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1,
                  ),
                  color: Palette.sub,
                  child: Text(l.dexNew, style: pixelFont(10, color: Dot.ink)),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(desc, style: pixelFont(12, color: Palette.pale, weight: 400)),
        ],
      ),
    );
  }
}
