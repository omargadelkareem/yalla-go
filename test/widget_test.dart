import 'package:flutter_test/flutter_test.dart';
import 'package:yalla_go/core/theme/app_colors.dart';

void main() {
  test('Yalla Go brand colors are distinct', () {
    expect(AppColors.navy, isNot(AppColors.turquoise));
  });
}
