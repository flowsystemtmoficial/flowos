import 'package:flutter/material.dart';
import '../data/business_foundation.dart';
import 'alinhamento_theme.dart';
import 'business_forms.dart' show bizField;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/business.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import 'aln_page_widgets.dart' show alnInputDecoration;

class BizFoundationDraft {
  final Map<String, TextEditingController> controllers;
  String? connectedOfferId;

  BizFoundationDraft(BizFoundation? foundation, {String? initialOfferId})
    : controllers = {
        for (final field in businessFoundationFields)
          field: TextEditingController(text: foundation?.values[field] ?? ''),
      },
      connectedOfferId = initialOfferId ?? foundation?.values['connected_offer_id'];

  Map<String, String> toJson() => {
    for (final entry in controllers.entries) entry.key: entry.value.text.trim(),
    if (connectedOfferId != null && connectedOfferId!.isNotEmpty)
      'connected_offer_id': connectedOfferId!,
  };

  void dispose() {
    for (final controller in controllers.values) {
      controller.dispose();
    }
  }
}

class BizFoundationFields extends ConsumerStatefulWidget {
  final BizFoundationDraft draft;
  const BizFoundationFields({super.key, required this.draft});

  @override
  ConsumerState<BizFoundationFields> createState() => _BizFoundationFieldsState();
}

class _BizFoundationFieldsState extends ConsumerState<BizFoundationFields> {
  bool _customMarket = false;
  bool _customNiche = false;

