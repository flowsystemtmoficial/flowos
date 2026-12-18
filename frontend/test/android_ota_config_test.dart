import 'package:flow_os/core/config/app_config.dart';
import 'package:flow_os/fitflow/core/update/android_ota_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('slug OTA do GrillFlow: padrão e white-label', () {
    expect(AndroidOtaConfig.grillSlugFor(''), 'grillflow');
    expect(AndroidOtaConfig.grillSlugFor('grillflow'), 'grillflow');
    expect(AndroidOtaConfig.grillSlugFor('Espetinhos-Bragas'),
        'grillflow-espetinhos-bragas');
  });

  test('OTA habilitado para o flavor grillflow', () {
    expect(AndroidOtaConfig.enabledForFlavor(Flavor.grillflow), isTrue);
  });
}
