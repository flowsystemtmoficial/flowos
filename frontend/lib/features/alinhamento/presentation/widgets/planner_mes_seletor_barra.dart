import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/alinhamento_repository.dart' show mesSelecionadoPlannerProvider, plannerFinanceiroProvider;
import '../alinhamento_theme.dart';
import '../services/planner_financeiro_pdf_service.dart';

const _kMesesNomes = [
  'Janeiro',
  'Fevereiro',
  'Março',
  'Abril',
  'Maio',
  'Junho',
  'Julho',
  'Agosto',
  'Setembro',
  'Outubro',
  'Novembro',
  'Dezembro',
];

const _kMesesAbrev = [
  'Jan',
  'Fev',
  'Mar',
  'Abr',
  'Mai',
  'Jun',
  'Jul',
  'Ago',
  'Set',
  'Out',
  'Nov',
  'Dez',
];

/// Barra interativa de navegação e seleção de mês do Planner Financeiro.
class PlannerMesSeletorBarra extends ConsumerWidget {
  const PlannerMesSeletorBarra({super.key});

  static String _mesAtualStr() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }

  static String _formatarMesExtenso(String yyyyMm) {
    final partes = yyyyMm.split('-');
    if (partes.length < 2) return yyyyMm;
    final ano = int.tryParse(partes[0]) ?? DateTime.now().year;
    final mes = int.tryParse(partes[1]) ?? 1;
    final nomeMes = (mes >= 1 && mes <= 12) ? _kMesesNomes[mes - 1] : 'Mês $mes';
    return '$nomeMes de $ano';
  }

  static String _mudarMes(String yyyyMm, int delta) {
    final partes = yyyyMm.split('-');
    final ano = int.tryParse(partes[0]) ?? DateTime.now().year;
    final mes = int.tryParse(partes[1]) ?? 1;

    var novoAno = ano;
    var novoMes = mes + delta;
    while (novoMes > 12) {
      novoMes -= 12;
      novoAno += 1;
    }
    while (novoMes < 1) {
      novoMes += 12;
      novoAno -= 1;
    }

    return '$novoAno-${novoMes.toString().padLeft(2, '0')}';
  }

  void _abrirSeletorMes(BuildContext context, WidgetRef ref, String mesAtivo) {
    final partes = mesAtivo.split('-');
    final anoInicial = int.tryParse(partes[0]) ?? DateTime.now().year;
    final mesInicial = int.tryParse(partes[1]) ?? 1;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return _ModalSeletorMes(
          anoInicial: anoInicial,
          mesInicial: mesInicial,
          onSelecionar: (novoMes) {
            ref.read(mesSelecionadoPlannerProvider.notifier).state = novoMes;
            ref.invalidate(plannerFinanceiroProvider);
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mesAtivo = ref.watch(mesSelecionadoPlannerProvider);
    final mesSistema = _mesAtualStr();
    final ehMesAtual = mesAtivo == mesSistema;
    final textoExtenso = _formatarMesExtenso(mesAtivo);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          // Botão Anterior
          IconButton(
            tooltip: 'Mês anterior',
            icon: const Icon(Icons.chevron_left_rounded, size: 22, color: Colors.white70),
            splashRadius: 20,
            onPressed: () {
              final novo = _mudarMes(mesAtivo, -1);
              ref.read(mesSelecionadoPlannerProvider.notifier).state = novo;
              ref.invalidate(plannerFinanceiroProvider);
            },
          ),

          // Centro: Mês & Ano clicável com dropdown
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _abrirSeletorMes(context, ref, mesAtivo),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.calendar_month_rounded, size: 16, color: Color(0xFF8B5CF6)),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        textoExtenso,
                        style: alnText(15, weight: FontWeight.w800, color: Colors.white),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: Colors.white54),

                    // Chip "Mês Atual" se não for o mês corrente
                    if (!ehMesAtual) ...[
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () {
                          ref.read(mesSelecionadoPlannerProvider.notifier).state = mesSistema;
                          ref.invalidate(plannerFinanceiroProvider);
                        },
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.replay_rounded, size: 11, color: Color(0xFF10B981)),
                              const SizedBox(width: 4),
                              Text(
                                'Voltar para hoje',
                                style: alnText(10, weight: FontWeight.w700, color: const Color(0xFF10B981)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // Botão Próximo
          IconButton(
            tooltip: 'Próximo mês',
            icon: const Icon(Icons.chevron_right_rounded, size: 22, color: Colors.white70),
            splashRadius: 20,
            onPressed: () {
              final novo = _mudarMes(mesAtivo, 1);
              ref.read(mesSelecionadoPlannerProvider.notifier).state = novo;
              ref.invalidate(plannerFinanceiroProvider);
            },
          ),
          const SizedBox(width: 4),
          Tooltip(
            message: 'Exportar relatório financeiro do mês em PDF',
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => PlannerFinanceiroPdfService.gerarRelatorio(context, ref),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.picture_as_pdf_rounded, size: 16, color: Color(0xFF8B5CF6)),
                    const SizedBox(width: 6),
                    Text(
                      'PDF',
                      style: alnText(12, weight: FontWeight.w800, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Modal elegante para escolher o mês e o ano diretamente em uma grade.
class _ModalSeletorMes extends StatefulWidget {
  final int anoInicial;
  final int mesInicial;
  final ValueChanged<String> onSelecionar;

  const _ModalSeletorMes({
    required this.anoInicial,
    required this.mesInicial,
    required this.onSelecionar,
  });

  @override
  State<_ModalSeletorMes> createState() => _ModalSeletorMesState();
}

class _ModalSeletorMesState extends State<_ModalSeletorMes> {
  late int _ano = widget.anoInicial;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final anoAtualSistema = now.year;
    final mesAtualSistema = now.month;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      decoration: BoxDecoration(
        color: kAlnSurfaceAlt,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: kAlnBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 24,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Pílula superior
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 14),

          // Título e Seletor de Ano
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Mês de Referência', style: alnText(16, weight: FontWeight.w800)),

              // Navegação do Ano
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left_rounded, size: 18),
                      splashRadius: 16,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                      onPressed: () => setState(() => _ano -= 1),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text('$_ano', style: alnText(14, weight: FontWeight.w800)),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right_rounded, size: 18),
                      splashRadius: 16,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                      onPressed: () => setState(() => _ano += 1),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Grade 4x3 de Meses
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1.8,
            ),
            itemCount: 12,
            itemBuilder: (ctx, idx) {
              final mesNum = idx + 1;
              final ehSelecionado = _ano == widget.anoInicial && mesNum == widget.mesInicial;
              final ehHoje = _ano == anoAtualSistema && mesNum == mesAtualSistema;

              Color bgCor = Colors.white.withValues(alpha: 0.03);
              Border border = Border.all(color: Colors.white.withValues(alpha: 0.06));
              Color textoCor = Colors.white70;

              if (ehSelecionado) {
                bgCor = const Color(0xFF8B5CF6).withValues(alpha: 0.25);
                border = Border.all(color: const Color(0xFF8B5CF6));
                textoCor = Colors.white;
              } else if (ehHoje) {
                border = Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.5));
                textoCor = const Color(0xFF10B981);
              }

              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  final novoMes = '$_ano-${mesNum.toString().padLeft(2, '0')}';
                  widget.onSelecionar(novoMes);
                  Navigator.pop(ctx);
                },
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: bgCor,
                    borderRadius: BorderRadius.circular(10),
                    border: border,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _kMesesAbrev[idx],
                        style: alnText(
                          13,
                          weight: ehSelecionado ? FontWeight.w800 : FontWeight.w600,
                          color: textoCor,
                        ),
                      ),
                      if (ehHoje) ...[
                        const SizedBox(height: 1),
                        Text(
                          'atual',
                          style: alnText(9, weight: FontWeight.w700, color: const Color(0xFF10B981)),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 16),

          // Botão Rápido para o Mês Atual
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white70,
                side: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                final mesSistema = '$anoAtualSistema-${mesAtualSistema.toString().padLeft(2, '0')}';
                widget.onSelecionar(mesSistema);
                Navigator.pop(context);
              },
              icon: const Icon(Icons.today_rounded, size: 16, color: Color(0xFF10B981)),
              label: Text('Ir para o mês atual (${_kMesesNomes[mesAtualSistema - 1]} $anoAtualSistema)', style: alnText(12.5)),
            ),
          ),
        ],
      ),
    );
  }
}
