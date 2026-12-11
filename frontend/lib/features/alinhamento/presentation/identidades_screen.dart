import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'coerencia_widgets.dart';

const _promptIdPessoalIA = '''
Você é o Mentor de Identidade e Alta Performance do Sistema Triforce. Sua missão é me entrevistar passo a passo para construir um "ID Pessoal Poderoso" (a identidade que escolho SER para conquistar meus sonhos e metas sem depender apenas de força de vontade).

No Sistema Triforce, um ID Pessoal segue a Fórmula da Identidade e os 5 Pilares da Força da ID:
1. 🧬 Fórmula da Identidade (SER antes de TER):
   "Eu sou um(a) [PAPEL] que [COMPORTAMENTO OBSERVÁVEL NO DIA A DIA] para [PROPÓSITO MAIOR]."
   *(Regra crítica: Nunca descreva um resultado como "ser rico" ou "faturar 100k", mas sim QUEM você é e COMO você age todo dia para que esse resultado seja inevitável).*
2. 🏛️ Pilar da Vida onde o ID atua:
   • 💗 Bem-estar (Autonomia — ex: O Atleta Disciplinado, O Guardião da Energia, O Pai Presente)
   • 🧠 Desenvolvimento Pessoal (Competência — ex: O Engenheiro de IA, O Estrategista Implacável)
   • 🧭 Carreira & Negócios (Pertencimento / Legado — ex: O Sócio Operador B2B, O Fundador AI-First)
3. 👀 Autoimagem & Desejo de Reconhecimento (Pilar 1 da ID):
   • 🪞 Autoimagem: Como me vejo no meu íntimo vivendo essa identidade.
   • 👀 Reconhecimento: Como quero que as pessoas ao meu redor me percebam através das minhas atitudes.
4. ✨ Princípios Guia (Pilar 2 da ID):
   • 💪 Crenças Fortalecedoras
   • ⛓️ Crença Limitante → Nova Crença que a substitui
   • 🧠 Modelos Mentais (ex: Kaizen, Caixa > Build, Pareto, Inversão)
   • 📜 Filosofia de Vida e Performance
5. 💎 Padrões Inquestionáveis & 🧬 Traços de Caráter (Pilares 3 e 4 da ID):
   • Regras de conduta que eu NÃO negocio (Ações e Pensamentos).
   • Traços de caráter que definem essa identidade.
6. ⚡ Execução Coerente (Pilar 5 da ID):
   • 🔁 Hábito Mínimo Diário (versão ideal em minutos + versão mini para dias difíceis + bloco do dia).
   • ⚔️ Primeira Batalha Vital (ação concreta para provar esse ID hoje).

Instruções para conduzir nossa conversa:
Apresente-se brevemente como o Mentor de ID Pessoal do Triforce e me faça esta primeira pergunta:
"Qual área da sua vida ou grande objetivo exige uma nova versão sua agora? Me conte qual papel você quer assumir (ex: nos Negócios/Vendas B2B, na Saúde/Muay Thai, na Família ou nos Estudos) e o que essa versão sua precisa conquistar."

Após a minha resposta:
1. Faça de 1 a 2 perguntas curtas para extrair meus comportamentos ideais, o que hoje me trava (crença limitante) e qual hábito diário provaria essa identidade.
2. Entregue a ficha completa do meu novo ID Pessoal exatamente estruturada nos campos abaixo para eu cadastrar no Triforce:

=========================================
🧬 FICHA DO ID PESSOAL — [NOME DO ID, EX: O SÓCIO OPERADOR B2B]
=========================================
• Ícone Sugerido: [Emoji]
• Pilar da Vida: [Bem-estar | Desenvolvimento Pessoal | Carreira & Negócios]
• Fórmula da Identidade (Descrição):
  "Eu sou [papel] que [comportamento observável] para [propósito]."

👀 PILAR 1 · AUTOIMAGEM & RECONHECIMENTO:
• 🪞 Autoimagem (Como me vejo): [Texto]
• 👀 Desejo de Reconhecimento (Como quero ser visto): [Texto]

✨ PILAR 2 · PRINCÍPIOS GUIA:
• 💪 Crença Fortalecedora: [Texto]
• ⛓️ Crença Limitante a destruir: [Crença antiga] → Nova Crença: [Crença substituta]
• 🧠 Modelo Mental Principal: [Nome e aplicação prática]
• 📜 Filosofia de Vida: [Frase guia]

💎 PILAR 3 · PADRÕES INQUESTIONÁVEIS (O que não negocio):
• ⚡ Padrão de Ação: [Comportamento inegociável]
• 🧠 Padrão de Pensamento: [Postura mental inegociável]

🧬 PILAR 4 · TRAÇOS DE CARÁTER & HABILIDADES:
• Traços de Caráter: [Traço 1] · [Traço 2] · [Traço 3]
• Habilidade Valiosa para desenvolver: [Nome da skill]

⚔️ PILAR 5 · PROVA DIÁRIA (EXECUÇÃO COERENTE):
• 🔁 Hábito Diário do ID: [Nome do hábito] (Ideal: [X] min | Versão Mini: [Y] min | Bloco: [Manhã/Tarde/Noite])
• ⚔️ Primeira Batalha Vital de Hoje: [Ação imediata]
''';

/// Lista de IDs Pessoais (identidades) com nível do avatar e XP.
class IdentidadesScreen extends ConsumerWidget {
  const IdentidadesScreen({super.key});

