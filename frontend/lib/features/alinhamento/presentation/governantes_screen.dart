import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/valores.dart';
import '../data/visao.dart' show toApiDate;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show corScore;
import 'visoes_infinitas_screen.dart' show VisoesInfinitasResumoCard;
import 'package:flow_os/core/widgets/flow_error_view.dart';

const kCorValores = Color(0xFFF472B6);

const _promptValoresIdIA = '''
Você é o Mentor de Alinhamento, Identidade e Valores (Horizonte 8) do Sistema Triforce. Sua missão é me entrevistar passo a passo para extrair e estruturar meus princípios inegociáveis e preencher toda a minha tela de "Valores & ID".

No Sistema Triforce, o Horizonte 8 é composto por 6 pilares fundamentais:
1. 🌠 Ideias Governantes:
   • O QUÊ? (Visão): Onde eu quero chegar — o lugar mágico do meu mapa.
   • POR QUÊ? (Propósito): O motivo maior de tudo — por que eu faço o que faço.
2. 👁️ As 3 Visões Infinitas (Horizonte 7 integrado):
   • 🏛️ Legado: A marca e impacto que vou deixar no mundo e nas empresas/pessoas.
   • 🌍 Experiências de Vida: Como quero viver e experimentar o mundo com liberdade.
   • 🦋 Transformação Pessoal: Quem estou me tornando internamente ao longo da jornada.
3. 💗 Hierarquia de Valores (dividida nas 3 Forças da Motivação Autônoma):
   • 💗 Bem-estar (Autonomia)
   • 🧠 Maestria (Competência)
   • 🧭 Legado / Giving Back (Pertencimento)
   *(Nota: Os 2 primeiros valores de cada grupo são o topo da minha hierarquia. Cada valor pode ter uma história de origem e o "Dia da mudança").*
4. 🧬 Traços de Caráter: Padrões inquestionáveis de como eu ajo mesmo quando ninguém está olhando.
5. ⚔️ Motivações Centrais: Frases curtas e princípios guia com uma `palavra-chave` em destaque.
6. ☯️ Dharma Code: Minhas melhores decisões do passado (a decisão, como as pessoas reagiram, como me senti e qual foi o resultado) para usar como bússola em decisões difíceis.

Instruções para conduzir nossa conversa:
Apresente-se brevemente como o Mentor de Valores & ID do Triforce e conduza uma entrevista rápida em 3 etapas curtas (faça uma etapa por vez e aguarde minha resposta):
• Etapa 1 (Visão, Propósito e Visões Infinitas): Pergunte onde quero chegar, qual é o meu maior porquê (propósito familiar/pessoal) e o que desejo como Legado, Experiências de Vida e Transformação Pessoal.
• Etapa 2 (Valores e Traços de Caráter): Pergunte o que é inegociável para mim no meu Bem-estar (Autonomia), no meu trabalho/estudo (Maestria/Competência) e na minha contribuição para os outros (Legado/Pertencimento), além de 3 a 5 traços do meu caráter.
• Etapa 3 (Motivações Centrais e Dharma Code): Pergunte quais frases ou lemas me dão força nos dias difíceis e peça para eu contar 1 ou 2 das melhores decisões corajosas que já tomei na vida (como reagiram, como me senti e o resultado).

Ao finalizar as 3 etapas, gere a entrega final dividida em DOIS BLOCOS prontos para eu usar no Triforce:

=========================================
BLOCO 1 — PREENCHIMENTO DIRETO NA TELA
=========================================
• O QUÊ? · VISÃO: [Texto claro e poderoso]
• POR QUÊ? · PROPÓSITO: [Texto claro e emocional]
• 3 VISÕES INFINITAS:
  - 🏛️ Legado: [Texto]
  - 🌍 Experiências de vida: [Texto]
  - 🦋 Transformação pessoal: [Texto]
• TRAÇOS DE CARÁTER (para adicionar um por linha):
  - [Traço 1]
  - [Traço 2]
  - [Traço 3]

=========================================
BLOCO 2 — TEXTO FORMATADO PARA O BOTÃO "IMPORTAR SEUS VALORES DE UM TEXTO"
=========================================
(Importante: Gere este bloco respeitando ESTRITAMENTE a sintaxe abaixo, com os nomes dos valores em MAIÚSCULAS após "Eu valorizo", os cabeçalhos exatos com "(Autonomia)", "(Competência)" e "(Pertencimento)", as tags <aside> para origem, crases `palavra` nas motivações e parênteses com ponto-e-vírgula no Dharma Code, pois o importador automático do Triforce lê exatamente esse formato):

Hierarquia de Valores

Bem-estar (Autonomia)
- Eu valorizo a [VALOR 1 EM MAIÚSCULAS] 💚 porque [explicação profunda do porquê]
<aside>
Origem da História
[Breve contexto de por que esse valor se tornou vital para mim]
Dia da mudança: [Momento ou marco em que decidi honrar isso]
</aside>
- Eu valorizo a [VALOR 2 EM MAIÚSCULAS] ⚡ porque [explicação profunda do porquê]

Maestria (Competência)
- Eu valorizo a [VALOR 3 EM MAIÚSCULAS] 🧠 porque [explicação profunda do porquê]
- Eu valorizo a [VALOR 4 EM MAIÚSCULAS] 🚀 porque [explicação profunda do porquê]

Legado (Pertencimento)
- Eu valorizo a [VALOR 5 EM MAIÚSCULAS] 🧭 porque [explicação profunda do porquê]
- Eu valorizo a [VALOR 6 EM MAIÚSCULAS] 🤝 porque [explicação profunda do porquê]

Motivações Centrais
- [Frase guia 1 com a `palavra-chave` principal entre crases]
[Explicação curta de 1 linha sobre esse princípio]
- [Frase guia 2 com a `palavra-chave` principal entre crases]
[Explicação curta de 1 linha sobre esse princípio]
- [Frase guia 3 com a `palavra-chave` principal entre crases]
[Explicação curta de 1 linha sobre esse princípio]

Dharma Code
- [Decisão 1 tomada] ([Como as pessoas reagiram]; [Como me senti na época]; [Resultado real que aconteceu])
- [Decisão 2 tomada] ([Como as pessoas reagiram]; [Como me senti na época]; [Resultado real que aconteceu])
''';

