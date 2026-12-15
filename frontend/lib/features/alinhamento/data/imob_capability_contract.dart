import 'business.dart';

/// Capacidade tipada que um módulo entrega ou precisa. Substitui o texto livre de `provides`/`needs`
/// na hora de decidir se dois módulos de uma infra realmente se encaixam.
class ImobCapability {
  final String id;
  final String label;

  /// Trechos (sem acento, minúsculos) que identificam a capacidade em `provides`/`needs`/entregáveis.
  final List<String> aliases;

  /// Nomes de módulo (normalizados) que entregam / precisam desta capacidade por padrão,
  /// para módulos criados antes do contrato (cujos `provides`/`needs` estão vazios ou vagos).
  final List<String> defaultProviders;
  final List<String> defaultConsumers;

  const ImobCapability(
    this.id,
    this.label,
    this.aliases, {
    this.defaultProviders = const [],
    this.defaultConsumers = const [],
  });
}

const imobCapabilities = <ImobCapability>[
  ImobCapability(
    'imoveis.catalogo',
    'Catálogo de imóveis',
    ['imoveis.catalogo', 'imoveis', 'imovel', 'catalogo', 'cadastro de imoveis'],
    defaultProviders: ['imobapp'],
    defaultConsumers: ['imob sites', 'imobsites'],
  ),
  ImobCapability(
    'leads.captura',
    'Captura de leads',
    ['leads.captura', 'lead', 'formulario', 'tenho interesse', 'interesse'],
    defaultProviders: ['imob sites', 'imobsites'],
    defaultConsumers: ['imobapp'],
  ),
  ImobCapability(
    'whatsapp.cliques',
    'Cliques de WhatsApp',
    ['whatsapp.cliques', 'whatsapp', 'clique'],
    defaultProviders: ['imob sites', 'imobsites'],
  ),
];

String _norm(String s) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const to = 'aaaaaeeeeiiiiooooouuuuc';
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final ch = String.fromCharCode(r);
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString().trim();
}

/// Capacidades declaradas em [ports], reconhecidas por alias.
Set<String> capabilitiesIn(Iterable<String> ports) {
  final text = ports.map(_norm).where((p) => p.isNotEmpty).toList();
  return {
    for (final c in imobCapabilities)
      if (text.any((p) => c.aliases.any(p.contains))) c.id,
  };
}

bool _nameIn(String moduleName, List<String> names) {
  final n = _norm(moduleName);
  return names.any(n.contains);
}

/// O módulo entrega [c]? Vale o `provides` declarado; sem ele, o nome padrão do módulo.
/// (Entregáveis não entram: "catálogo em `/imoveis/slug`" não significa que o site *entrega* imóveis.)
bool moduleProvides(BizModule m, ImobCapability c) =>
    capabilitiesIn(m.provides).contains(c.id) || (m.provides.isEmpty && _nameIn(m.name, c.defaultProviders));

/// O módulo precisa de [c]? (declarado em `needs` ou pelo nome padrão).
bool moduleNeeds(BizModule m, ImobCapability c) =>
    capabilitiesIn(m.needs).contains(c.id) || (m.needs.isEmpty && _nameIn(m.name, c.defaultConsumers));

enum ContractState {
  /// Entregue e consumido na mesma infra.
  linked,

  /// Há consumidor conectado, mas nenhum módulo conectado entrega a capacidade.
  missingProvider,

  /// Há entregador conectado, mas nenhum consumidor conectado.
  noConsumer,

  /// Nenhum dos dois conectado nesta infra.
  idle,
}

class ContractLink {
  final ImobCapability capability;
  final List<BizModule> providers;
  final List<BizModule> consumers;
  final ContractState state;
  const ContractLink(this.capability, this.providers, this.consumers, this.state);
}

/// Casa, para a infra [infraId], o que os módulos conectados entregam com o que precisam.
List<ContractLink> resolveContracts(BusinessData data, String infraId) {
  final connected = <BizModule>[
    for (final c in data.connections)
      if (c.infrastructureId == infraId && c.status != 'pausada')
        ?data.module(c.moduleId),
  ];
  return [
    for (final cap in imobCapabilities)
      () {
        final providers = [for (final m in connected) if (moduleProvides(m, cap)) m];
        final consumers = [for (final m in connected) if (moduleNeeds(m, cap)) m];
        final state = providers.isNotEmpty && consumers.isNotEmpty
            ? ContractState.linked
            : consumers.isNotEmpty
                ? ContractState.missingProvider
                : providers.isNotEmpty
                    ? ContractState.noConsumer
                    : ContractState.idle;
        return ContractLink(cap, providers, consumers, state);
      }(),
  ];
}

enum PortStatus {
  /// Texto livre que não corresponde a nenhuma capacidade tipada.
  unknown,

  /// "Precisa de": algum módulo ativo do banco entrega.
  satisfied,

  /// "Precisa de": nenhum módulo ativo do banco entrega.
  unmet,

  /// "Entrega": algum módulo ativo do banco usa.
  consumed,

  /// "Entrega": nenhum módulo ativo do banco usa ainda.
  unused,
}

class PortResolution {
  final PortStatus status;

  /// Frase curta para tooltip (vazia quando [status] é [PortStatus.unknown]).
  final String detail;
  const PortResolution(this.status, this.detail);
}

String _names(List<BizModule> ms) => ms.map((m) => m.name).join(', ');

/// Resolve uma porta (chip) de [module] contra os módulos ativos do banco [bank].
PortResolution resolvePort(BizModule module, String port, {required bool provided, required List<BizModule> bank}) {
  final ids = capabilitiesIn([port]);
  if (ids.isEmpty) return const PortResolution(PortStatus.unknown, '');
  final cap = imobCapabilities.firstWhere((c) => c.id == ids.first);
  final others = [for (final m in bank) if (m.isActive && m.id != module.id) m];
  if (provided) {
    final users = [for (final m in others) if (moduleNeeds(m, cap)) m];
    return users.isEmpty
        ? PortResolution(PortStatus.unused, '${cap.label}: nenhum módulo ativo do banco usa isto ainda')
        : PortResolution(PortStatus.consumed, '${cap.label}: usado por ${_names(users)}');
  }
  final givers = [for (final m in others) if (moduleProvides(m, cap)) m];
  return givers.isEmpty
      ? PortResolution(PortStatus.unmet, '${cap.label}: nenhum módulo ativo do banco entrega isto')
      : PortResolution(PortStatus.satisfied, '${cap.label}: entregue por ${_names(givers)}');
}
