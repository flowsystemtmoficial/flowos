import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/business.dart';
import '../data/imob_screen_export.dart' show imobPositioningExport, imobSheetPrice;
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'imob_ai_io_dialogs.dart' show imobLines;
import 'imob_epic_widgets.dart';
import 'imob_export_button.dart';
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_niche_common.dart';

const _kBrand = Color(0xFFA78BFA);
const _kManuals = Color(0xFF60A5FA);
const _kOffer = Color(0xFF34D399);
const _kPrice = Color(0xFFFBBF24);

/// Itens de cada manual mostrados na visão geral; o resto fica na tela Manuais.
const _kManualPreview = 3;

/// Triforce › Operação › Infraestruturas de IA › `<infra>` › Posicionamento › Visão geral
///
/// Junta marca, manuais e oferta numa tela só. Só lê: cada capítulo abre a tela onde o dado é
/// editado. Custo, margem e premissas ficam só na tela Oferta.
class InfraPositioningScreen extends ConsumerWidget {
  const InfraPositioningScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cfg = InfraWorkspaceScope.of(context);
    final business = ref.watch(businessProvider);
    final data = business.valueOrNull;
    final infra = data == null ? null : watchImobGrowthInfra(ref, data);

    Widget body;
    if (data == null && business.hasError) {
      body = Center(child: Text('Erro ao carregar: ${business.error}', style: alnText(13, color: Colors.redAccent)));
    } else if (data == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (infra == null) {
      body = const ImobWorkspaceGate();
    } else {
      // Mesmo critério das telas Marca e Oferta: a primeira em ordem de nome.
      final brands = data.brands.where((b) => b.infrastructureId == infra.id && b.status != 'arquivada').toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      final offers = data.offers.where((o) => o.infrastructureId == infra.id).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      body = _Content(
        infra: infra,
        brand: brands.firstOrNull,
        manual: data.manuals.where((m) => m.infrastructureId == infra.id).firstOrNull,
        offer: offers.firstOrNull,
      );
    }

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          Icon(Icons.track_changes_rounded, color: cfg.accent),
          const SizedBox(width: 10),
          Flexible(child: Text('${cfg.label} · Posicionamento', style: alnText(18, weight: FontWeight.w800))),
        ]),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            onPressed: () => ref.invalidate(businessProvider),
            icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec),
          ),
        ],
      ),
      body: body,
    );
  }
}

class _Content extends StatelessWidget {
  final BizInfra infra;
  final BizBrand? brand;
  final BizManual? manual;
  final BizOffer? offer;
  const _Content({required this.infra, required this.brand, required this.manual, required this.offer});