const kCoresCategoria = {
  CategoriaValor.bemEstar: Color(0xFF10B981),
  CategoriaValor.maestria: Color(0xFF7C3AED),
  CategoriaValor.legado: Color(0xFFF5C542),
};

void invalidarValores(WidgetRef ref) {
  ref.invalidate(governantesProvider);
  ref.invalidate(triforceProvider);
  ref.invalidate(horizontesProvider);
  ref.invalidate(zonaProvider);
  ref.invalidate(yinYangProvider);
}

Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function() fn) async {
  try {
    await fn();
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }
  invalidarValores(ref);
}

/// Horizonte 8 · Valores & ID: Ideias Governantes, hierarquia de valores, motivações centrais e Dharma Code.
/// Opera por padrão em Modo Visualização (leitura limpa e estruturada). Para alterar, basta ativar o botão "Editar" no topo.
class GovernantesScreen extends ConsumerStatefulWidget {
  const GovernantesScreen({super.key});

  @override
  ConsumerState<GovernantesScreen> createState() => _GovernantesScreenState();
}

class _GovernantesScreenState extends ConsumerState<GovernantesScreen> {
  bool _editMode = false;
  bool _ideiasExpanded = false;
  bool _valoresExpanded = false;
  bool _caraterExpanded = false;
  bool _dharmaExpanded = false;

