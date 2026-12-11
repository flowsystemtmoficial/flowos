import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/alinhamento_repository.dart';
import '../data/triforce.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show invalidarVida;
import 'widgets/modelo_dinheiro_card.dart';
import 'widgets/decisao_financeira_card.dart';

const _kCorOuro = Color(0xFFF5C542);
const _kCorDeclaracao = Color(0xFF8B5CF6);
const _kCorAfirmacao = Color(0xFF06B6D4);
const _kCorBigMoney = Color(0xFF06B6D4);
const _kCorGoodMoney = Color(0xFFF5C542);
const _kCorDistracao = Color(0xFFEF4444);

/// Tela completa: Lei da Atração & Manifestação da Liberdade Financeira dentro do Triforce
/// Contempla:
/// 1. O processo de manifestação P-S-A = R e o modelo financeiro
/// 2. O Manifesto da Liberdade Financeira (Big Money, Good Money e o Exército de Soldados)
/// 3. O duelo Afirmação vs. Declaração e os 3 Níveis de Riqueza (ALL IN)
/// 4. O ritual diário de declarações formais de poder.
class LeiDaAtracaoScreen extends ConsumerStatefulWidget {
  const LeiDaAtracaoScreen({super.key});

  @override
  ConsumerState<LeiDaAtracaoScreen> createState() => _LeiDaAtracaoScreenState();
}

class _LeiDaAtracaoScreenState extends ConsumerState<LeiDaAtracaoScreen> {
  int _abaAtiva = 0; // 0: Manifestação & Liberdade, 1: Afirmação vs Declaração, 2: Minhas Declarações

