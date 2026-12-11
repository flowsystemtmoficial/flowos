import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/alinhamento_repository.dart';
import '../../data/triforce.dart';
import '../alinhamento_theme.dart';
import '../piramide_screen.dart' show brl;

const _kCorMenta = Color(0xFF10B981);
const _kCorCiano = Color(0xFF06B6D4);
const _kCorOuro = Color(0xFFF5C542);
const _kCorRoxo = Color(0xFF8B5CF6);
const _kCorLaranja = Color(0xFFF97316);

/// Card interativo que reproduz o framework "💰 Modelo de Dinheiro" (@gurisonhador)
/// Integrado ao Triforce com:
/// 1. "Qual é o valor da minha liberdade?" — Caderno com a Regra dos 13%
/// 2. Termômetro da Liberdade em Tempo Real (Patrimônio Alvo vs. Patrimônio Atual Real)
/// 3. Os 2 Sistemas: Árvore da Fortuna de Renda Passiva & Aumentar Rendimentos Ativos
/// 4. Os 4 Pilares do Patrimônio Líquido: Rendimentos, Poupança, Investimentos, Simplificação
class ModeloDinheiroCard extends ConsumerWidget {
  final ModeloDinheiroDados? dadosPrecarregados;
  final bool expandidoPorPadrao;