  void _copiarPromptIA(BuildContext context) {
    Clipboard.setData(const ClipboardData(text: _promptValoresIdIA));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF0F172A),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: const Color(0xFF00E5FF).withValues(alpha: 0.5)),
        ),
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Color(0xFF00E5FF), size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Prompt Mentor copiado! Cole no Mentor IA, ChatGPT ou Claude para estruturar e importar tudo.',
                style: alnText(12.5, color: Colors.white, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.zona),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('👤 Valores & ID', style: alnText(18, weight: FontWeight.w800)),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _editMode
                    ? const Color(0xFFF59E0B).withValues(alpha: 0.16)
                    : Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: _editMode
                      ? const Color(0xFFF59E0B).withValues(alpha: 0.5)
                      : Colors.white12,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _editMode ? Icons.edit_note_rounded : Icons.visibility_outlined,
                    size: 13,
                    color: _editMode ? const Color(0xFFFBBF24) : kAlnTextSec,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _editMode ? 'MODO EDIÇÃO' : 'VISUALIZAÇÃO',
                    style: alnText(
                      9.5,
                      weight: FontWeight.w800,
                      spacing: 0.6,
                      color: _editMode ? const Color(0xFFFBBF24) : kAlnTextSec,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // Botão Alternar Modo Visualização / Edição
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() => _editMode = !_editMode),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _editMode
                      ? const Color(0xFF10B981).withValues(alpha: 0.18)
                      : kCorValores.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _editMode
                        ? const Color(0xFF10B981).withValues(alpha: 0.6)
                        : kCorValores.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _editMode ? Icons.check_rounded : Icons.edit_rounded,
                      color: _editMode ? const Color(0xFF34D399) : kCorValores,
                      size: 15,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _editMode ? 'Concluir edição' : 'Editar página',
                      style: alnText(
                        12,
                        color: _editMode ? const Color(0xFF34D399) : Colors.white,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Copiar prompt Mentor IA (ajuda a preencher e importar toda a tela)',
            icon: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF00E5FF).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.auto_awesome_rounded, color: Color(0xFF00E5FF), size: 16),
                  const SizedBox(width: 6),
                  Text(
                    'Copiar prompt IA',
                    style: alnText(12, color: const Color(0xFF00E5FF), weight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            onPressed: () => _copiarPromptIA(context),
          ),
          IconButton(
            tooltip: 'Bússola de Decisão',
            icon: const Icon(Icons.explore_rounded, color: kCorValores),
            onPressed: () => context.push('/alinhamento/bussola'),
          ),
          if (_editMode)
            IconButton(
              tooltip: 'Importar de um texto (Notion / IA)',
              icon: const Icon(Icons.file_download_outlined, color: kAlnTextSec),
              onPressed: () => importarTexto(context, ref),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: ref
          .watch(governantesProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(governantesProvider)),
            data: (g) => RefreshIndicator(
              color: kAlnPrimary,
              onRefresh: () async => invalidarValores(ref),
              child: ListView(
                padding: const EdgeInsets.only(bottom: 72),
                children: [
                  AlnCentro(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ── Banner explicativo e status do modo ──
                        _HeaderBanner(
                          g: g,
                          editMode: _editMode,
                          onToggleEdit: () => setState(() => _editMode = !_editMode),
                          onImportar: () => importarTexto(context, ref),
                        ),
                        const SizedBox(height: 16),

                        // ── 1. Termômetro de Alinhamento dos Valores ──
                        _AlinhamentoCard(g: g),
                        const SizedBox(height: 28),

                        // ── 2. Estrelas Guias: Ideias Governantes (O Quê? Por Quê? Como Agir?) ──
                        _StepSectionHeader(
                          numero: '01',
                          titulo: 'Ideias Governantes',
                          emoji: '🌠',
                          subtitulo:
                              'Suas estrelas guias: respondem "O Quê?" (Visão), "Por Quê?" (Propósito) e "Como Agir?" (Valores do Topo).',
                          cor: kCorValores,
                          isExpanded: _ideiasExpanded,
                          onToggle: () => setState(() => _ideiasExpanded = !_ideiasExpanded),
                        ),
                        if (_ideiasExpanded) ...[
                          const SizedBox(height: 12),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final isWide = constraints.maxWidth >= 720;
                              final visaoCard = _IdeiaCard(
                                icone: Icons.visibility_rounded,
                                cor: const Color(0xFF38BDF8),
                                pergunta: 'O QUÊ? · VISÃO DE FUTURO',
                                texto: g.visao,
                                vazio: 'Onde você quer chegar — o lugar mágico do seu mapa.',
                                editMode: _editMode,
                                onSalvar: (t) => _run(
                                  context,
                                  ref,
                                  () => ref.read(alinhamentoRepositoryProvider).salvarGovernantes(visao: t),
                                ),
                              );
                              final propositoCard = _IdeiaCard(
                                icone: Icons.local_fire_department_rounded,
                                cor: kCorValores,
                                pergunta: 'POR QUÊ? · PROPÓSITO INEGOCIÁVEL',
                                texto: g.proposito,
                                vazio: 'O motivo maior de tudo: por que você faz o que faz?',
                                editMode: _editMode,
                                onSalvar: (t) => _run(
                                  context,
                                  ref,
                                  () => ref.read(alinhamentoRepositoryProvider).salvarGovernantes(proposito: t),
                                ),
                              );
                              if (isWide) {
                                return IntrinsicHeight(
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(child: visaoCard),
                                      const SizedBox(width: 12),
                                      Expanded(child: propositoCard),
                                    ],
                                  ),
                                );
                              }
                              return Column(
                                children: [
                                  visaoCard,
                                  const SizedBox(height: 10),
                                  propositoCard,
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          const VisoesInfinitasResumoCard(),
                          const SizedBox(height: 12),
                          _ComoAgirResumoCard(g: g),
                        ],

                        const SizedBox(height: 24),

                        // ── 3. Hierarquia de Valores (3 Forças em Colunas no Desktop) ──
                        _StepSectionHeader(
                          numero: '02',
                          titulo: 'Hierarquia de Valores',
                          emoji: '💗',
                          subtitulo: _editMode
                              ? 'Arraste para ordenar ou clique em + para criar. Os 2 primeiros de cada grupo são o topo da sua hierarquia.'
                              : 'Seus valores divididos nas 3 Forças da Motivação Autônoma. Os 2 primeiros de cada pilar formam o seu topo.',
                          cor: const Color(0xFFA78BFA),
                          isExpanded: _valoresExpanded,
                          onToggle: () => setState(() => _valoresExpanded = !_valoresExpanded),
                        ),
                        if (_valoresExpanded) ...[
                          const SizedBox(height: 14),
                          _HierarquiaValoresGrid(g: g, editMode: _editMode),
                        ],

                        const SizedBox(height: 24),

                        // ── 4. Identidade & Conduta: Traços de Caráter + Motivações Centrais ──
                        _StepSectionHeader(
                          numero: '03',
                          titulo: 'Caráter & Motivações Centrais',
                          emoji: '🧬',
                          subtitulo:
                              'Quem você é quando ninguém está olhando (Traços de Caráter) e os lemas que blindam sua mente (Motivações).',
                          cor: const Color(0xFF10B981),
                          isExpanded: _caraterExpanded,
                          onToggle: () => setState(() => _caraterExpanded = !_caraterExpanded),
                        ),
                        if (_caraterExpanded) ...[
                          const SizedBox(height: 14),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final isWide = constraints.maxWidth >= 820;
                              final tracosWidget = _Tracos(lista: g.tracos, editMode: _editMode);
                              final motivacoesWidget = _Motivacoes(lista: g.motivacoes, editMode: _editMode);
                              if (isWide) {
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: tracosWidget),
                                    const SizedBox(width: 14),
                                    Expanded(child: motivacoesWidget),
                                  ],
                                );
                              }
                              return Column(
                                children: [
                                  tracosWidget,
                                  const SizedBox(height: 16),
                                  motivacoesWidget,
                                ],
                              );
                            },
                          ),
                        ],

                        const SizedBox(height: 24),

                        // ── 5. Dharma Code (Melhores Decisões) ──
                        _StepSectionHeader(
                          numero: '04',
                          titulo: 'Dharma Code · Histórico de Grandes Decisões',
                          emoji: '☯️',
                          subtitulo:
                              'Suas decisões mais corajosas, como reagiram, como você se sentia e o resultado. Consulte antes de decisões difíceis.',
                          cor: const Color(0xFFF59E0B),
                          isExpanded: _dharmaExpanded,
                          onToggle: () => setState(() => _dharmaExpanded = !_dharmaExpanded),
                        ),
                        if (_dharmaExpanded) ...[
                          const SizedBox(height: 14),
                          _Dharma(g: g, editMode: _editMode),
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
}

/// Banner superior com explicação clara do Horizonte 8 e botão rápido de importação (quando em edição).
class _HeaderBanner extends StatelessWidget {
  final Governantes g;
  final bool editMode;
  final VoidCallback onToggleEdit;
  final VoidCallback onImportar;

  const _HeaderBanner({
    required this.g,
    required this.editMode,
    required this.onToggleEdit,
    required this.onImportar,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            kCorValores.withValues(alpha: 0.14),
            const Color(0xFF7C3AED).withValues(alpha: 0.08),
            kAlnSurface,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: editMode ? const Color(0xFFF59E0B).withValues(alpha: 0.5) : kCorValores.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: kCorValores.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'HORIZONTE 8 · FUNDAÇÃO',
                  style: alnText(10, weight: FontWeight.w900, color: kCorValores, spacing: 1.1),
                ),
              ),
              const Spacer(),
              if (editMode)
                TextButton.icon(
                  onPressed: onImportar,
                  icon: const Icon(Icons.file_download_outlined, size: 16, color: Color(0xFF00E5FF)),
                  label: Text(
                    'Importar texto (Notion / IA)',
                    style: alnText(12, weight: FontWeight.w700, color: const Color(0xFF00E5FF)),
                  ),
                  style: TextButton.styleFrom(
                    backgroundColor: const Color(0xFF00E5FF).withValues(alpha: 0.1),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(color: const Color(0xFF00E5FF).withValues(alpha: 0.35)),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Seus princípios guia que regem decisões, traços de caráter inegociáveis e o código de conduta para a vida toda.',
            style: alnText(13.5, color: Colors.white.withValues(alpha: 0.9)),
          ),
          if (editMode) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.info_outline_rounded, size: 15, color: Color(0xFFFBBF24)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Modo Edição ativo: clique em qualquer card para alterar, adicione novos itens ou arraste seus valores.',
                    style: alnText(12, color: const Color(0xFFFBBF24), weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Cabeçalho numerado, clicável e recolhível (`>` / `v`) para cada uma das 4 grandes seções da página.
class _StepSectionHeader extends StatelessWidget {
  final String numero;
  final String titulo;
  final String emoji;
  final String subtitulo;
  final Color cor;
  final bool isExpanded;
  final VoidCallback onToggle;

  const _StepSectionHeader({
    required this.numero,
    required this.titulo,
    required this.emoji,
    required this.subtitulo,
    required this.cor,
    required this.isExpanded,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: cor.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onToggle,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: cor, width: 4),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              AnimatedRotation(
                turns: isExpanded ? 0.25 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: Icon(
                  Icons.chevron_right_rounded,
                  color: cor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: cor.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  numero,
                  style: alnText(12, weight: FontWeight.w900, color: cor),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$emoji $titulo',
                      style: alnText(16.5, weight: FontWeight.w800, color: Colors.white),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitulo,
                      style: alnText(12, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                color: kAlnTextSec,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Card resumo de "Como Agir? · Valores do Topo".
class _ComoAgirResumoCard extends StatelessWidget {
  final Governantes g;
  const _ComoAgirResumoCard({required this.g});

  @override
  Widget build(BuildContext context) {
    final topo = g.valores.where((v) => v.topo).toList();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.compass_calibration_rounded, size: 15, color: Color(0xFFA78BFA)),
              const SizedBox(width: 6),
              Text(
                'COMO AGIR? · VALORES DO TOPO (BÚSSOLA DIÁRIA)',
                style: alnText(11, weight: FontWeight.w900, color: const Color(0xFFA78BFA), spacing: 1.1),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (topo.isEmpty)
            Text(
              'Seus valores do topo aparecerão aqui assim que você cadastrar sua Hierarquia de Valores abaixo.',
              style: alnText(13, color: kAlnTextSec),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final v in topo)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: (v.categoria != null ? kCoresCategoria[v.categoria]! : kCorValores).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: (v.categoria != null ? kCoresCategoria[v.categoria]! : kCorValores).withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      '${v.emoji ?? '⭐'} ${v.nome}',
                      style: alnText(12.5, weight: FontWeight.w800),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// 👉👉👉 × 👆👇👈: Ideias Governantes, valores ligados ao plano e topo vivido.
class _AlinhamentoCard extends StatelessWidget {
  final Governantes g;
  const _AlinhamentoCard({required this.g});

  @override
  Widget build(BuildContext context) {
    final s = g.score;
    final cor = corScore(s);
    final setas = s == null ? '❔' : (s >= 70 ? '👉👉👉👉👉' : (s >= 40 ? '👉👉👆👉👇' : '👆👇👈🖖👉'));
    final comp = [
      ('Ideias governantes', g.componentes['governantes'] ?? 0, 30),
      ('Valores ligados ao plano', g.componentes['conexoes'] ?? 0, 30),
      ('Topo vivido (28 dias)', g.componentes['vividos'] ?? 0, 40),
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Text(
                      '🧭 ALINHAMENTO DOS VALORES',
                      style: alnText(11.5, weight: FontWeight.w900, color: cor, spacing: 1.2),
                    ),
                    const SizedBox(width: 10),
                    Text(setas, style: const TextStyle(fontSize: 16)),
                  ],
                ),
              ),
              Text(
                s == null ? '—' : '$s%',
                style: alnText(24, weight: FontWeight.w900, color: cor),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final (l, v, max) in comp)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 170,
                    child: Text(l, style: alnText(12, color: kAlnTextSec)),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: v / max,
                        minHeight: 7,
                        backgroundColor: kAlnBorder,
                        valueColor: AlwaysStoppedAnimation(cor),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 38,
                    child: Text(
                      '$v/$max',
                      textAlign: TextAlign.right,
                      style: alnText(11.5, weight: FontWeight.w700, color: kAlnTextSec),
                    ),
                  ),
                ],
              ),
            ),
          if (g.maisVividos.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Vividos de verdade (tempo, 28 dias): ${g.maisVividos.map((m) => '${m.emoji ?? ''} ${m.nome} ${m.pctTempo ?? 0}%').join(' · ')}',
              style: alnText(12, weight: FontWeight.w600),
            ),
          ],
          if (g.alertas.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Divider(color: kAlnBorder, height: 12),
            for (final a in g.alertas.take(3))
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(a, style: alnText(12, color: const Color(0xFFE8913A))),
              ),
          ],
        ],
      ),
    );
  }
}

