import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/business.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import '../data/imob_niche_io.dart' show imobScoreLabel;
import 'alinhamento_theme.dart';
import 'infra_workspace_config.dart';

const kImobAccent = Color(0xFF0EA5E9);

/// Workspace de uma infra de IA criado pelo próprio sistema: a infraestrutura de Negócio e o
/// mercado fixos (ImobGrowth: "Imobiliário"), vinculados entre si. Não se troca nem se desvincula.
typedef ImobGrowthWorkspace = ({String infraId, String marketId});

/// Garante (e devolve) o workspace da infra [key] (ver [InfraWorkspaceConfig.key]).
final infraWorkspaceProvider = FutureProvider.family<ImobGrowthWorkspace, String>((ref, key) async {
  final res = await ref.watch(marketRepositoryProvider).client.mutation('alinhamento:ensureInfraWorkspace', {'key': key});
  final row = companyRow(res);
  final infraId = '${row['infrastructure_id'] ?? ''}', marketId = '${row['market_id'] ?? ''}';
  if (infraId.isEmpty || marketId.isEmpty) {
    throw Exception('Não foi possível preparar o workspace ${InfraWorkspaceConfig.byKey(key)?.label ?? key}.');
  }
  return (infraId: infraId, marketId: marketId);
});

/// Workspace da infra em exibição. Nome histórico: as telas leem este provider, e o
/// [InfraWorkspaceHost] o sobrescreve para as outras infras. Sem host, é o do ImobGrowth.
final imobGrowthWorkspaceProvider = FutureProvider<ImobGrowthWorkspace>((ref) async {
  final res = await ref.watch(marketRepositoryProvider).client.mutation('alinhamento:ensureImobGrowthWorkspace', {});
  final row = companyRow(res);
  final infraId = '${row['infrastructure_id'] ?? ''}', marketId = '${row['market_id'] ?? ''}';
  if (infraId.isEmpty || marketId.isEmpty) throw Exception('Não foi possível preparar o workspace do ImobGrowth.');
  return (infraId: infraId, marketId: marketId);
});

/// Envolve as telas de uma infra: fornece a [InfraWorkspaceConfig] e aponta
/// [imobGrowthWorkspaceProvider] para o workspace dela.
class InfraWorkspaceHost extends StatelessWidget {
  final InfraWorkspaceConfig config;
  final Widget child;
  const InfraWorkspaceHost({super.key, required this.config, required this.child});

  @override
  Widget build(BuildContext context) => ProviderScope(
        key: ValueKey('infra-ws-${config.key}'),
        overrides: [
          imobGrowthWorkspaceProvider.overrideWith((ref) => ref.watch(infraWorkspaceProvider(config.key).future)),
        ],
        child: InfraWorkspaceScope(config: config, child: child),
      );
}

/// Mercado do ImobGrowth (ou null enquanto carrega).
CompanyRow? watchImobGrowthMarket(WidgetRef ref) {
  final ws = ref.watch(imobGrowthWorkspaceProvider).valueOrNull;
  final data = ref.watch(businessMarketsProvider).valueOrNull;
  if (ws == null || data == null) return null;
  return companyRows(data['markets']).where((m) => '${m['id']}' == ws.marketId).firstOrNull;
}

/// Infraestrutura do ImobGrowth dentro de [data] (ou null enquanto o workspace carrega).
BizInfra? watchImobGrowthInfra(WidgetRef ref, BusinessData data) {
  final ws = ref.watch(imobGrowthWorkspaceProvider).valueOrNull;
  if (ws == null) return null;
  return data.infrastructures.where((i) => i.id == ws.infraId).firstOrNull;
}

/// Mostrado quando a infra/mercado do ImobGrowth ainda não está disponível: carregando,
/// erro (com "Tentar de novo") ou recém-criado e ainda fora da lista.
class ImobWorkspaceGate extends ConsumerStatefulWidget {
  const ImobWorkspaceGate({super.key});

  @override
  ConsumerState<ImobWorkspaceGate> createState() => _ImobWorkspaceGateState();
}

class _ImobWorkspaceGateState extends ConsumerState<ImobWorkspaceGate> {
  bool _refreshed = false;

