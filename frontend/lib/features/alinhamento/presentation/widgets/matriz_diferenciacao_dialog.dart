import 'package:flutter/material.dart';
import '../alinhamento_theme.dart';

/// Modal interativo da Matriz de Diferenciação Estratégica (QQPC & SFC).
/// Apresenta com clareza matemática e visual as distinções entre:
/// - Objetivos Ambiciosos 🎯 (Topo da montanha / Identidade)
/// - Metas 🏹 (Mensuração / Repetição da mesma tarefa)
/// - Projetos ✅ (Entregáveis / Backlog de tarefas diferentes)
/// - OKR 🎯 (Alvo e flechas / Progresso consolidado)
Future<void> abrirMatrizDiferenciacaoDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => const _MatrizDiferenciacaoDialog(),
  );
}

class _MatrizDiferenciacaoDialog extends StatefulWidget {
  const _MatrizDiferenciacaoDialog();

  @override
  State<_MatrizDiferenciacaoDialog> createState() => _MatrizDiferenciacaoDialogState();
}

class _MatrizDiferenciacaoDialogState extends State<_MatrizDiferenciacaoDialog> with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(length: 3, vsync: this);

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: kAlnSurface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFFF5B82E), width: 1.5),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820, maxHeight: 720),
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 14, 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5B82E).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text('💎', style: TextStyle(fontSize: 22)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Matriz de Diferenciação Estratégica',
                          style: alnText(17, weight: FontWeight.w900, color: const Color(0xFFF5B82E)),
                        ),
                        Text(
                          'Entenda claramente as diferenças fundamentais no Método FLOW',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: kAlnTextSec),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Tab bar
            TabBar(
              controller: _tabController,
              labelColor: const Color(0xFFF5B82E),
              unselectedLabelColor: kAlnTextSec,
              indicatorColor: const Color(0xFFF5B82E),
              indicatorWeight: 3,
              tabs: const [
                Tab(text: '📊 4 Elementos'),
                Tab(text: '🧭 Método QQPC'),
                Tab(text: '🎯 Anatomia do Alvo'),
              ],
            ),
            const Divider(color: kAlnBorder, height: 1),

            // Content
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _ElementosTab(),
                  _QqpcTab(),
                  _AnatomiaTab(),
                ],
              ),
            ),

            // Rodapé com Regra de Ouro
            Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                color: Color(0xFF10121A),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
                border: Border(top: BorderSide(color: kAlnBorder)),
              ),
              child: Row(
                children: [
                  const Text('💡', style: TextStyle(fontSize: 18)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'REGRA DE OURO: Meta = repetição da mesma tarefa para bater um número. '
                      'Projeto = backlog de tarefas diferentes para concluir um entregável.',
                      style: alnText(11.5, weight: FontWeight.w700, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Aba 1: Os 4 Elementos ──

class _ElementosTab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _elementoCard(
          emoji: '🎯',
          titulo: 'Objetivos Ambiciosos',
          cor: const Color(0xFFEC4899),
          definicao: 'Grande sonho que não sai da sua cabeça. Você dá o sangue no dia a dia para concretizá-lo. '
              'Não precisa ser mensurável e não requer saber exatamente como conquistá-lo!',
          funcao: 'Define o topo da montanha 🌄, o destino final da jornada. Dá o direcionamento para o alinhamento.',
          caracteristicas: [
            'Imutável: Raramente mudamos de ideia.',
            'Intrínseco: Traz alegria profunda e propósito.',
            'Menos de 10: Normalmente 1 para cada área/pilar da vida.',
            'Só termina vivenciando a experiência: Muda nossa identidade para sempre.',
          ],
        ),
        const SizedBox(height: 12),
        _elementoCard(
          emoji: '🏹',
          titulo: 'Metas',
          cor: const Color(0xFF8B5CF6),
          definicao: 'Passos intermediários e mensuráveis, ferramentas de mensuração de progresso contínuo. '
              'Processos diários para sair da zona de conforto e resistir ao prazer imediato.',
          funcao: 'Medir progresso ao longo de TODA a jornada. Métricas diárias, semanais e anuais que devemos bater. '
              'Números concretos.',
          caracteristicas: [
            'Número específico ou resultado mensurável exato.',
            'Termina com a data vencida ou número batido.',
            'Repetição constante da MESMA TAREFA (ex.: gravar 40 vídeos, correr 10 km).',
          ],
        ),
        const SizedBox(height: 12),
        _elementoCard(
          emoji: '✅',
          titulo: 'Projetos / Planos de Ação',
          cor: const Color(0xFF10B981),
          definicao: 'Conjuntos de tarefas vitais DIFERENTES, detalhadas e organizadas para entregar um resultado específico '
              'em prazo determinado.',
          funcao: 'Criar uma lista de execução clara, objetiva e essencial repleta de atividades eficazes. Sequência de testes e experimentos.',
          caracteristicas: [
            'Único elemento que possui uma lista de tarefas (backlog).',
            'Termina com a entrega de algo concreto ou fim de um evento (livro, site, viagem, TCC).',
            'Passo a passo conhecido e revisado periodicamente.',
          ],
        ),
        const SizedBox(height: 12),
        _elementoCard(
          emoji: '🎯',
          titulo: 'OKR (Objectives & Key Results)',
          cor: const Color(0xFFF5B82E),
          definicao: 'A combinação entre Objetivo e Meta. O Objetivo é o alvo central e as Metas são as flechas atiradas em direção a ele.',
          funcao: 'Calcular a média de todas as metas de um objetivo para ter visão concreta de performance.',
          caracteristicas: [
            'Progresso do Objetivo = Média ponderada das Metas.',
            'Equilíbrio entre ambição de destino e rigidez métrica.',
          ],
        ),
      ],
    );
  }

  Widget _elementoCard({
    required String emoji,
    required String titulo,
    required Color cor,
    required String definicao,
    required String funcao,
    required List<String> caracteristicas,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  titulo,
                  style: alnText(15, weight: FontWeight.w900, color: cor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(definicao, style: alnText(13, color: Colors.white).copyWith(height: 1.4)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('🎯 FUNÇÃO:', style: alnText(10.5, weight: FontWeight.w800, color: cor)),
                const SizedBox(height: 2),
                Text(funcao, style: alnText(12, color: Colors.white70).copyWith(height: 1.35)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text('CARACTERÍSTICAS ÚNICAS:', style: alnText(10.5, weight: FontWeight.w800, color: kAlnTextSec)),
          const SizedBox(height: 4),
          for (final c in caracteristicas)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• ', style: TextStyle(color: cor, fontSize: 13)),
                  Expanded(child: Text(c, style: alnText(12, color: kAlnTextSec))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ── Aba 2: Método QQPC & Dinâmica do Tempo ──

class _QqpcTab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'O Método QQPC',
          style: alnText(16, weight: FontWeight.w800, color: const Color(0xFFF5B82E)),
        ),
        const SizedBox(height: 4),
        Text(
          'As 4 perguntas para transformar sonhos intangíveis em execução diária precisa:',
          style: alnText(13, color: kAlnTextSec),
        ),
        const SizedBox(height: 14),

        _blocoQqpc(
          pergunta: '1. O que eu quero?',
          elemento: 'Objetivos Ambiciosos / Visões 🎯',
          detalhe: 'Define o topo da montanha. O grande sonho vivido na imaginação antes de ser construído.',
          cor: const Color(0xFFEC4899),
        ),
        const SizedBox(height: 10),
        _blocoQqpc(
          pergunta: '2. Por que eu quero?',
          elemento: 'Pilares & Identidade Pessoal 🧭',
          detalhe: 'O motivo intrínseco. Qual pilar da vida isso fortalece? Quem eu preciso me tornar para merecer isso?',
          cor: const Color(0xFF38BDF8),
        ),
        const SizedBox(height: 10),
        _blocoQqpc(
          pergunta: '3. Quando eu quero?',
          elemento: 'Ciclos de Tempo & Defasagem ⏳',
          detalhe: 'Macrociclos (Anos, Semestres, Trimestres) com data-alvo e senso de urgência.',
          cor: const Color(0xFFF5B82E),
        ),
        const SizedBox(height: 10),
        _blocoQqpc(
          pergunta: '4. Como eu conquisto?',
          elemento: 'Projetos & Planos de Ação ✅',
          detalhe: 'Entregáveis concretos com backlog de tarefas vitais, testes práticos e sprints.',
          cor: const Color(0xFF10B981),
        ),

        const SizedBox(height: 20),
        // Lei da Defasagem de Tempo
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1B4B),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF818CF8).withValues(alpha: 0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('⚖️', style: TextStyle(fontSize: 20)),
                  const SizedBox(width: 8),
                  Text(
                    'A LEI MATEMÁTICA DA DEFASAGEM',
                    style: alnText(13, weight: FontWeight.w900, color: const Color(0xFF818CF8)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black38,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Text(
                    'Meta Diária = (Alvo - Atual) ÷ Dias Restantes',
                    style: alnText(14, weight: FontWeight.w800, color: const Color(0xFFF5B82E)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _regraTempo(
                'Quanto MAIS tempo restante:',
                'MENOR é a meta diária necessária (baby steps consistentes têm tempo para maturar).',
                const Color(0xFF10B981),
              ),
              const SizedBox(height: 8),
              _regraTempo(
                'Quanto MENOS tempo restante:',
                'MAIOR e mais pesada tem que ser a meta diária (urgência máxima para não perder o prazo).',
                const Color(0xFFF87171),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _blocoQqpc({
    required String pergunta,
    required String elemento,
    required String detalhe,
    required Color cor,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kAlnSurfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kAlnBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 4,
            height: 48,
            decoration: BoxDecoration(
              color: cor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(pergunta, style: alnText(12, weight: FontWeight.w800, color: cor)),
                    const SizedBox(width: 8),
                    Text('➔', style: alnText(11, color: kAlnTextSec)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        elemento,
                        overflow: TextOverflow.ellipsis,
                        style: alnText(13, weight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(detalhe, style: alnText(12, color: kAlnTextSec)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _regraTempo(String titulo, String desc, Color cor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.check_circle_rounded, size: 16, color: cor),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: alnText(12),
              children: [
                TextSpan(text: '$titulo ', style: TextStyle(fontWeight: FontWeight.w800, color: cor)),
                TextSpan(text: desc, style: const TextStyle(color: Colors.white70)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ── Aba 3: Anatomia do Objetivo ──

class _AnatomiaTab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Anatomia do Objetivo Perfeito',
          style: alnText(16, weight: FontWeight.w800, color: const Color(0xFFF5B82E)),
        ),
        const SizedBox(height: 4),
        Text(
          'Como redigir o topo da montanha para puxar sua identidade e sua execução:',
          style: alnText(13, color: kAlnTextSec),
        ),
        const SizedBox(height: 14),

        // Exemplo em destaque
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF5B82E).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFF5B82E).withValues(alpha: 0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('EXEMPLO DO GURI SONHADOR:', style: alnText(11, weight: FontWeight.w900, color: const Color(0xFFF5B82E))),
              const SizedBox(height: 8),
              Text(
                '“Estou me tornando um dos maiores experts de produtividade e aprendizado do mundo até 2024”',
                style: alnText(16, weight: FontWeight.w800, color: Colors.white).copyWith(height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        _pilarAnatomia(
          emoji: '🌱',
          titulo: 'Já está sendo construído no presente',
          desc: 'Use sempre o presente contínuo: "Estou me tornando...", "Sou...", "Estou construindo...". '
              'Nunca projete para um futuro passivo ("Eu quero ser...").',
        ),
        const SizedBox(height: 10),
        _pilarAnatomia(
          emoji: '🎯',
          titulo: 'Clareza e especificidade',
          desc: 'Diga exatamente o que e em qual nicho ("...expert de produtividade e aprendizado do mundo"). '
              'Sem clareza, a mente não sabe para onde olhar.',
        ),
        const SizedBox(height: 10),
        _pilarAnatomia(
          emoji: '👑',
          titulo: 'Ambição de estar entre os melhores',
          desc: 'Objetivos ambiciosos exigem superação. Eles devem te assustar um pouco e gerar energia intrínseca.',
        ),
        const SizedBox(height: 10),
        _pilarAnatomia(
          emoji: '⏰',
          titulo: 'Ciclo de tempo com senso de urgência',
          desc: 'Fixe um prazo firme ("...até 2024"). A mente precisa do relógio correndo para ativar o foco e a priorização.',
        ),
      ],
    );
  }

  Widget _pilarAnatomia({required String emoji, required String titulo, required String desc}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kAlnSurfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kAlnBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: alnText(13, weight: FontWeight.w800, color: Colors.white)),
                const SizedBox(height: 3),
                Text(desc, style: alnText(12, color: kAlnTextSec).copyWith(height: 1.35)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