class _IdeiaCard extends StatelessWidget {
  final IconData icone;
  final Color cor;
  final String pergunta;
  final String? texto;
  final String vazio;
  final bool editMode;
  final ValueChanged<String> onSalvar;

  const _IdeiaCard({
    required this.icone,
    required this.cor,
    required this.pergunta,
    required this.texto,
    required this.vazio,
    required this.editMode,
    required this.onSalvar,
  });

  @override
  Widget build(BuildContext context) {
    final semTexto = (texto ?? '').trim().isEmpty;
    return Material(
      color: kAlnSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: editMode ? cor.withValues(alpha: 0.45) : kAlnBorder,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: editMode
            ? () async {
                final t = await alnEditarTexto(context, titulo: pergunta, texto: texto ?? '');
                if (t != null) onSalvar(t);
              }
            : null,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icone, size: 15, color: cor),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      pergunta,
                      style: alnText(11, weight: FontWeight.w900, color: cor, spacing: 1.1),
                    ),
                  ),
                  if (editMode)
                    Icon(Icons.edit_outlined, size: 15, color: cor.withValues(alpha: 0.8)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                semTexto ? vazio : texto!,
                style: alnText(
                  14.5,
                  weight: semTexto ? FontWeight.w400 : FontWeight.w600,
                  color: semTexto ? kAlnTextSec : Colors.white,
                ).copyWith(height: 1.45),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Exibe as 3 categorias de valores em Grid de 3 colunas no Desktop (ou empilhadas no Mobile).
class _HierarquiaValoresGrid extends StatelessWidget {
  final Governantes g;
  final bool editMode;

  const _HierarquiaValoresGrid({required this.g, required this.editMode});

  @override
  Widget build(BuildContext context) {
    final categorias = [
      CategoriaValor.bemEstar,
      CategoriaValor.maestria,
      CategoriaValor.legado,
      if (g.da(null).isNotEmpty) null,
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 920 && categorias.length == 3;
        if (isDesktop) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < categorias.length; i++) ...[
                Expanded(
                  child: _GrupoValores(
                    categoria: categorias[i],
                    valores: g.da(categorias[i]),
                    editMode: editMode,
                  ),
                ),
                if (i < categorias.length - 1) const SizedBox(width: 12),
              ],
            ],
          );
        }
        return Column(
          children: [
            for (final c in categorias) ...[
              _GrupoValores(
                categoria: c,
                valores: g.da(c),
                editMode: editMode,
              ),
              const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }
}

class _GrupoValores extends ConsumerWidget {
  final CategoriaValor? categoria;
  final List<Valor> valores;
  final bool editMode;

  const _GrupoValores({
    required this.categoria,
    required this.valores,
    required this.editMode,
  });

  Future<void> _novo(BuildContext context, WidgetRef ref) async {
    final nome = TextEditingController();
    final emoji = TextEditingController();
    final porque = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text(
          '💗 Novo valor${categoria != null ? ' · ${categoria!.label}' : ''}',
          style: alnText(17, weight: FontWeight.w800),
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 70,
                    child: TextField(
                      controller: emoji,
                      textAlign: TextAlign.center,
                      style: alnText(18),
                      decoration: alnInputDecoration(label: 'Emoji'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: nome,
                      autofocus: true,
                      textCapitalization: TextCapitalization.characters,
                      style: alnText(14),
                      decoration: alnInputDecoration(label: 'Valor', hint: 'Ex: SAÚDE'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: porque,
                minLines: 2,
                maxLines: 4,
                style: alnText(14),
                decoration: alnInputDecoration(label: 'Eu valorizo isso porque…'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Criar'),
          ),
        ],
      ),
    );
    if (ok != true || nome.text.trim().isEmpty || !context.mounted) return;
    await _run(
      context,
      ref,
      () => ref.read(alinhamentoRepositoryProvider).salvarValor({
        'nome': nome.text.trim().toUpperCase(),
        'emoji': emoji.text.trim(),
        'porque': porque.text.trim(),
        'categoria': categoria?.api,
      }),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cor = categoria == null ? kAlnTextSec : kCoresCategoria[categoria]!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cor.withValues(alpha: 0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      categoria == null ? '❔ Sem grupo' : '${categoria!.emoji} ${categoria!.label}',
                      style: alnText(15, weight: FontWeight.w800, color: cor),
                    ),
                    if (categoria != null)
                      Text(
                        'Força: ${categoria!.forca}',
                        style: alnText(11, color: kAlnTextSec),
                      ),
                  ],
                ),
              ),
              if (editMode)
                IconButton(
                  tooltip: 'Novo valor neste grupo',
                  icon: Icon(Icons.add_circle_outline_rounded, color: cor),
                  onPressed: () => _novo(context, ref),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (valores.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.02),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white10),
              ),
              child: Text(
                editMode
                    ? 'Toque no + acima para adicionar um valor.'
                    : 'Nenhum valor cadastrado neste pilar.',
                textAlign: TextAlign.center,
                style: alnText(12, color: kAlnTextSec),
              ),
            )
          else if (editMode)
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: true,
              onReorderItem: (de, para) {
                final lista = [...valores];
                final item = lista.removeAt(de);
                lista.insert(para, item);
                _run(
                  context,
                  ref,
                  () => ref.read(alinhamentoRepositoryProvider).reordenarValores([
                    for (final v in lista) v.id,
                  ], categoria: categoria?.api),
                );
              },
              children: [
                for (var i = 0; i < valores.length; i++)
                  _ValorCard(
                    key: ValueKey(valores[i].id),
                    v: valores[i],
                    posicao: i + 1,
                    cor: cor,
                    editMode: true,
                  ),
              ],
            )
          else
            Column(
              children: [
                for (var i = 0; i < valores.length; i++)
                  _ValorCard(
                    v: valores[i],
                    posicao: i + 1,
                    cor: cor,
                    editMode: false,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ValorCard extends ConsumerWidget {
  final Valor v;
  final int posicao;
  final Color cor;
  final bool editMode;

  const _ValorCard({
    super.key,
    required this.v,
    required this.posicao,
    required this.cor,
    required this.editMode,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8, right: editMode ? 24 : 0),
      child: Material(
        color: kAlnBackground.withValues(alpha: 0.55),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: v.topo ? cor.withValues(alpha: 0.55) : kAlnBorder),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            await context.push('/alinhamento/valores/${v.id}');
            invalidarValores(ref);
          },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: v.topo ? cor.withValues(alpha: 0.22) : Colors.white10,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$posicao',
                        style: alnText(12, weight: FontWeight.w900, color: v.topo ? cor : kAlnTextSec),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${v.emoji ?? ''} ${v.nome}'.trim(),
                        style: alnText(14, weight: FontWeight.w800),
                      ),
                    ),
                    if (v.topo)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: AlnPill(label: '⭐ TOPO', color: cor),
                      ),
                    if (v.tipo != null)
                      AlnPill(label: v.tipo!.label, color: v.tipo == TipoValor.fim ? kCorValores : kAlnTextSec),
                  ],
                ),
                if (v.porque != null && v.porque!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Porque ${v.porque}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: alnText(12.5, color: kAlnTextSec).copyWith(height: 1.35),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  [
                    v.links.isEmpty ? '🔗 0 vínculos' : '🔗 ${v.links.length} ligado(s)',
                    v.execucoes28d == 0
                        ? '👇 0 ações (28d)'
                        : '👉 ${v.execucoes28d} ações · ${v.pctTempo ?? 0}% tempo',
                    if (v.origem != null) '📖 história',
                  ].join(' · '),
                  style: alnText(
                    11,
                    color: v.topo && (v.links.isEmpty || v.execucoes28d == 0) ? const Color(0xFFE8913A) : kAlnTextSec,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Motivacoes extends ConsumerWidget {
  final List<Motivacao> lista;
  final bool editMode;
  const _Motivacoes({required this.lista, required this.editMode});

  Future<void> _editar(BuildContext context, WidgetRef ref, Motivacao m) async {
    final texto = TextEditingController(text: m.texto);
    final destaque = TextEditingController(text: m.destaque);
    final detalhe = TextEditingController(text: m.detalhe);
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('⚔️ Motivação central', style: alnText(17, weight: FontWeight.w800)),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: texto,
                style: alnText(14),
                decoration: alnInputDecoration(label: 'Motivação'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: destaque,
                style: alnText(14),
                decoration: alnInputDecoration(label: 'Palavra-chave'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: detalhe,
                minLines: 2,
                maxLines: 5,
                style: alnText(14),
                decoration: alnInputDecoration(label: 'Detalhe'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'excluir'),
            child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171))),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
            onPressed: () => Navigator.pop(ctx, 'salvar'),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (r == null || !context.mounted) return;
    final repo = ref.read(alinhamentoRepositoryProvider);
    await _run(
      context,
      ref,
      () => r == 'excluir'
          ? repo.removeMotivacao(m.id)
          : repo.salvarMotivacao({'id': m.id, 'texto': texto.text, 'destaque': destaque.text, 'detalhe': detalhe.text}),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('⚔️', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Motivações Centrais', style: alnText(15.5, weight: FontWeight.w800)),
                    Text('Princípios guia curtos que lembram quem você é.', style: alnText(11.5, color: kAlnTextSec)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (lista.isEmpty && !editMode)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Nenhuma motivação central cadastrada.',
                style: alnText(12.5, color: kAlnTextSec),
              ),
            ),
          for (final m in lista)
            AlnLinha(
              lead: const Text('💫', style: TextStyle(fontSize: 14)),
              texto: m.texto,
              subtitulo: m.detalhe,
              trailing: m.destaque == null ? null : AlnPill(label: m.destaque!, color: kCorValores),
              onTap: editMode ? () => _editar(context, ref, m) : null,
            ),
          if (editMode) ...[
            const SizedBox(height: 6),
            AlnAddField(
              hint: 'Nova motivação central',
              onAdd: (t) =>
                  _run(context, ref, () => ref.read(alinhamentoRepositoryProvider).salvarMotivacao({'texto': t})),
            ),
          ],
        ],
      ),
    );
  }
}

