import 'package:flutter_test/flutter_test.dart';
import 'package:vox_motion/vox_motion.dart';

void main() {
  test('stricterCalmLevel picks the stricter motion level', () {
    expect(
      stricterCalmLevel(CalmLevel.full, CalmLevel.gentle),
      CalmLevel.gentle,
    );
    expect(
      stricterCalmLevel(CalmLevel.gentle, CalmLevel.still),
      CalmLevel.still,
    );
    expect(stricterCalmLevel(CalmLevel.still, CalmLevel.full), CalmLevel.still);
  });
}
