import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/alinhamento_repository.dart';
import '../alinhamento_theme.dart';
import '../piramide_screen.dart' show invalidarVida;

const _kCorOuro = Color(0xFFF5C542);
const _kCorDeclaracao = Color(0xFF8B5CF6);
const _kCorAfirmacao = Color(0xFF06B6D4);

/// Card executivo da Lei da Atração para exibição no TriforceScreen.
/// Mostra a comparação Afirmação vs. Declaração, os 3 níveis de compromisso
/// e o botão de ritual formal.
class LeiDaAtracaoCard extends ConsumerWidget {
  const LeiDaAtracaoCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncDados = ref.watch(leiAtracaoProvider);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF14161F),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _kCorOuro.withValues(alpha: 0.35), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: _kCorOuro.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header do Card ──
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _kCorOuro.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _kCorOuro.withValues(alpha: 0.4)),
                ),
                child: const Icon(Icons.auto_awesome_rounded, color: _kCorOuro, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Lei da Atração',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: _kCorOuro.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: _kCorOuro.withValues(alpha: 0.5)),
                          ),
                          child: const Text(
                            'ALL IN',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: _kCorOuro),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Afirmação vs. Declaração · Os 3 Níveis de Riqueza & Ação Incondicional',
                      style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.6)),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _kCorOuro,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => context.push('/alinhamento/lei-atracao'),
                icon: const Icon(Icons.open_in_new, size: 16),
                label: const Text('Abrir Módulo', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // ── O Processo de Manifestação: P-S-A = R 🧠 ──
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF1B1E2B),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _kCorOuro.withValues(alpha: 0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.psychology_rounded, color: _kCorOuro, size: 20),
                    const SizedBox(width: 8),
                    const Text(
                      'O Processo de Manifestação: P-S-A = R 🧠',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _etapaPsa('P', 'Pensamentos', const Color(0xFF8B5CF6)),
                    _setaPsa(),
                    _etapaPsa('S', 'Sentimentos', const Color(0xFFEC4899)),
                    _setaPsa(),
                    _etapaPsa('A', 'Ações', const Color(0xFF06B6D4)),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: Text('=', style: TextStyle(color: Colors.white54, fontWeight: FontWeight.bold, fontSize: 14)),
                    ),
                    _etapaPsa('R', 'Resultados', _kCorOuro),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Mude como pensa, que teu resultado com certeza será diferente.',
                  style: TextStyle(fontSize: 11.5, color: Colors.white70, fontStyle: FontStyle.italic),
                ),
                const SizedBox(height: 10),

                // Filtro: Big Money vs Good Money vs Distração
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _tagDinheiro('💎 Big Money', '≥ R\$ 100k/mês', const Color(0xFF06B6D4)),
                    _tagDinheiro('💰 Good Money', '≥ R\$ 10k/mês', const Color(0xFFF5C542)),
                    _tagDinheiro('❌ Distração', '≤ 4 dígitos', const Color(0xFFEF4444)),
                  ],
                ),
                const SizedBox(height: 10),

                // O Exército de Soldados
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.military_tech_rounded, size: 16, color: _kCorOuro),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Cada real ganho é um soldado que somado forma um exército invencível do meu império.',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ── Citação Magna de Ouro ──
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _kCorOuro.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _kCorOuro.withValues(alpha: 0.25)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.format_quote, color: _kCorOuro, size: 20),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'A definição de comprometer-se é: dedicar-se incondicionalmente. A palavra-chave é: incondicionalmente.',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── Tabela Comparativa: Afirmação vs. Declaração ──
          Text(
            'Afirmação vs. Declaração',
            style: alnText(13, weight: FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 10),

          LayoutBuilder(
            builder: (ctx, constraints) {
              final isDesktop = constraints.maxWidth >= 600;
              if (isDesktop) {
                return const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _ComparativoCardAfirmacao()),
                    SizedBox(width: 12),
                    Expanded(child: _ComparativoCardDeclaracao()),
                  ],
                );
              }
              return const Column(
                children: [
                  _ComparativoCardAfirmacao(),
                  SizedBox(height: 12),
                  _ComparativoCardDeclaracao(),
                ],
              );
            },
          ),
          const SizedBox(height: 18),

          // ── Os 3 Níveis de Riqueza ──
          Text(
            'Os 3 Níveis de Riqueza',
            style: alnText(13, weight: FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 10),

          Column(
            children: const [
              _NivelLinha(
                rotulo: '1. Eu quero ser rico 😍',
                significado: '"Pegarei tudo o que cair no meu colo."',
                subtitulo: 'Postura passiva · Apenas desejar não conduz à realização.',
                cor: Colors.white60,
              ),
              SizedBox(height: 8),
              _NivelLinha(
                rotulo: '2. Eu escolho ser rico 📝',
                significado: 'Decisão vem do latim decidere: "eliminar todas as outras alternativas".',
                subtitulo: 'Postura ativa · Corte de pontes com distrações e desculpas.',
                cor: Color(0xFF38BDF8),
              ),
              SizedBox(height: 8),
              _NivelLinha(
                rotulo: '3. Eu me comprometo a ser rico ✅ (ALL IN)',
                significado: 'Dedicar-se sem restrições. Dar 100% de tudo o que se tem. O caminho do guerreiro: "Serei rico ou morrerei tentando."',
                subtitulo: 'Compromisso incondicional · Nenhuma desculpa, nenhum se, nenhum mas, nenhum talvez. O fracasso não é uma opção.',
                cor: _kCorOuro,
                destaque: true,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── Declaração Mestra & Ação Rápida ──
          asyncDados.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (dados) {
              final mestra = dados.declaracoes.isNotEmpty ? dados.declaracoes.first : null;
              if (mestra == null) return const SizedBox.shrink();

              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF1B1E2B),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: mestra.recitadoHoje ? const Color(0xFF10B981).withValues(alpha: 0.4) : _kCorOuro.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          mestra.recitadoHoje ? Icons.check_circle : Icons.bolt,
                          color: mestra.recitadoHoje ? const Color(0xFF10B981) : _kCorOuro,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            mestra.titulo,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: _kCorOuro.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '🔥 ${mestra.streakDias}d',
                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: _kCorOuro),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '"${mestra.texto}"',
                      style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: Colors.white70, height: 1.4),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: mestra.recitadoHoje ? const Color(0xFF10B981) : _kCorOuro,
                            foregroundColor: mestra.recitadoHoje ? Colors.white : Colors.black,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: () async {
                            await ref.read(alinhamentoRepositoryProvider).recitarDeclaracao(mestra.id);
                            ref.invalidate(leiAtracaoProvider);
                            invalidarVida(ref);
                          },
                          icon: Icon(mestra.recitadoHoje ? Icons.check : Icons.record_voice_over, size: 14),
                          label: Text(
                            mestra.recitadoHoje ? 'Recitada Hoje' : 'Recitar em Voz Alta ⚡',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ComparativoCardAfirmacao extends StatelessWidget {
  const _ComparativoCardAfirmacao();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1E2B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kCorAfirmacao.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Text('🔮', style: TextStyle(fontSize: 16)),
              SizedBox(width: 6),
              Text(
                'Afirmação',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: _kCorAfirmacao),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Enunciado positivo segundo o qual um objetivo que você pretende alcançar já está se concretizando.',
            style: TextStyle(fontSize: 12, color: Colors.white, height: 1.3),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'Ex: "Eu já sou uma pessoa milionária, já sinto isso."',
              style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.white70),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.2)),
            ),
            child: const Text(
              'A voz interna costuma responder: "Isso não é verdade, é lorota." (Rejeição cognitiva).',
              style: TextStyle(fontSize: 11, color: Color(0xFFFCA5A5)),
            ),
          ),
        ],
      ),
    );
  }
}