/// Dharma Code: suas melhores decisões.
class _Dharma extends ConsumerWidget {
  final Governantes g;
  final bool editMode;
  const _Dharma({required this.g, required this.editMode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (editMode)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                    foregroundColor: const Color(0xFFFBBF24),
                  ),
                  onPressed: () => editarDharma(context, ref, g, null),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Registrar decisão no Dharma Code'),
                ),
              ),
            ),
          if (g.dharma.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                editMode
                    ? 'Nenhuma decisão registrada. Clique no botão acima ou importe pela IA.'
                    : 'Nenhuma decisão registrada no Dharma Code ainda.',
                style: alnText(12.5, color: kAlnTextSec),
              ),
            ),
          for (final d in g.dharma)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: kAlnBackground.withValues(alpha: 0.55),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: kAlnBorder),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: editMode ? () => editarDharma(context, ref, g, d) : null,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text('☯️ ${d.decisao}', style: alnText(14.5, weight: FontWeight.w800)),
                            ),
                            if (editMode)
                              const Icon(Icons.edit_outlined, size: 15, color: kAlnTextSec),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (d.reacao != null && d.reacao!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text('👥 Reação: ${d.reacao}', style: alnText(12.5, color: kAlnTextSec)),
                          ),
                        if (d.sentimento != null || d.confianca != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                              '💭 Sentimento: ${d.sentimento ?? ''}${d.confianca != null ? ' · Confiança ${d.confianca}/5' : ''}',
                              style: alnText(12.5, color: kAlnTextSec),
                            ),
                          ),
                        if (d.resultado != null && d.resultado!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '🏁 Resultado: ${d.resultado}',
                              style: alnText(12.5, weight: FontWeight.w600, color: const Color(0xFF34D399)),
                            ),
                          ),
                        if (d.valores.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              '💗 ${d.valores.map((id) => g.valor(id)?.nome).whereType<String>().join(' · ')}',
                              style: alnText(11.5, color: kCorValores, weight: FontWeight.w700),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Cria/edita uma entrada do Dharma Code.
Future<void> editarDharma(
  BuildContext context,
  WidgetRef ref,
  Governantes g,
  DharmaEntrada? d, {
  String? decisaoInicial,
  Map<String, dynamic>? avaliacao,
  Set<String>? valoresIniciais,
}) async {
  final decisao = TextEditingController(text: d?.decisao ?? decisaoInicial);
  final reacao = TextEditingController(text: d?.reacao);
  final sentimento = TextEditingController(text: d?.sentimento);
  final resultado = TextEditingController(text: d?.resultado);
  var confianca = d?.confianca;
  final valores = {...?d?.valores, ...?valoresIniciais};
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('☯️ Dharma Code', style: alnText(17, weight: FontWeight.w800)),
        content: SizedBox(
          width: 500,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: decisao,
                  minLines: 1,
                  maxLines: 3,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Decisão'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: reacao,
                  minLines: 1,
                  maxLines: 3,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Como as pessoas reagiram'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: sentimento,
                  minLines: 1,
                  maxLines: 3,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Como você se sentia'),
                ),
                const SizedBox(height: 8),
                Text('Nível de confiança', style: alnText(12, color: kAlnTextSec)),
                Wrap(
                  spacing: 6,
                  children: [
                    for (var n = 1; n <= 5; n++)
                      ChoiceChip(
                        selected: confianca == n,
                        onSelected: (s) => setState(() => confianca = s ? n : null),
                        label: Text('$n'),
                        showCheckmark: false,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: resultado,
                  minLines: 1,
                  maxLines: 4,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Resultado'),
                ),
                const SizedBox(height: 10),
                Text('Valores honrados', style: alnText(12, color: kAlnTextSec)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final v in g.valores)
                      FilterChip(
                        selected: valores.contains(v.id),
                        onSelected: (s) => setState(() => s ? valores.add(v.id) : valores.remove(v.id)),
                        label: Text('${v.emoji ?? ''} ${v.nome}'),
                        showCheckmark: false,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: [
          if (d != null)
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'excluir'),
              child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171))),
            ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
            onPressed: () => Navigator.pop(ctx, 'salvar'),
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
  if (r == null || !context.mounted) return;
  final repo = ref.read(alinhamentoRepositoryProvider);
  await _run(
    context,
    ref,
    () => r == 'excluir'
        ? repo.removeDharma(d!.id)
        : repo.salvarDharma({
            'id': ?d?.id,
            'decisao': decisao.text,
            'reacao': reacao.text,
            'sentimento': sentimento.text,
            'confianca': confianca,
            'resultado': resultado.text,
            'valores': valores.toList(),
            'avaliacao': ?avaliacao,
            if (d == null) 'data': toApiDate(DateTime.now()),
          }),
  );
}

/// Importa valores, motivações centrais e Dharma Code colando um texto (ex.: página do Notion).
Future<void> importarTexto(BuildContext context, WidgetRef ref) async {
  final ctrl = TextEditingController();
  PreviaImportacao? previa;
  var carregando = false;
  final repo = ref.read(alinhamentoRepositoryProvider);
  final importar = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('📥 Importar valores de um texto', style: alnText(17, weight: FontWeight.w800)),
        content: SizedBox(
          width: 620,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cole sua página (ex.: Notion ou Bloco 2 gerado pelo Prompt IA). Reconheço: "Eu valorizo X porque …" com os grupos (Autonomia, Competência, '
                  'Pertencimento), "Origem da História" e "Dia da mudança", as Motivações Centrais e o Dharma Code.',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: ctrl,
                  minLines: 8,
                  maxLines: 16,
                  style: alnText(12.5),
                  decoration: alnInputDecoration(hint: 'Cole o texto aqui…'),
                  onChanged: (_) => setState(() => previa = null),
                ),
                const SizedBox(height: 10),
                if (previa != null) ...[
                  Text(
                    '${previa!.valores.length} valor(es) (${previa!.novos} novos, ${previa!.repetidos} já existem) · '
                    '${previa!.motivacoes.length} motivação(ões) · ${previa!.dharma.length} decisão(ões) do Dharma Code',
                    style: alnText(13, weight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  for (final v in previa!.valores)
                    Text(
                      '• ${v['nome']} ${v['emoji'] ?? ''} — ${CategoriaValor.fromApi(v['categoria'] as String?)?.label ?? 'sem grupo'}'
                      '${v['origem'] != null ? ' · 📖' : ''}${v['diaMudanca'] != null ? ' · 📅' : ''}',
                      style: alnText(12),
                    ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          OutlinedButton(
            onPressed: carregando
                ? null
                : () async {
                    setState(() => carregando = true);
                    try {
                      final p = await repo.previewImportacao(ctrl.text);
                      setState(() => previa = p);
                    } catch (e) {
                      if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.toString())));
                    }
                    setState(() => carregando = false);
                  },
            child: const Text('Pré-visualizar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
            onPressed: previa == null ? null : () => Navigator.pop(ctx, true),
            child: const Text('Importar'),
          ),
        ],
      ),
    ),
  );
  if (importar != true || !context.mounted) return;
  try {
    final r = await repo.importarValores(ctrl.text);
    final c = Map<String, dynamic>.from((r['criados'] as Map?) ?? const {});
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '📥 Importado: ${c['valores'] ?? 0} valores · ${c['motivacoes'] ?? 0} motivações · ${c['dharma'] ?? 0} decisões.',
          ),
        ),
      );
    }
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }
  invalidarValores(ref);
}