  @override
  Widget build(BuildContext context) {
    final ws = ref.watch(imobGrowthWorkspaceProvider);
    // Na 1ª vez o sistema pode ter acabado de criar a infra/mercado: recarrega as listas uma vez.
    if (ws.hasValue && !_refreshed) {
      _refreshed = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.invalidate(businessProvider);
        ref.invalidate(businessMarketsProvider);
      });
    }
    if (ws.isLoading) return const Center(child: CircularProgressIndicator());
    final error = ws.error;
    final cfg = InfraWorkspaceScope.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(error == null ? Icons.sync_rounded : Icons.cloud_off_rounded, color: cfg.accent, size: 40),
          const SizedBox(height: 10),
          Text(
            error == null
                ? 'Preparando a infraestrutura ${cfg.label}…'
                : 'Não foi possível carregar a infraestrutura ${cfg.label}.\n${'$error'.replaceFirst('Exception: ', '')}',
            textAlign: TextAlign.center,
            style: alnText(13, color: kAlnTextSec),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: cfg.accent),
            onPressed: () {
              ref.invalidate(imobGrowthWorkspaceProvider);
              ref.invalidate(businessProvider);
              ref.invalidate(businessMarketsProvider);
            },
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Tentar de novo'),
          ),
        ]),
      ),
    );
  }
}

/// Nichos do mercado, com o índice original (necessário para salvar no lugar certo).
List<(int, MarketNiche)> imobNichesOf(CompanyRow market, {bool includeArchived = false}) {
  final niches = MarketStructuredData.fromDetails(companyRow(market['details'])).niches;
  final list = [
    for (var i = 0; i < niches.length; i++)
      if (includeArchived || !niches[i].isArquivado) (i, niches[i]),
  ];
  list.sort((a, b) {
    if (a.$2.isEmFoco != b.$2.isEmFoco) return a.$2.isEmFoco ? -1 : 1;
    return a.$2.name.toLowerCase().compareTo(b.$2.name.toLowerCase());
  });
  return list;
}

String imobBrl(double v) {
  final digits = v.round().abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  return 'R\$ ${v < 0 ? '-' : ''}$buf';
}

/// Seletor de nicho em chips.
class ImobNicheSelector extends StatelessWidget {
  final List<(int, MarketNiche)> niches;
  final String? selectedId;
  final ValueChanged<String> onSelected;
  const ImobNicheSelector({super.key, required this.niches, required this.selectedId, required this.onSelected});

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final e in niches)
          ChoiceChip(
            avatar: e.$2.isEmFoco ? const Icon(Icons.star_rounded, size: 14, color: Color(0xFFF59E0B)) : null,
            label: Text(e.$2.name.isEmpty ? 'Sem nome' : e.$2.name),
            selected: selectedId == e.$2.id,
            onSelected: (_) => onSelected(e.$2.id),
            showCheckmark: false,
            selectedColor: kImobAccent.withValues(alpha: 0.2),
            backgroundColor: kAlnSurface,
            labelStyle: alnText(12, weight: FontWeight.w700),
            side: BorderSide(color: selectedId == e.$2.id ? kImobAccent : kAlnBorder),
          ),
      ]);
}

/// Bloco recolhível com título, botão "Editar" e conteúdo.
class ImobSection extends StatefulWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  /// Sem ação (null), o botão "Editar" não aparece.
  final VoidCallback? onEdit;
  final Widget child;
  final bool initiallyExpanded;
  const ImobSection({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onEdit,
    required this.child,
    this.initiallyExpanded = true,
  });

  @override
  State<ImobSection> createState() => _ImobSectionState();
}

class _ImobSectionState extends State<ImobSection> {
  late bool _open = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final color = widget.color;
    final onEdit = widget.onEdit;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(9),
              onTap: () => setState(() => _open = !_open),
              child: Row(children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(9)),
                  child: Icon(widget.icon, size: 17, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(widget.title, style: alnText(14.5, weight: FontWeight.w800)),
                    Text(widget.subtitle, style: alnText(11.5, color: kAlnTextSec)),
                  ]),
                ),
              ]),
            ),
          ),
          if (onEdit != null)
            TextButton.icon(
              onPressed: onEdit,
              icon: Icon(Icons.edit_outlined, size: 16, color: color),
              label: Text('Editar', style: alnText(12, weight: FontWeight.w700, color: color)),
            ),
          IconButton(
            tooltip: _open ? 'Recolher' : 'Expandir',
            onPressed: () => setState(() => _open = !_open),
            icon: Icon(_open ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, size: 22, color: kAlnTextSec),
          ),
        ]),
        if (_open) ...[
          const SizedBox(height: 12),
          widget.child,
        ],
      ]),
    );
  }
}