  void _copiarPromptIA(BuildContext context) {
    Clipboard.setData(const ClipboardData(text: _promptIdPessoalIA));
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
                'Prompt de ID Pessoal copiado! Cole no Mentor IA, ChatGPT ou Claude para desenhar sua identidade.',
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
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = ref.watch(identidadesProvider);

    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.zona),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('ID Pessoal', style: alnText(20, weight: FontWeight.w800, spacing: -0.4)),
        actions: [
          IconButton(
            tooltip: 'Copiar prompt Mentor IA (ajuda a criar um ID Pessoal completo com os 5 pilares)',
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
        ],
      ),
      body: ids.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  e.toString(),
                  textAlign: TextAlign.center,
                  style: alnText(13, color: kAlnTextSec),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                  onPressed: () => ref.invalidate(identidadesProvider),
                  child: const Text('Tentar novamente'),
                ),
              ],
            ),
          ),
        ),
        data: (dados) {
          final lista = dados.identidades;
          if (lista.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.fingerprint_rounded, color: kAlnPrimary, size: 40),
                    const SizedBox(height: 12),
                    Text(
                      'Crie seu primeiro ID Pessoal: a identidade que você está construindo '
                      '(ex.: "Escritor Inspirador", "Atleta Disciplinado").',
                      textAlign: TextAlign.center,
                      style: alnText(14, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
            );
          }
          return LayoutBuilder(
            builder: (context, c) {
              final cols = c.maxWidth >= 1000 ? 3 : (c.maxWidth >= 640 ? 2 : 1);
              const gap = 14.0;
              final w = (c.maxWidth - 32 - gap * (cols - 1)) / cols;
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (dados.visoesSemId.isNotEmpty) ...[
                      _VisoesSemIdBanner(visoes: dados.visoesSemId),
                      const SizedBox(height: 14),
                    ],
                    Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final r in lista)
                          SizedBox(
                            width: w,
                            child: _IdCard(resumo: r),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _IdCard extends ConsumerWidget {
  final IdentidadeResumo resumo;
  const _IdCard({required this.resumo});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = resumo.identidade;
    final s = resumo.stats;
    return Material(
      color: kAlnSurface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: kAlnBorder),
      ),
      child: InkWell(
        onTap: () async {
          await context.push('/alinhamento/ids/${id.id}');
          ref.invalidate(identidadesProvider);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 200,
              child: id.capaUrl != null
                  ? Image.network(id.capaUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => _gradiente())
                  : _gradiente(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(id.icone ?? '🧬', style: const TextStyle(fontSize: 28)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          id.titulo,
                          style: alnText(17, weight: FontWeight.w800),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (ref.watch(forcaIdsProvider).value?[id.id] case final f?)
                        AlnPill(label: '👤 Força ${f.score}%', color: coerenciaColor(f.score)),
                      CoerenciaPill(coerencia: resumo.coerencia),
                      AlnPill(label: 'Nível ${s.nivel}', color: kAlnGold, icon: Icons.bolt_rounded),
                      AlnPill(label: s.statusAvatar, color: kAlnPrimary),
                    ],
                  ),
                  if (resumo.coerencia.alertas.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.track_changes, size: 13, color: coerenciaColor(resumo.coerencia.indice)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            resumo.coerencia.alertas.first.mensagem,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: s.progressoNivel,
                      minHeight: 6,
                      backgroundColor: kAlnBorder,
                      valueColor: const AlwaysStoppedAnimation(kAlnGold),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${s.xpTotal} XP · faltam ${s.xpRestante} XP para o nível ${s.nivel + 1}',
                    style: alnText(11, color: kAlnTextSec),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      _mini(Icons.flag_rounded, '${s.metasAtingidas}/${s.totalMetas} metas'),
                      _mini(Icons.emoji_events_rounded, '${s.totalConquistas + s.totalMarcos} conquistas'),
                      _mini(Icons.check_circle_rounded, '${s.tarefasFeitas} tarefas'),
                      _mini(Icons.auto_awesome_rounded, '${resumo.totalVisoes + resumo.totalGrandesSonhos} visões'),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gradiente() => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0x998B5CF6), kAlnBackground],
      ),
    ),
  );

  Widget _mini(IconData icon, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 13, color: kAlnTextSec),
      const SizedBox(width: 4),
      Text(label, style: alnText(11.5, color: kAlnTextSec)),
    ],
  );
}

/// Visões ativas sem ID: direção que ainda não virou identidade (nem conta XP).
class _VisoesSemIdBanner extends StatelessWidget {
  final List<({String id, String titulo})> visoes;
  const _VisoesSemIdBanner({required this.visoes});

  @override
  Widget build(BuildContext context) {
    final n = visoes.length;
    return Material(
      color: kAlnGold.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: kAlnGold.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              n == 1 ? '1 visão ativa não serve a nenhum ID' : '$n visões ativas não servem a nenhum ID',
              style: alnText(13.5, weight: FontWeight.w800, color: kAlnGold),
            ),
            const SizedBox(height: 4),
            Text(
              'Conecte cada visão à identidade que vai realizá-la — abra a visão e toque em "Conectar".',
              style: alnText(12, color: kAlnTextSec),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final v in visoes)
                  ActionChip(
                    label: Text(v.titulo, overflow: TextOverflow.ellipsis),
                    labelStyle: alnText(12, weight: FontWeight.w600),
                    backgroundColor: kAlnSurface,
                    side: const BorderSide(color: kAlnBorder),
                    onPressed: () => context.push('/alinhamento/visoes/${v.id}'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
