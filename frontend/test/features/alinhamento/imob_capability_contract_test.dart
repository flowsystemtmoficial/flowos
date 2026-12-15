import 'package:flow_os/features/alinhamento/data/imob_capability_contract.dart';
import 'package:flow_os/features/alinhamento/data/business.dart';
import 'package:flutter_test/flutter_test.dart';

BizModule mod(String id, String name, {List<String> provides = const [], List<String> needs = const []}) =>
    BizModule.fromJson({'id': id, 'name': name, 'kind': 'interface', 'layer': 'interface', 'provides': provides, 'needs': needs});

void main() {
  portTests();
  test('reconhece capacidade por alias, sem acento', () {
    expect(capabilitiesIn(['Cadastro de imóveis']), contains('imoveis.catalogo'));
    expect(capabilitiesIn(['Leads do site']), contains('leads.captura'));
    expect(capabilitiesIn(['Algo qualquer']), isEmpty);
  });

  test('declaração explícita vale mais que o nome do módulo', () {
    final app = mod('a', 'ImobApp', provides: ['WhatsApp']);
    final cat = imobCapabilities.first;
    expect(moduleProvides(app, cat), isFalse);
  });

  test('nome padrão cobre módulos antigos sem provides/needs', () {
    final cat = imobCapabilities.first;
    expect(moduleProvides(mod('a', 'ImobApp'), cat), isTrue);
    expect(moduleNeeds(mod('s', 'Imob Sites'), cat), isTrue);
    expect(moduleProvides(mod('s', 'Imob Sites'), cat), isFalse);
  });
}

void portTests() {
  test('chip: precisa de catálogo é atendido por ImobApp; sem provedor fica unmet', () {
    final app = mod('a', 'ImobApp');
    final sites = mod('s', 'Imob Sites', needs: ['Imóveis']);
    expect(resolvePort(sites, 'Imóveis', provided: false, bank: [app, sites]).status, PortStatus.satisfied);
    expect(resolvePort(sites, 'Imóveis', provided: false, bank: [sites]).status, PortStatus.unmet);
    expect(resolvePort(sites, 'Qualquer coisa', provided: false, bank: [app, sites]).status, PortStatus.unknown);
  });

  test('chip: entrega do ImobApp é usada pelo Imob Sites', () {
    final app = mod('a', 'ImobApp', provides: ['Cadastro de imóveis']);
    final sites = mod('s', 'Imob Sites');
    expect(resolvePort(app, 'Cadastro de imóveis', provided: true, bank: [app, sites]).status, PortStatus.consumed);
    expect(resolvePort(app, 'Cadastro de imóveis', provided: true, bank: [app]).status, PortStatus.unused);
  });
}