/// Pergunta → resposta (ou "Não preenchido").
class ImobQa extends StatelessWidget {
  final String question;
  final String answer;
  const ImobQa(this.question, this.answer, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(question, style: alnText(11.5, weight: FontWeight.w700, color: kAlnTextSec)),
          const SizedBox(height: 2),
          Text(
            answer.trim().isEmpty ? 'Não preenchido' : answer.trim(),
            style: alnText(13, color: answer.trim().isEmpty ? kAlnTextSec.withValues(alpha: 0.6) : Colors.white),
          ),
        ]),
      );
}

class ImobEmptyHint extends StatelessWidget {
  final String text;
  const ImobEmptyHint(this.text, {super.key});

  @override
  Widget build(BuildContext context) =>
      Text(text, style: alnText(12.5, color: kAlnTextSec.withValues(alpha: 0.8)));
}

/// Nicho em foco do mercado (só um por vez), ou null.
MarketNiche? imobFocusNiche(CompanyRow market) =>
    MarketStructuredData.fromDetails(companyRow(market['details'])).niches.where((n) => n.isEmFoco).firstOrNull;

/// Salva a lista inteira de nichos do mercado do ImobGrowth (mesmo formato do Playbook do Nicho).
/// Garante um único nicho em foco: se houver mais de um, fica o primeiro.
Future<void> saveImobNiches(WidgetRef ref, CompanyRow market, List<MarketNiche> niches) async {
  var focusSeen = false;
  final normalized = <MarketNiche>[];
  for (final n in niches) {
    if (n.isEmFoco && focusSeen) {
      normalized.add(n.copyWith(status: 'ativo'));
    } else {
      if (n.isEmFoco) focusSeen = true;
      normalized.add(n);
    }
  }
  final details = companyRow(market['details']);
  final structured = MarketStructuredData.fromDetails(details).copyWith(niches: normalized);
  await ref.read(marketRepositoryProvider).save({
    'id': market['id'],
    'revision': market['revision'] ?? 0,
    'name': market['name'],
    'status': market['status'] ?? 'ativo',
    'details': {...details, ...structured.toDetailsFields()},
  });
  ref.invalidate(businessMarketsProvider);
}

/// Faixa "min–max" com prefixo/sufixo; vazio vira "—".
String imobRange(String min, String max, {String prefix = '', String suffix = ''}) {
  final a = min.trim(), b = max.trim();
  if (a.isEmpty && b.isEmpty) return '—';
  if (a.isEmpty || b.isEmpty || a == b) return '$prefix${a.isEmpty ? b : a}$suffix';
  return '$prefix$a–$b$suffix';
}

Color imobScoreColor(int total) => total >= 40
    ? const Color(0xFF34D399)
    : total >= 30
        ? kImobAccent
        : total >= 20
            ? const Color(0xFFF59E0B)
            : total > 0
                ? const Color(0xFFF87171)
                : kAlnTextSec;

/// Anel com o Niche Score (de 50) e a classificação.
class ImobScoreRing extends StatelessWidget {
  final int total;
  final double size;
  final bool showLabel;
  const ImobScoreRing({super.key, required this.total, this.size = 86, this.showLabel = true});

  @override
  Widget build(BuildContext context) {
    final color = imobScoreColor(total);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        SizedBox.expand(
          child: CircularProgressIndicator(
            value: total / 50,
            strokeWidth: size / 11,
            backgroundColor: kAlnBorder,
            color: color,
          ),
        ),
        Column(mainAxisSize: MainAxisSize.min, children: [
          Text('$total', style: alnText(size * 0.26, weight: FontWeight.w900, color: color)),
          if (showLabel) Text(imobScoreLabel(total), style: alnText(size * 0.11, color: kAlnTextSec)),
        ]),
      ]),
    );
  }
}

/// Dados da infra ImobGrowth usados nos prompts de IA.
({String name, String mechanism, String offer, String niche}) watchImobInfraContext(WidgetRef ref,
    {String fallbackName = 'ImobGrowth'}) {
  final data = ref.watch(businessProvider).valueOrNull;
  final infra = data == null ? null : watchImobGrowthInfra(ref, data);
  final f = infra?.foundation.values ?? const <String, String>{};
  return (
    name: infra?.name ?? fallbackName,
    mechanism: f['mechanism'] ?? '',
    offer: f['offer_definition'] ?? '',
    niche: f['niche'] ?? '',
  );
}
