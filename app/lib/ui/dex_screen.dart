import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/core.dart';
import '../l10n/app_localizations.dart';
import '../render/block_painters.dart';
import '../render/palette.dart';
import '../render/text_cache.dart';
import '../services/dex.dart';
import 'widgets.dart';

/// ブロック図鑑。見つけたブロックだけ絵と名前と説明が出て、壊したものには印が付く。
class DexScreen extends ConsumerStatefulWidget {
  const DexScreen({super.key});

  @override
  ConsumerState<DexScreen> createState() => _DexScreenState();
}

class _DexScreenState extends ConsumerState<DexScreen> {
  /// 開いた時点で、前回見たあとに見つけていた種類 (NEW を付ける)。
  late final Set<String> _fresh;

  @override
  void initState() {
    super.initState();
    _fresh = ref.read(dexProvider).fresh;
    // 画面を組み立てている間は状態を変えられないので、あとで「見た」にする
    Future.microtask(() {
      if (mounted) ref.read(dexProvider.notifier).markViewed();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final dex = ref.watch(dexProvider);
    final all = dex.seen.length == dexBlockIds.length;
    return ScreenFrame(
      title: l.menuDex,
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
                  l.dexCount(
                    dex.seen.length,
                    dex.defeated.length,
                    dexBlockIds.length,
                  ),
                  key: const Key('dex-count'),
                  maxLines: 1,
                  style: pixelFont(
                    16,
                    color: all ? Palette.main : Palette.pale,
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
                    final cols = c.maxWidth >= 560 ? 3 : 2;
                    final w = (c.maxWidth - gap * (cols - 1)) / cols;
                    return SingleChildScrollView(
                      child: Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (final id in dexBlockIds)
                            SizedBox(
                              width: w,
                              child: DexCard(
                                id: id,
                                seen: dex.seen.contains(id),
                                defeated: dex.defeated.contains(id),
                                isNew: _fresh.contains(id),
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

/// 図鑑の名前と説明 (ブロックの ID から)。
(String, String) dexText(AppLocalizations l, String id) => switch (id) {
  'N' => (l.dexNameNormal, l.dexDescNormal),
  'T' => (l.dexNameTurret, l.dexDescTurret),
  'F' => (l.dexNameSpread, l.dexDescSpread),
  'G' => (l.dexNameGatling, l.dexDescGatling),
  'O' => (l.dexNameRing, l.dexDescRing),
  'Z' => (l.dexNameSpiral, l.dexDescSpiral),
  'P' => (l.dexNameSniper, l.dexDescSniper),
  'R' => (l.dexNameReflector, l.dexDescReflector),
  'M' => (l.dexNameMagnet, l.dexDescMagnet),
  'S' => (l.dexNameSplitter, l.dexDescSplitter),
  'X' => (l.dexNameMirror, l.dexDescMirror),
  'K' => (l.dexNameKeystone, l.dexDescKeystone),
  'B' => (l.dexNameExplosive, l.dexDescExplosive),
  'Q' => (l.dexNameResonance, l.dexDescResonance),
  'L' => (l.dexNameBlink, l.dexDescBlink),
  'A' => (l.dexNameAmp, l.dexDescAmp),
  'D' => (l.dexNameFuse, l.dexDescFuse),
  '#' => (l.dexNameWall, l.dexDescWall),
  _ => ('', ''),
};

/// 図鑑の 1 枠。
class DexCard extends StatelessWidget {
  const DexCard({
    super.key,
    required this.id,
    required this.seen,
    required this.defeated,
    required this.isNew,
  });
  final String id;
  final bool seen, defeated, isNew;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (name, desc) = seen ? dexText(l, id) : (l.dexUnknown, '');
    return Container(
      key: Key('dex-card-$id'),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Dot.night,
        border: Border.all(color: defeated ? Palette.main : Dot.edge, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 4,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 52,
                height: 26,
                child: CustomPaint(painter: _BlockSpritePainter(id, seen)),
              ),
              if (seen && defeated)
                _Tag(l.dexDefeated, Palette.main, key: Key('dex-defeated-$id')),
              if (isNew) _Tag(l.dexNew, Palette.sub, key: Key('dex-new-$id')),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            name,
            style: pixelFont(14, color: seen ? Palette.white : Palette.gray),
          ),
          if (desc.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(desc, style: pixelFont(12, color: Palette.pale, weight: 400)),
          ],
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.color, {super.key});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
    color: color,
    child: Text(text, style: pixelFont(10, color: Dot.ink)),
  );
}

/// ブロックの絵 (盤面と同じ描き方)。見つけていなければ影絵。
class _BlockSpritePainter extends CustomPainter {
  _BlockSpritePainter(this.id, this.seen);
  final String id;
  final bool seen;

  static final _registry = standardBlocks();
  static final _painters = BlockPainterRegistry();
  static final _text = TextCache();

  @override
  void paint(Canvas canvas, Size size) {
    final b = Block(_registry[id], 0, 0, size.width, size.height, 1);
    final rect = Offset.zero & size;
    if (!seen) {
      canvas.saveLayer(rect, Paint());
      _painters.of(id)(
        BlockPaintContext(canvas, _text, 0, (_) => Dot.edge, calm: true),
        b,
        rect,
      );
      // 絵を黒く塗りつぶして影絵にする
      canvas.drawRect(
        rect,
        Paint()
          ..color = Dot.edge
          ..blendMode = BlendMode.srcATop,
      );
      canvas.restore();
      return;
    }
    final color = id == 'N'
        ? Palette.normalTiers.first
        : Palette.blocks[id] ?? Palette.white;
    _painters.of(id)(
      BlockPaintContext(canvas, _text, 0, (_) => color, calm: true),
      b,
      rect,
    );
  }

  @override
  bool shouldRepaint(_BlockSpritePainter old) =>
      old.id != id || old.seen != seen;
}