  Future<void> _recitar(DeclaracaoItem item) async {
    await ref.read(alinhamentoRepositoryProvider).recitarDeclaracao(item.id);
    ref.invalidate(leiAtracaoProvider);
    invalidarVida(ref);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.bolt, color: _kCorOuro, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Declaração emitida formalmente! Streak: ${item.recitadoHoje ? item.streakDias : item.streakDias + 1} dias incondicionais ⚡',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF1B1E2B),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: _kCorOuro),
          ),
        ),
      );
    }
  }

  void _dialogNovaDeclaracao({DeclaracaoItem? item}) {
    showDialog(
      context: context,
      builder: (_) => _DialogEditarDeclaracao(item: item),
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncDados = ref.watch(leiAtracaoProvider);

    return AlnScaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: _kCorOuro.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _kCorOuro.withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.auto_awesome, color: _kCorOuro, size: 18),
            ),
            const SizedBox(width: 10),
            Text('Lei da Atração · Triforce', style: alnText(18, weight: FontWeight.w800)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Nova Declaração',
            icon: const Icon(Icons.add_circle_outline, color: _kCorOuro),
            onPressed: () => _dialogNovaDeclaracao(),
          ),
        ],
      ),
      body: asyncDados.when(
        loading: () => const Center(child: CircularProgressIndicator(color: _kCorOuro)),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Erro ao carregar dados: $e', style: alnText(13, color: kAlnTextSec)),
          ),
        ),
        data: (dados) => RefreshIndicator(
          color: _kCorOuro,
          onRefresh: () async => ref.invalidate(leiAtracaoProvider),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
            children: [
              AlnCentro(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Banner Citação Magna (Princípio Supremo de Compromisso)
                    _bannerCitacaoMagna(dados.citacaoMagna),
                    const SizedBox(height: 16),

                    // KPIs rápidos
                    _kpisRow(dados),
                    const SizedBox(height: 16),

                    // Seletor de Abas
                    _seletorAbas(),
                    const SizedBox(height: 16),

                    if (_abaAtiva == 0) ...[
                      // Seção 1: Processo de Manifestação P-S-A = R & Manifesto da Liberdade Financeira
                      _secaoProcessoManifestacao(dados.processoManifestacao),
                      const SizedBox(height: 20),
                      _secaoManifestoLiberdade(dados.manifestoLiberdade),
                      const SizedBox(height: 20),
                      ModeloDinheiroCard(dadosPrecarregados: dados.modeloDinheiro),
                      const SizedBox(height: 20),
                    ] else if (_abaAtiva == 1) ...[
                      // Seção 2: Modelo de Dinheiro & Decisão Financeira (@gurisonhador)
                      ModeloDinheiroCard(dadosPrecarregados: dados.modeloDinheiro),
                      const SizedBox(height: 20),
                      const DecisaoFinanceiraCard(),
                      const SizedBox(height: 20),
                    ] else if (_abaAtiva == 2) ...[
                      // Seção 3: Comparativo Afirmação vs Declaração & 3 Níveis de Riqueza
                      _secaoComparativo(dados),
                      const SizedBox(height: 20),
                      _secaoNiveisRiqueza(dados),
                      const SizedBox(height: 20),
                    ] else ...[
                      // Seção 4: Rituais e Lista de Declarações
                      _secaoDeclaracoes(dados),
                      const SizedBox(height: 20),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bannerCitacaoMagna(String citacao) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _kCorOuro.withValues(alpha: 0.18),
            const Color(0xFF1B1E2B),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kCorOuro.withValues(alpha: 0.4), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: _kCorOuro.withValues(alpha: 0.1),
            blurRadius: 20,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.format_quote, color: _kCorOuro, size: 24),
              const SizedBox(width: 8),
              Text(
                'PRINCÍPIO SUPREMO DE COMPROMISSO',
                style: alnText(11, weight: FontWeight.w900, color: _kCorOuro, spacing: 1.2),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '"$citacao"',
            style: alnText(15.5, weight: FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 8),
          const Text(
            'Dedicar-se sem restrições. Dar 100% de tudo o que se tem. O fracasso não é uma opção.',
            style: TextStyle(fontSize: 12, color: Colors.white70, fontStyle: FontStyle.italic),
          ),
        ],
      ),
    );
  }

  Widget _kpisRow(LeiAtracaoDados dados) {
    return LayoutBuilder(
      builder: (ctx, constraints) {
        final w = constraints.maxWidth;
        final colunas = w > 600 ? 3 : 1;
        final largura = (w - (colunas - 1) * 10) / colunas;

        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _kpiCard(
              largura: largura,
              titulo: 'Declarações Ativas',
              valor: '${dados.totalDeclaracoes}',
              subtitulo: '${dados.totalRecitadasHoje} emitidas hoje',
              icone: Icons.record_voice_over,
              cor: _kCorDeclaracao,
            ),
            _kpiCard(
              largura: largura,
              titulo: 'Recitação Hoje',
              valor: dados.totalRecitadasHoje > 0 ? 'Concluída ⚡' : 'Pendente ⏳',
              subtitulo: dados.totalRecitadasHoje > 0 ? 'Energia emitida' : 'Pratique sua declaração',
              icone: dados.totalRecitadasHoje > 0 ? Icons.check_circle : Icons.hourglass_top,
              cor: dados.totalRecitadasHoje > 0 ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
            ),
            _kpiCard(
              largura: largura,
              titulo: 'Maior Streak Incondicional',
              valor: '${dados.maiorStreak} dias',
              subtitulo: 'Consistência diária',
              icone: Icons.local_fire_department,
              cor: _kCorOuro,
            ),
          ],
        );
      },
    );
  }

  Widget _kpiCard({
    required double largura,
    required String titulo,
    required String valor,
    required String subtitulo,
    required IconData icone,
    required Color cor,
  }) {
    return Container(
      width: largura,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF181A24),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cor.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icone, color: cor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.6), fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 2),
                Text(
                  valor,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                Text(
                  subtitulo,
                  style: TextStyle(fontSize: 10, color: cor.withValues(alpha: 0.8)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _seletorAbas() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF181A24),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: LayoutBuilder(
        builder: (ctx, constraints) {
          final isNarrow = constraints.maxWidth < 600;
          if (isNarrow) {
            return Column(
              children: [
                _abaBotao(0, '🧠 Manifestação & Liberdade'),
                const SizedBox(height: 4),
                _abaBotao(1, '💰 Modelo de Dinheiro'),
                const SizedBox(height: 4),
                _abaBotao(2, '📖 Afirmação vs. Declaração'),
                const SizedBox(height: 4),
                _abaBotao(3, '⚡ Minhas Declarações'),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: _abaBotao(0, '🧠 Manifestação')),
              Expanded(child: _abaBotao(1, '💰 Modelo Dinheiro')),
              Expanded(child: _abaBotao(2, '📖 Afirmação/Declaração')),
              Expanded(child: _abaBotao(3, '⚡ Declarações')),
            ],
          );
        },
      ),
    );
  }

  Widget _abaBotao(int index, String label) {
    final sel = _abaAtiva == index;
    return InkWell(
      onTap: () => setState(() => _abaAtiva = index),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: sel ? _kCorOuro.withValues(alpha: 0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: sel ? _kCorOuro.withValues(alpha: 0.4) : Colors.transparent),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: sel ? FontWeight.bold : FontWeight.w500,
            color: sel ? Colors.white : Colors.white60,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  // ── SEÇÃO 1: Processo de Manifestação P-S-A = R ──
  Widget _secaoProcessoManifestacao(ProcessoManifestacao proc) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF14161F),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _kCorOuro.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.psychology_rounded, color: _kCorOuro, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(proc.titulo, style: alnText(16, weight: FontWeight.w800)),
                    Text(
                      proc.lema,
                      style: alnText(12, color: _kCorOuro.withValues(alpha: 0.9)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Grade visual dos 4 passos P ➔ S ➔ A = R
          LayoutBuilder(
            builder: (ctx, constraints) {
              final w = constraints.maxWidth;
              final colunas = w > 650 ? 4 : (w > 340 ? 2 : 1);
              final larguraItem = (w - (colunas - 1) * 10) / colunas;

              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: proc.passos.map((p) {
                  final isResult = p.sigla == 'R';
                  final cor = isResult ? _kCorOuro : _kCorDeclaracao;

                  return Container(
                    width: larguraItem,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B1E2B),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: cor.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: cor.withValues(alpha: 0.2),
                                shape: BoxShape.circle,
                                border: Border.all(color: cor.withValues(alpha: 0.5)),
                              ),
                              child: Text(
                                p.sigla,
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: cor),
                              ),
                            ),
                            const Spacer(),
                            if (!isResult)
                              const Icon(Icons.arrow_forward_rounded, size: 16, color: Colors.white30)
                            else
                              const Icon(Icons.emoji_events, size: 16, color: _kCorOuro),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          p.nome,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          p.seta,
                          style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.6)),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 16),

          // Card: O Modelo Financeiro
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.account_balance_wallet, color: _kCorAfirmacao, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'O Modelo Financeiro Pessoal',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _kCorAfirmacao),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        proc.modeloFinanceiro,
                        style: const TextStyle(fontSize: 12.5, color: Colors.white, height: 1.35),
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

  // ── SEÇÃO 2: Manifesto da Liberdade Financeira (Big Money, Good Money, Soldados) ──
  Widget _secaoManifestoLiberdade(ManifestoLiberdade man) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF14161F),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _kCorOuro.withValues(alpha: 0.3)),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _kCorOuro.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.shield_rounded, color: _kCorOuro, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(man.titulo, style: alnText(16, weight: FontWeight.w800, color: Colors.white)),
                    Text(
                      'Pacto inegociável de foco, valor de vida e eliminação de distrações',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Texto Principal
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF1B1E2B),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _kCorOuro.withValues(alpha: 0.2)),
            ),
            child: Text(
              man.textoPrincipal,
              style: const TextStyle(fontSize: 13.5, color: Colors.white, height: 1.45, fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(height: 12),

          // Pacto do Tempo de Vida
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.hourglass_bottom, color: _kCorDeclaracao, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    man.pactoTempoVida,
                    style: const TextStyle(fontSize: 12.5, color: Colors.white70, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Foco no Big Money vs Good Money vs Distração
          Text(
            'Filtro Único de Oportunidades & Energia',
            style: alnText(13, weight: FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 6),
          Text(
            man.focoFiltro,
            style: const TextStyle(fontSize: 12, color: Colors.white70, height: 1.35),
          ),
          const SizedBox(height: 12),

          // Cards de Categorias
          LayoutBuilder(
            builder: (ctx, constraints) {
              final w = constraints.maxWidth;
              final colunas = w > 650 ? 3 : 1;
              final larguraCol = (w - (colunas - 1) * 10) / colunas;

              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: man.categoriasDinheiro.map((cat) {
                  final isBig = cat.tipo == 'big_money';
                  final isGood = cat.tipo == 'good_money';
                  final cor = isBig ? _kCorBigMoney : (isGood ? _kCorGoodMoney : _kCorDistracao);

                  return Container(
                    width: larguraCol,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isBig
                          ? const Color(0xFF0F1E28)
                          : (isGood ? const Color(0xFF221F18) : const Color(0xFF221518)),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: cor.withValues(alpha: 0.4), width: isBig ? 1.5 : 1),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(cat.emoji, style: const TextStyle(fontSize: 18)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                cat.titulo,
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: cor),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          cat.potencial,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: cor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            cat.acao,
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: cor),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 18),

          // O Exército de Soldados do Meu Império
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  _kCorOuro.withValues(alpha: 0.2),
                  const Color(0xFF1B1E2B),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _kCorOuro.withValues(alpha: 0.5), width: 1.5),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.military_tech_rounded, color: _kCorOuro, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'O EXÉRCITO DE SOLDADOS DO PATRIMÔNIO',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: _kCorOuro, letterSpacing: 1.2),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '"${man.exercitoSoldados}"',
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.white, height: 1.4),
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

  // ── SEÇÃO 3: Comparativo Afirmação vs Declaração ──
  Widget _secaoComparativo(LeiAtracaoDados dados) {
    final af = dados.afirmacao;
    final dec = dados.declaracao;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF14161F),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _kCorDeclaracao.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.compare_arrows_rounded, color: _kCorDeclaracao, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('O Duelo: Afirmação vs. Declaração', style: alnText(16, weight: FontWeight.w800)),
                    Text(
                      'Por que afirmações falham e como declarações acionam o poder da ação',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          LayoutBuilder(
            builder: (ctx, constraints) {
              final isDesktop = constraints.maxWidth >= 720;
              if (isDesktop) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _cardComparativo(af, isAfirmacao: true)),
                    const SizedBox(width: 14),
                    Expanded(child: _cardComparativo(dec, isAfirmacao: false)),
                  ],
                );
              }
              return Column(
                children: [
                  _cardComparativo(af, isAfirmacao: true),
                  const SizedBox(height: 14),
                  _cardComparativo(dec, isAfirmacao: false),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _cardComparativo(LeiAtracaoComparativoItem item, {required bool isAfirmacao}) {
    final cor = isAfirmacao ? _kCorAfirmacao : _kCorDeclaracao;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1E2B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(item.emoji, style: const TextStyle(fontSize: 22)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.rotulo,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: cor),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: cor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  isAfirmacao ? 'Passivo / Resistência' : 'Formal / Ação',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: cor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Definição:',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white.withValues(alpha: 0.6)),
          ),
          const SizedBox(height: 2),
          Text(
            item.definicao,
            style: const TextStyle(fontSize: 13, color: Colors.white, height: 1.35),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Exemplo Prático:',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: cor),
                ),
                const SizedBox(height: 4),
                Text(
                  item.exemplo,
                  style: const TextStyle(fontSize: 12.5, fontStyle: FontStyle.italic, color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'A Resposta da Mente (A Voz Interior):',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white.withValues(alpha: 0.6)),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isAfirmacao ? const Color(0xFFEF4444).withValues(alpha: 0.1) : const Color(0xFF10B981).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isAfirmacao ? const Color(0xFFEF4444).withValues(alpha: 0.25) : const Color(0xFF10B981).withValues(alpha: 0.25),
              ),
            ),
            child: Text(
              item.vozInterna,
              style: TextStyle(
                fontSize: 12,
                color: isAfirmacao ? const Color(0xFFFCA5A5) : const Color(0xFF6EE7B7),
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            item.efeito,
            style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.5), fontStyle: FontStyle.italic),
          ),
        ],
      ),
    );
  }

  // ── SEÇÃO 4: Os 3 Níveis de Riqueza (ALL IN) ──
  Widget _secaoNiveisRiqueza(LeiAtracaoDados dados) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF14161F),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _kCorOuro.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.shield_outlined, color: _kCorOuro, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Os 3 Níveis de Riqueza · O Caminho do Guerreiro', style: alnText(16, weight: FontWeight.w800)),
                    Text(
                      'Do desejo passivo ao compromisso incondicional (ALL IN)',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: dados.niveisRiqueza.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (ctx, i) {
              final niv = dados.niveisRiqueza[i];
              return _cardNivelRiqueza(niv);
            },
          ),
        ],
      ),
    );
  }

  Widget _cardNivelRiqueza(LeiAtracaoNivelRiqueza niv) {
    final isAllIn = niv.allIn;
    final cor = isAllIn ? _kCorOuro : (niv.nivel == 2 ? const Color(0xFF38BDF8) : Colors.white54);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isAllIn ? const Color(0xFF221F18) : const Color(0xFF1B1E2B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isAllIn ? _kCorOuro.withValues(alpha: 0.5) : Colors.white.withValues(alpha: 0.08),
          width: isAllIn ? 1.5 : 1,
        ),
        boxShadow: isAllIn
            ? [
                BoxShadow(
                  color: _kCorOuro.withValues(alpha: 0.1),
                  blurRadius: 15,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(niv.emoji, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  niv.rotulo,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: isAllIn ? _kCorOuro : Colors.white,
                  ),
                ),
              ),
              if (niv.badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _kCorOuro.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: _kCorOuro.withValues(alpha: 0.5)),
                  ),
                  child: Text(
                    niv.badge!,
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: _kCorOuro),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: cor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              'Postura: ${niv.postura}',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: cor),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            niv.significado,
            style: TextStyle(
              fontSize: 13,
              color: isAllIn ? Colors.white : Colors.white70,
              height: 1.4,
              fontWeight: isAllIn ? FontWeight.w500 : FontWeight.normal,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            niv.explicacao,
            style: TextStyle(
              fontSize: 11.5,
              color: isAllIn ? _kCorOuro.withValues(alpha: 0.9) : Colors.white.withValues(alpha: 0.5),
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  // ── SEÇÃO 5: Rituais e Declarações Formais ──
  Widget _secaoDeclaracoes(LeiAtracaoDados dados) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Minhas Declarações Formais', style: alnText(16, weight: FontWeight.w800)),
                Text(
                  'Emita sua declaração diária com a mão no coração e voz firme ⚡',
                  style: alnText(11.5, color: kAlnTextSec),
                ),
              ],
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _kCorOuro,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => _dialogNovaDeclaracao(),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Nova Declaração', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 14),

        if (dados.declaracoes.isEmpty)
          Container(
            padding: const EdgeInsets.all(32),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFF14161F),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text('Nenhuma declaração cadastrada.', style: alnText(13, color: kAlnTextSec)),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: dados.declaracoes.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (ctx, i) {
              final dec = dados.declaracoes[i];
              return _itemDeclaracaoCard(dec);
            },
          ),
      ],
    );
  }

  Widget _itemDeclaracaoCard(DeclaracaoItem dec) {
    final recitada = dec.recitadoHoje;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF181A24),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: recitada ? const Color(0xFF10B981).withValues(alpha: 0.4) : _kCorOuro.withValues(alpha: 0.2),
          width: recitada ? 1.5 : 1,
        ),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: (recitada ? const Color(0xFF10B981) : _kCorOuro).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  recitada ? Icons.check_circle : Icons.electric_bolt,
                  color: recitada ? const Color(0xFF10B981) : _kCorOuro,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dec.titulo,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    Text(
                      dec.tipo == 'compromisso' ? 'Compromisso Incondicional (ALL IN)' : 'Declaração Formal de Intenção',
                      style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.5)),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.local_fire_department, size: 14, color: _kCorOuro),
                    const SizedBox(width: 4),
                    Text(
                      '${dec.streakDias}d',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _kCorOuro),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, color: Colors.white54, size: 20),
                color: const Color(0xFF242838),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onSelected: (val) async {
                  if (val == 'editar') {
                    _dialogNovaDeclaracao(item: dec);
                  } else if (val == 'excluir') {
                    await ref.read(alinhamentoRepositoryProvider).removerDeclaracao(dec.id);
                    ref.invalidate(leiAtracaoProvider);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'editar',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 16, color: Colors.white70),
                        SizedBox(width: 10),
                        Text('Editar Declaração', style: TextStyle(color: Colors.white)),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'excluir',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline, size: 16, color: Color(0xFFEF4444)),
                        SizedBox(width: 10),
                        Text('Excluir', style: TextStyle(color: Color(0xFFEF4444))),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Text(
              '"${dec.texto}"',
              style: const TextStyle(fontSize: 13.5, fontStyle: FontStyle.italic, color: Colors.white, height: 1.45),
            ),
          ),
          const SizedBox(height: 14),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                recitada ? '✅ Declarado hoje com sucesso' : '⏳ Pendente de recitação hoje',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: recitada ? const Color(0xFF10B981) : Colors.white54,
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: recitada ? const Color(0xFF10B981) : _kCorOuro,
                  foregroundColor: recitada ? Colors.white : Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => _recitar(dec),
                icon: Icon(recitada ? Icons.check : Icons.record_voice_over, size: 16),
                label: Text(
                  recitada ? 'Recitada Hoje' : 'Recitar em Voz Alta ⚡',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DialogEditarDeclaracao extends ConsumerStatefulWidget {
  final DeclaracaoItem? item;

  const _DialogEditarDeclaracao({this.item});

  @override
  ConsumerState<_DialogEditarDeclaracao> createState() => _DialogEditarDeclaracaoState();
}

class _DialogEditarDeclaracaoState extends ConsumerState<_DialogEditarDeclaracao> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _tituloCtrl;
  late TextEditingController _textoCtrl;
  late String _tipo;
  late int _nivelDesejo;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    _tituloCtrl = TextEditingController(text: widget.item?.titulo ?? '');
    _textoCtrl = TextEditingController(text: widget.item?.texto ?? '');
    _tipo = widget.item?.tipo ?? 'declaracao';
    _nivelDesejo = widget.item?.nivelDesejo ?? 3;
  }

  @override
  void dispose() {
    _tituloCtrl.dispose();
    _textoCtrl.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _salvando = true);

    try {
      final dados = {
        if (widget.item != null) 'id': widget.item!.id,
        'titulo': _tituloCtrl.text.trim(),
        'texto': _textoCtrl.text.trim(),
        'tipo': _tipo,
        'nivelDesejo': _nivelDesejo,
      };

      await ref.read(alinhamentoRepositoryProvider).salvarDeclaracao(dados);
      ref.invalidate(leiAtracaoProvider);

      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.item != null;

    return AlertDialog(
      backgroundColor: const Color(0xFF1B1E2B),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: _kCorOuro.withValues(alpha: 0.3)),
      ),
      title: Row(
        children: [
          const Icon(Icons.auto_awesome, color: _kCorOuro, size: 20),
          const SizedBox(width: 8),
          Text(
            isEdit ? 'Editar Declaração' : 'Nova Declaração Formal',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
          ),
        ],
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _tituloCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'Título da Declaração',
                  labelStyle: const TextStyle(color: Colors.white60),
                  hintText: 'Ex: Declaração de Liberdade Financeira',
                  hintStyle: const TextStyle(color: Colors.white30),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.04),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o título' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _textoCtrl,
                maxLines: 4,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  labelText: 'Texto da Declaração (O que você declara formalmente)',
                  labelStyle: const TextStyle(color: Colors.white60),
                  hintText: 'Eu estou comprometido(a) a dar o máximo de mim todos os dias...',
                  hintStyle: const TextStyle(color: Colors.white30),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.04),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o texto' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _nivelDesejo,
                dropdownColor: const Color(0xFF242838),
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  labelText: 'Nível de Compromisso',
                  labelStyle: const TextStyle(color: Colors.white60),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.04),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                items: const [
                  DropdownMenuItem(value: 1, child: Text('1. Eu quero (Passivo)')),
                  DropdownMenuItem(value: 2, child: Text('2. Eu escolho (Decisão ativa)')),
                  DropdownMenuItem(value: 3, child: Text('3. Eu me comprometo (ALL IN / Guerreiro)')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _nivelDesejo = v);
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _salvando ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar', style: TextStyle(color: Colors.white60)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _kCorOuro),
          onPressed: _salvando ? null : _salvar,
          child: Text(
            _salvando ? 'Salvando...' : 'Salvar',
            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black),
          ),
        ),
      ],
    );
  }
}