  const ModeloDinheiroCard({
    super.key,
    this.dadosPrecarregados,
    this.expandidoPorPadrao = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (dadosPrecarregados != null) {
      return _buildCard(context, ref, dadosPrecarregados!);
    }

    final asyncDados = ref.watch(modeloDinheiroProvider);

    return asyncDados.when(
      loading: () => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: kAlnBorder),
        ),
        child: const Center(
          child: CircularProgressIndicator(color: _kCorMenta),
        ),
      ),
      error: (e, _) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.redAccent),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Erro ao carregar Modelo de Dinheiro: $e',
                style: alnText(12, color: kAlnTextSec),
              ),
            ),
          ],
        ),
      ),
      data: (dados) => _buildCard(context, ref, dados),
    );
  }

  Widget _buildCard(BuildContext context, WidgetRef ref, ModeloDinheiroDados m) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0C1017),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _kCorMenta.withValues(alpha: 0.35), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: _kCorMenta.withValues(alpha: 0.08),
            blurRadius: 28,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Header Principal ──
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _kCorMenta.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _kCorMenta.withValues(alpha: 0.4)),
                  ),
                  child: const Text('💰', style: TextStyle(fontSize: 24)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              'Modelo de Dinheiro',
                              style: alnText(18, weight: FontWeight.w900, color: Colors.white),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: _kCorMenta.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: _kCorMenta.withValues(alpha: 0.3)),
                            ),
                            child: Text(
                              '@gurisonhador',
                              style: alnText(10, weight: FontWeight.bold, color: _kCorMenta),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Framework de Liberdade Financeira & Multiplicação do Império',
                        style: alnText(12, color: kAlnTextSec),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1, color: Color(0xFF1E293B)),

          // ── 1. Caderno: "Qual é o valor da minha liberdade?" ──
          Padding(
            padding: const EdgeInsets.all(20),
            child: _buildCadernoLiberdade(context, ref, m),
          ),

          // ── 2. Termômetro da Liberdade em Tempo Real ──
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: _buildTermometroReal(m),
          ),
        ],
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────────────
  // Caderno Verde / Menta: "Qual é o valor da minha liberdade?"
  // ────────────────────────────────────────────────────────────────────────────
  Widget _buildCadernoLiberdade(BuildContext context, WidgetRef ref, ModeloDinheiroDados m) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF06231A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.5), width: 1.8),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF10B981).withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Espirais do caderno (topo sutil)
          Positioned(
            top: 8,
            left: 16,
            right: 16,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(
                12,
                (i) => Container(
                  width: 6,
                  height: 10,
                  decoration: BoxDecoration(
                    color: const Color(0xFF041812),
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                  ),
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Post-it Amarelo Destacado com a pergunta central
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFBBF24),
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(2, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('📝', style: TextStyle(fontSize: 18)),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          m.perguntaCentral,
                          style: const TextStyle(
                            fontFamily: 'Caveat, Roboto, sans-serif',
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF1E1B18),
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Patrimônio Alvo
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF064E3B),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF34D399), width: 1.2),
                  ),
                  child: Row(
                    children: [
                      const Text('🎯', style: TextStyle(fontSize: 22)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Patrimônio Alvo',
                              style: alnText(12, weight: FontWeight.w700, color: const Color(0xFFA7F3D0)),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              brl(m.patrimonioAlvo),
                              style: alnText(22, weight: FontWeight.w900, color: const Color(0xFF34D399)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────────────
  // Termômetro da Liberdade em Tempo Real
  // ────────────────────────────────────────────────────────────────────────────
  Widget _buildTermometroReal(ModeloDinheiroDados m) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1424),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _kCorCiano.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Text('⚡', style: TextStyle(fontSize: 18)),
                  const SizedBox(width: 8),
                  Text('Termômetro da Liberdade Real', style: alnText(14, weight: FontWeight.w800, color: Colors.white)),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _kCorMenta.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _kCorMenta.withValues(alpha: 0.4)),
                ),
                child: Text(
                  '${m.progressoPct.toStringAsFixed(1)}% Conquistado',
                  style: alnText(12, weight: FontWeight.w900, color: _kCorMenta),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Barra de progresso vibrante
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: (m.progressoPct / 100.0).clamp(0.0, 1.0),
              minHeight: 12,
              backgroundColor: const Color(0xFF1E293B),
              valueColor: const AlwaysStoppedAnimation(_kCorMenta),
            ),
          ),

          const SizedBox(height: 16),

          // Grade de métricas
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              _buildMetricaItem(
                titulo: 'Patrimônio Atual Consolidado',
                valor: brl(m.patrimonioAtual),
                subtitulo: 'Contas, carteiras e aportes reais',
                cor: _kCorCiano,
                icone: Icons.account_balance_wallet_rounded,
              ),
              _buildMetricaItem(
                titulo: 'Faltam para Liberdade Total',
                valor: m.faltamParaLiberdade <= 0 ? 'LIVRE! 🎉' : brl(m.faltamParaLiberdade),
                subtitulo: m.faltamParaLiberdade <= 0 ? 'Patrimônio 100% autônomo' : 'Meta de acumulação restante',
                cor: m.faltamParaLiberdade <= 0 ? _kCorMenta : _kCorLaranja,
                icone: Icons.flag_rounded,
              ),
              _buildMetricaItem(
                titulo: 'Renda Passiva Gerada Hoje',
                valor: '${brl(m.rendaPassivaMensalAtual)} / mês',
                subtitulo: 'A ${m.taxaLiberdadePct}% a.a. sem tocar no principal',
                cor: _kCorOuro,
                icone: Icons.all_inclusive_rounded,
              ),
              _buildMetricaItem(
                titulo: 'Cobertura do seu Estilo de Vida',
                valor: '${m.coberturaLifestylePct.toStringAsFixed(1)}%',
                subtitulo: 'Do seu lifestyle atual de ${brl(m.lifestyleIdealMensal)}/mês',
                cor: _kCorRoxo,
                icone: Icons.shield_rounded,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricaItem({
    required String titulo,
    required String valor,
    required String subtitulo,
    required Color cor,
    required IconData icone,
  }) {
    return Container(
      width: 230,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF131B2E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cor.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icone, color: cor, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  titulo,
                  style: alnText(11, color: kAlnTextSec),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            valor,
            style: alnText(15, weight: FontWeight.w900, color: cor),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            subtitulo,
            style: alnText(10, color: kAlnTextSec.withValues(alpha: 0.8)),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
