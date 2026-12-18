import 'package:flow_os/features/grillflow/core/config/client_config.dart';
import 'package:flow_os/features/grillflow/core/config/grill_hostname_resolver.dart';
import 'package:flow_os/features/grillflow/core/config/grill_runtime_bootstrap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('host de restaurante vira slug', () {
    expect(GrillHostnameResolver.resolveSlug('bragas.fgaos.com.br'), 'bragas');
    expect(GrillHostnameResolver.resolveSlug('Espetinhos-Bragas.fgaos.com.br'), 'espetinhos-bragas');
  });

  test('hosts de plataforma, aninhados e desconhecidos caem no app genérico', () {
    for (final h in [
      'grillflow.fgaos.com.br', 'api.fgaos.com.br', 'triforce.fgaos.com.br', 'www.fgaos.com.br',
      'fgaos.com.br', 'x.fitflow.fgaos.com.br', 'exemplo.com.br', 'localhost',
    ]) {
      expect(GrillHostnameResolver.resolveSlug(h), isNull, reason: h);
    }
  });

  test('localhost aceita ?org= só para testes', () {
    expect(GrillHostnameResolver.resolveSlug('localhost:5000', orgParam: 'bragas'), 'bragas');
    expect(GrillHostnameResolver.resolveSlug('localhost', orgParam: 'api'), isNull);
  });

  test('bootstrap aplica a marca do restaurante no ClientConfig', () {
    addTearDown(ClientConfig.resetRuntime);
    expect(ClientConfig.isCustomClient, isFalse);
    final org = GrillRuntimeBootstrap.applyJson('bragas', {
      'org_slug': 'bragas', 'app_name': 'Espetinhos Bragas',
      'primary_color': '#112233', 'secondary_color': 'AABBCC', 'logo_url': '',
    });
    expect(org, 'bragas');
    expect(ClientConfig.isCustomClient, isTrue);
    expect(ClientConfig.appName, 'Espetinhos Bragas');
    expect(ClientConfig.primaryColorHex, '112233');
  });
}
