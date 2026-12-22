import 'package:flutter_test/flutter_test.dart';
import 'package:parry_break/core/config/field.dart';
import 'package:parry_break/render/parry_marker.dart';

void main() {
  final top = Field.paddleY - Field.ballR;

  test('直進: 落ちる時間と着地の x', () {
    final l = parryLanding(300, top - 100, 100, 200)!;
    expect(l.time, closeTo(0.5, 1e-9));
    expect(l.x, closeTo(350, 1e-9));
  });

  test('右の壁で 1 回反射', () {
    final l = parryLanding(1150, top - 100, 200, 100)!;
    // 1 秒後に x=1350 → 壁 (1192) で折り返して 1034
    expect(l.x, closeTo(2 * (Field.width - Field.ballR) - 1350, 1e-9));
  });

  test('左の壁で 1 回反射', () {
    final l = parryLanding(50, top - 100, -200, 100)!;
    expect(l.x, closeTo(2 * Field.ballR + 150, 1e-9));
  });

  test('上向き・2 回以上の反射・パドルより下は null', () {
    expect(parryLanding(300, 300, 0, -100), isNull);
    expect(parryLanding(300, 300, 0, 0), isNull);
    expect(parryLanding(600, 100, 5000, 100), isNull);
    expect(parryLanding(300, Field.paddleY + 10, 0, 100), isNull);
  });
}