  @override
  Widget build(BuildContext context) {
    final asyncMarkets = ref.watch(businessMarketsProvider);
    final marketsData = asyncMarkets.valueOrNull;
    final marketRows = marketsData != null
        ? companyRows(marketsData['markets'])
        : <CompanyRow>[];

    final marketNames = <String>[];
    final marketNichesMap = <String, List<String>>{};
    final nicheIdByName = <String, String>{};

    for (final row in marketRows) {
      final name = '${row['name'] ?? ''}'.trim();
      if (name.isEmpty) continue;
      marketNames.add(name);
      final details = row['details'] is Map ? (row['details'] as Map) : const {};
      final structured = MarketStructuredData.fromDetails(details);
      final niches = <String>[];
      for (final n in structured.niches) {
        final nName = n.name.trim();
        if (nName.isNotEmpty) {
          niches.add(nName);
          nicheIdByName[nName.toLowerCase()] = n.id;
        }
      }
      marketNichesMap[name] = niches.toSet().toList();
    }

    final marketCtrl = widget.draft.controllers['market']!;
    final nicheCtrl = widget.draft.controllers['niche']!;

    final currentMarket = marketCtrl.text.trim();
    final currentNiche = nicheCtrl.text.trim();

    final allMarketOptions = [...marketNames];
    if (currentMarket.isNotEmpty && !allMarketOptions.contains(currentMarket)) {
      allMarketOptions.insert(0, currentMarket);
    }

    final availableNiches = marketNichesMap[currentMarket] ?? <String>[];
    final allNicheOptions = [...availableNiches];
    if (currentNiche.isNotEmpty && !allNicheOptions.contains(currentNiche)) {
      allNicheOptions.insert(0, currentNiche);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. MERCADO (Seleção de acordo com Mercados cadastrados)
        if (!_customMarket && allMarketOptions.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DropdownButtonFormField<String>(
              initialValue: allMarketOptions.contains(currentMarket)
                  ? currentMarket
                  : null,
              isExpanded: true,
              dropdownColor: kAlnSurfaceAlt,
              style: alnText(14),
              decoration: alnInputDecoration(
                label: '1. Mercado',
                hint: 'Selecione o mercado da stack',
              ),
              items: [
                for (final m in allMarketOptions)
                  DropdownMenuItem(
                    value: m,
                    child: Text(m, style: alnText(14, weight: FontWeight.w600)),
                  ),
                DropdownMenuItem(
                  value: '__custom__',
                  child: Row(
                    children: [
                      const Icon(Icons.edit_note_rounded, size: 16, color: kAlnPrimary),
                      const SizedBox(width: 8),
                      Text(
                        '+ Digitar outro mercado...',
                        style: alnText(13, color: kAlnPrimary, weight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
              onChanged: (val) {
                if (val == '__custom__') {
                  setState(() {
                    _customMarket = true;
                    marketCtrl.text = '';
                  });
                } else if (val != null) {
                  setState(() {
                    marketCtrl.text = val;
                    _customNiche = false;
                    final niches = marketNichesMap[val] ?? [];
                    if (niches.isNotEmpty && !niches.contains(nicheCtrl.text.trim())) {
                      nicheCtrl.text = niches.first;
                    }
                  });
                }
              },
              validator: (v) => (marketCtrl.text.trim().isEmpty)
                  ? 'Selecione ou informe o mercado.'
                  : null,
            ),
          ),
        ] else ...[
          Stack(
            alignment: Alignment.centerRight,
            children: [
              bizField(
                marketCtrl,
                '1. Mercado',
                hint: 'Ex.: Saúde e bem-estar',
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Preencha o mercado para continuar.'
                    : null,
              ),
              if (allMarketOptions.isNotEmpty)
                Positioned(
                  right: 8,
                  top: 8,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _customMarket = false),
                    icon: const Icon(Icons.list_alt_rounded, size: 14),
                    label: const Text('Selecionar da lista'),
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  ),
                ),
            ],
          ),
        ],

        // 2. NICHO (Seleção de acordo com o Mercado selecionado)
        if (!_customNiche && allNicheOptions.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DropdownButtonFormField<String>(
              initialValue: allNicheOptions.contains(currentNiche)
                  ? currentNiche
                  : null,
              isExpanded: true,
              dropdownColor: kAlnSurfaceAlt,
              style: alnText(14),
              decoration: alnInputDecoration(
                label: '2. Nicho',
                hint: currentMarket.isNotEmpty
                    ? 'Selecione o nicho em $currentMarket'
                    : 'Selecione o nicho',
              ),
              items: [
                for (final n in allNicheOptions)
                  DropdownMenuItem(
                    value: n,
                    child: Text(n, style: alnText(14, weight: FontWeight.w600)),
                  ),
                DropdownMenuItem(
                  value: '__custom__',
                  child: Row(
                    children: [
                      const Icon(Icons.add_circle_outline_rounded, size: 16, color: kAlnPrimary),
                      const SizedBox(width: 8),
                      Text(
                        '+ Digitar novo nicho...',
                        style: alnText(13, color: kAlnPrimary, weight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
              onChanged: (val) {
                if (val == '__custom__') {
                  setState(() {
                    _customNiche = true;
                    nicheCtrl.text = '';
                  });
                } else if (val != null) {
                  setState(() => nicheCtrl.text = val);
                }
              },
              validator: (v) => (nicheCtrl.text.trim().isEmpty)
                  ? 'Selecione ou informe o nicho.'
                  : null,
            ),
          ),
        ] else ...[
          Stack(
            alignment: Alignment.centerRight,
            children: [
              bizField(
                nicheCtrl,
                '2. Nicho',
                hint: 'Ex.: Clínicas Odontológicas',
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Preencha o nicho para continuar.'
                    : null,
              ),
              if (allNicheOptions.isNotEmpty)
                Positioned(
                  right: 8,
                  top: 8,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _customNiche = false),
                    icon: const Icon(Icons.list_alt_rounded, size: 14),
                    label: const Text('Selecionar da lista'),
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  ),
                ),
            ],
          ),
        ],

        const SizedBox(height: 12),

        // 3. OFERTA COMERCIAL CONECTADA
        Consumer(
          builder: (context, ref, _) {
            final bizAsync = ref.watch(businessProvider);
            final rawOffers = bizAsync.valueOrNull?.offers ?? [];
            final offers = <BizOffer>[];
            final seenOfferIds = <String>{};
            for (final o in rawOffers) {
              if (seenOfferIds.add(o.id)) {
                offers.add(o);
              }
            }
            final currentOfferId = widget.draft.connectedOfferId;
            final isOfferValid = currentOfferId != null && offers.any((o) => o.id == currentOfferId);

            return DropdownButtonFormField<String?>(
              initialValue: isOfferValid ? currentOfferId : null,
              isExpanded: true,
              dropdownColor: kAlnSurfaceAlt,
              style: alnText(14),
              decoration: alnInputDecoration(
                label: '3. Oferta Comercial Conectada',
                hint: 'Selecione a oferta vinculada a esta stack',
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Nenhuma oferta conectada (Geral)'),
                ),
                for (final offer in offers)
                  DropdownMenuItem<String?>(
                    value: offer.id,
                    child: Row(
                      children: [
                        const Icon(Icons.diamond_rounded, size: 15, color: Color(0xFF10B981)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            offer.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: alnText(13.5, weight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                DropdownMenuItem<String?>(
                  value: '__nova_oferta__',
                  child: Row(
                    children: [
                      const Icon(Icons.add_circle_outline_rounded, size: 16, color: Color(0xFF10B981)),
                      const SizedBox(width: 8),
                      Text(
                        '+ Criar nova oferta comercial...',
                        style: alnText(13, color: const Color(0xFF10B981), weight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
              onChanged: (val) {
                if (val == '__nova_oferta__') {
                  context.push('/alinhamento/business/oferta/nova');
                } else {
                  setState(() => widget.draft.connectedOfferId = val);
                }
              },
            );
          },
        ),

        // 4. ATALHO: PLAYBOOK AI-FIRST DO NICHO
        if (currentNiche.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1E1B4B), Color(0xFF0F1420)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6366F1).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.auto_stories_rounded, color: Color(0xFF818CF8), size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Playbook AI-First deste Nicho',
                        style: alnText(12.5, weight: FontWeight.w700, color: Colors.white),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Acesse os 7 capítulos compilados com pesquisa, gaps e ofertas.',
                        style: alnText(11, color: kAlnTextSec),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF6366F1),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 13),
                  label: const Text('Ver Playbook', style: TextStyle(fontSize: 11.5)),
                  onPressed: () {
                    final nId = nicheIdByName[currentNiche.toLowerCase()] ?? currentNiche;
                    context.go('/alinhamento/business?aba=14&nicheId=$nId');
                  },
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class BizFoundationSummary extends StatelessWidget {
  final BizFoundation foundation;
  const BizFoundationSummary({super.key, required this.foundation});
  @override
  Widget build(BuildContext context) => ExpansionTile(
    tilePadding: EdgeInsets.zero,
    title: Text(
      'Mercado → Nicho → Dores → Mecanismo → Oferta',
      style: alnText(12, weight: FontWeight.w700),
    ),
    subtitle: Text(
      foundation.complete
          ? 'Base estratégica definida'
          : 'Complete a base estratégica em Editar',
      style: alnText(
        11,
        color: foundation.complete ? const Color(0xFF34D399) : kAlnGold,
      ),
    ),
    children: [
      for (var i = 0; i < businessFoundationFields.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '${i + 1}. ${businessFoundationLabels[i]}\n${foundation.values[businessFoundationFields[i]]!.isEmpty ? 'Ainda não definido' : foundation.values[businessFoundationFields[i]]}',
              style: alnText(12, color: kAlnTextSec),
            ),
          ),
        ),
    ],
  );
}