/// Traços de caráter (globais): padrões inquestionáveis que você preserva.
class _Tracos extends ConsumerWidget {
  final List<TracoCarater> lista;
  final bool editMode;
  const _Tracos({required this.lista, required this.editMode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(alinhamentoRepositoryProvider);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('🧬', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Traços de Caráter', style: alnText(15.5, weight: FontWeight.w800)),
                    Text(
                      'Padrões inquestionáveis: como você é, mesmo quando ninguém está olhando.',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (lista.isEmpty && !editMode)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Nenhum traço de caráter cadastrado.',
                style: alnText(12.5, color: kAlnTextSec),
              ),
            ),
          if (!editMode && lista.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in lista)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      '${t.emoji ?? '🧬'} ${t.texto}',
                      style: alnText(13, weight: FontWeight.w700),
                    ),
                  ),
              ],
            )
          else if (editMode)
            for (final t in lista)
              AlnLinha(
                lead: Text(t.emoji ?? '🧬', style: const TextStyle(fontSize: 14)),
                texto: t.texto,
                trailing: const Icon(Icons.edit_outlined, size: 15, color: kAlnTextSec),
                onTap: () async {
                  final novo = await alnEditarTexto(
                    context,
                    titulo: 'Traço de caráter (vazio para excluir)',
                    texto: t.texto,
                  );
                  if (novo == null || !context.mounted) return;
                  await _run(
                    context,
                    ref,
                    () => novo.trim().isEmpty
                        ? repo.removeTraco(t.id)
                        : repo.salvarTraco({'id': t.id, 'texto': novo, 'emoji': t.emoji}),
                  );
                },
              ),
          if (editMode) ...[
            const SizedBox(height: 6),
            AlnAddField(
              hint: 'Novo traço de caráter (ex.: Disciplina inabalável)',
              onAdd: (t) => _run(context, ref, () => repo.salvarTraco({'texto': t})),
            ),
          ],
        ],
      ),
    );
  }
}