class _ComparativoCardDeclaracao extends StatelessWidget {
  const _ComparativoCardDeclaracao();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1E2B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kCorDeclaracao.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Text('⚡', style: TextStyle(fontSize: 16)),
              SizedBox(width: 6),
              Text(
                'Declaração',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: _kCorDeclaracao),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'O anúncio formal da intenção de empreender um dado curso de ação ou de adotar uma posição específica.',
            style: TextStyle(fontSize: 12, color: Colors.white, height: 1.3),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'Ex: "Eu estou comprometido(a) a dar o máximo de mim todos os dias para construir meus 2 sistemas de liberdade financeira..."',
              style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.white70),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.2)),
            ),
            child: const Text(
              'Por que funciona: não diz que já é real, mas uma intenção formal para o futuro unida à AÇÃO.',
              style: TextStyle(fontSize: 11, color: Color(0xFF6EE7B7)),
            ),
          ),
        ],
      ),
    );
  }
}

class _NivelLinha extends StatelessWidget {
  final String rotulo;
  final String significado;
  final String subtitulo;
  final Color cor;
  final bool destaque;

  const _NivelLinha({
    required this.rotulo,
    required this.significado,
    required this.subtitulo,
    required this.cor,
    this.destaque = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: destaque ? const Color(0xFF221F18) : const Color(0xFF1B1E2B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: destaque ? _kCorOuro.withValues(alpha: 0.5) : Colors.white.withValues(alpha: 0.06),
          width: destaque ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                rotulo,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: cor),
              ),
              if (destaque) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: _kCorOuro.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'CAMINHO DO GUERREIRO',
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: _kCorOuro),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            significado,
            style: const TextStyle(fontSize: 12, color: Colors.white, height: 1.35),
          ),
          const SizedBox(height: 4),
          Text(
            subtitulo,
            style: TextStyle(fontSize: 11, color: destaque ? _kCorOuro.withValues(alpha: 0.8) : Colors.white54, fontStyle: FontStyle.italic),
          ),
        ],
      ),
    );
  }
}

Widget _etapaPsa(String sigla, String nome, Color cor) {
  return Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cor.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(sigla, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: cor)),
          Text(
            nome,
            style: const TextStyle(fontSize: 9.5, color: Colors.white70, fontWeight: FontWeight.w500),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    ),
  );
}

Widget _setaPsa() {
  return const Padding(
    padding: EdgeInsets.symmetric(horizontal: 2),
    child: Icon(Icons.chevron_right, size: 14, color: Colors.white38),
  );
}

Widget _tagDinheiro(String label, String regra, Color cor) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: cor.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: cor.withValues(alpha: 0.35)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: cor)),
        const SizedBox(width: 4),
        Text('($regra)', style: const TextStyle(fontSize: 10, color: Colors.white70)),
      ],
    ),
  );
}