  @override
  Widget build(BuildContext context) {
    final cfg = InfraWorkspaceScope.of(context);
    final b = brand;
    final o = offer;
    final manuals = [
      ('Roteiro de vendas', imobLines(manual?.salesScript ?? '')),
      ('Plano de onboarding', imobLines(manual?.onboardingPlan ?? '')),
      ('Manual de suporte', imobLines(manual?.supportManual ?? '')),
      ('Checklist jurídico', imobLines(manual?.legalChecklist ?? '')),
    ];
    final price = o == null ? '' : imobSheetPrice(o);

    void open(String sub) => context.go('${cfg.basePath}/$sub');

    // Capítulo vazio não tem data.
    final brandDate = imobParseDate(b?.updatedAt);
    final manualDate = manuals.every((m) => m.$2.isEmpty) ? null : imobParseDate(manual?.updatedAt);
    final offerDate = imobParseDate(o?.updatedAt);
    final review = imobReview([
      (brandDate, 'Marca'),
      (manualDate, 'Manuais'),
      (offerDate, 'Oferta'),
    ], prefix: 'Última análise', empty: 'Sem data de análise registrada');

    // Etapas do posicionamento, na ordem do menu: (preenchida, o que falta, tela).
    final steps = [
      (
        b != null && b.masterMessage.trim().isNotEmpty && b.voiceTone.trim().isNotEmpty,
        'Definir a marca: mensagem-mestra e tom de voz',
        'marca',
      ),
      (manuals.every((m) => m.$2.isNotEmpty), 'Completar os 4 manuais', 'manuais'),
      (o != null && o.headline.isNotEmpty, 'Escrever a promessa da oferta', 'oferta'),
      (o != null && o.deliverables.isNotEmpty, 'Listar o que está incluído na oferta', 'oferta'),
      (price.isNotEmpty && (o?.guarantee.isNotEmpty ?? false), 'Definir preço e garantia', 'oferta'),
    ];
    final missing = steps.where((s) => !s.$1).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (review.overdue) ...[
              imobOverdueNotice(
                'Posicionamento com mais de 6 meses',
                'Venceu em ${imobBrDate(review.due!)}. Revise marca, manuais e oferta.',
              ),
              const SizedBox(height: 16),
            ],
            _hero(cfg, review.label, steps.length - missing.length, steps.length),
            const SizedBox(height: 16),
            _strategicLine(price),
            const SizedBox(height: 24),
            ImobChapter(
              number: 1,
              title: 'Marca',
              subtitle: imobDated((b?.name.isNotEmpty ?? false) ? b!.name : 'Quem é e como fala', brandDate),
              color: _kBrand,
              editLabel: 'Abrir',
              onEdit: () => open('marca'),
              child: b == null ? const ImobEmptyHint('Marca ainda não definida.') : _brand(b),
            ),
            ImobChapter(
              number: 2,
              title: 'Manuais',
              subtitle: imobDated('Vendas, onboarding, suporte e jurídico', manualDate),
              color: _kManuals,
              editLabel: 'Abrir',
              onEdit: () => open('manuais'),
              child: imobGrid([
                for (final (title, lines) in manuals)
                  imobFieldsCard(_kManuals, title, [
                    (
                      '',
                      lines.isEmpty
                          ? 'Ainda não preenchido.'
                          : [
                              for (final l in lines.take(_kManualPreview)) '• $l',
                              if (lines.length > _kManualPreview) '+ ${lines.length - _kManualPreview} itens',
                            ].join('\n'),
                    ),
                  ]),
              ]),
            ),
            ImobChapter(
              number: 3,
              title: 'Oferta',
              subtitle: imobDated('O que o cliente vê', offerDate),
              color: _kOffer,
              editLabel: 'Abrir',
              onEdit: () => open('oferta'),
              child: o == null ? const ImobEmptyHint('Oferta ainda não criada.') : _offer(o, price),
            ),
            if (missing.isNotEmpty) ...[
              Text('Próximos passos', style: alnText(20, weight: FontWeight.w900)),
              const SizedBox(height: 10),
              for (final s in missing)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: kAlnSurface,
                    borderRadius: BorderRadius.circular(12),
                    child: ListTile(
                      leading: Icon(Icons.radio_button_unchecked_rounded, color: cfg.accent),
                      title: Text(s.$2, style: alnText(13.5, weight: FontWeight.w700)),
                      trailing: const Icon(Icons.chevron_right_rounded, color: kAlnTextSec),
                      onTap: () => open(s.$3),
                    ),
                  ),
                ),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _hero(InfraWorkspaceConfig cfg, String lastLabel, int filled, int total) {
    final promise = (offer?.headline.trim().isNotEmpty ?? false) ? offer!.headline : (brand?.masterMessage ?? '');
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: imobPanel(cfg.accent),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 24,
        runSpacing: 18,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              imobLabel('Visão estratégica do posicionamento', cfg.accent),
              const SizedBox(height: 8),
              Text(
                promise.trim().isEmpty ? 'A promessa ainda não foi escrita.' : promise.trim(),
                style: alnText(22, weight: FontWeight.w900).copyWith(height: 1.25),
              ),
              const SizedBox(height: 10),
              imobReviewLine(lastLabel),
              const SizedBox(height: 14),
              ImobDocExportButton(doc: imobPositioningExport(infra, brand, manual, offer, label: cfg.label)),
            ]),
          ),
          ImobProgressRing(
            filled: filled,
            total: total,
            caption: 'definido',
            colors: [cfg.accent, _kBrand],
          ),
        ],
      ),
    );
  }

  /// Para quem, o que dói, o que se promete, por quanto e com que garantia, só com o que está salvo;
  /// o que falta aparece como lacuna.
  Widget _strategicLine(String price) {
    TextSpan part(String? value, String gap, Color color) {
      // Sem o ponto final do texto salvo, para a frase não ganhar pontuação dobrada.
      final text = (value ?? '').trim().replaceAll(RegExp(r'[.;]+$'), '');
      final ok = text.isNotEmpty;
      return TextSpan(
        text: ok ? text : '[$gap]',
        style: TextStyle(
          color: ok ? color : kAlnTextSec,
          fontWeight: FontWeight.w900,
          fontStyle: ok ? FontStyle.normal : FontStyle.italic,
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: imobPanel(_kPrice),
      child: Text.rich(
        TextSpan(children: [
          const TextSpan(text: 'Para '),
          part(offer?.offerTarget, 'público a definir', _kBrand),
          const TextSpan(text: ', que sofre com '),
          part(offer?.offerProblem, 'problema a definir', const Color(0xFFF87171)),
          const TextSpan(text: ', a '),
          part(brand?.name, 'marca a definir', _kBrand),
          const TextSpan(text: ' promete '),
          part(offer?.headline, 'promessa a escrever', _kOffer),
          const TextSpan(text: ', por '),
          part(price, 'preço a definir', _kPrice),
          const TextSpan(text: ', com '),
          part(offer?.guarantee, 'garantia a definir', _kOffer),
          const TextSpan(text: '.'),
        ]),
        style: alnText(16).copyWith(height: 1.6),
      ),
    );
  }

  Widget _brand(BizBrand b) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        imobGrid([
          for (final (title, text) in [
            ('Mensagem-mestra', b.masterMessage),
            ('Mensagem comercial', b.commercialMessage),
            ('Tom de voz', b.voiceTone),
            ('Personalidade', b.personality),
            ('Palavras a usar', b.keywords),
            ('Palavras a evitar', b.avoidTerms),
          ])
            if (text.trim().isNotEmpty) imobFieldsCard(_kBrand, title, [('', text)]),
        ]),
      ]);

  Widget _offer(BizOffer o, String price) => imobGrid([
        for (final (title, text) in [
          ('Para quem é', [o.offerTarget, o.offerProblem].where((s) => s.isNotEmpty).join('\n\n')),
          ('A promessa', [o.headline, o.differentiator].where((s) => s.isNotEmpty).join('\n\n')),
          ('O que está incluído', o.sheetItems.map((i) => '• $i').join('\n')),
          ('Preço e garantia', [price, o.guarantee].where((s) => s.isNotEmpty).join('\n\n')),
          ('Como começar', o.howToStart.map((i) => '• $i').join('\n')),
        ])
          if (text.trim().isNotEmpty) imobFieldsCard(_kOffer, title, [('', text)]),
      ]);
}
