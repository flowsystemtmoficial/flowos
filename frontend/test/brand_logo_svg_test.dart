import 'package:flutter_test/flutter_test.dart';
import 'package:flow_os/core/widgets/brand_logo_image.dart';

void main() {
  test('isSvgUrl reconhece .svg com query/maiúsculas', () {
    expect(isSvgUrl('https://x/uploads/a.SVG?v=1'), isTrue);
    expect(isSvgUrl('https://x/uploads/a.png'), isFalse);
  });
}
