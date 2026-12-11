import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/metas_planner.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'widgets/matriz_diferenciacao_dialog.dart';

// Planner de Metas 🎯 — os 3 pilares (mensurável · elástica · diversificada), desdobramento ÷ (anual → trimestral →
// mensal → semanal → diária) e mensuração × (ritmo, níveis e replanejamento). Planeje, execute, mensure, replaneje, conquiste.

const _verde = Color(0xFF10B981);
const _corMeta = Color(0xFFF5B82E);

const _promptPlannerMetasIA = '''
Você é o Mentor Estratégico de Metas do Sistema Triforce. Sua missão é me entrevistar e me ajudar a estruturar minhas Metas Anuais para cadastrá-las no meu "Planner de Metas".

No Sistema Triforce, toda meta anual segue 3 Pilares Metodológicos:
1. 📏 Mensurável: Precisa ter um número claro e uma unidade (ex: R\$, clientes, livros, treinos, horas, kg, %).
2. ゴム Elástica (3 Níveis): Toda meta possui 3 alvos progressivos para manter a motivação alta:
   • 🥉 Nível Realista: O piso seguro e perfeitamente alcançável com consistência.
   • 🥈 Nível Difícil: Exige foco seletivo, melhoria de processos e superação.
   • 🚀 Nível Audacioso: O teto extraordinário que muda meu patamar de jogo.
3. 🏛️ Diversificada por Pilares da Vida & Tipos de Meta (Níveis 1 a 4):
   • Pilares da Vida Significativa:
     1) 💗 Bem-estar (Saúde, Corpo, Energia, Família/Tempo de Qualidade)
     2) 🧠 Desenvolvimento Pessoal (Maestria, Habilidades, Estudos, Leitura)
     3) 🧭 Carreira & Negócios (Faturamento, Clientes, Infra de IA, Patrimônio)
   • Os 4 Tipos de Meta (como elas se sustentam):
     - Nível 1 · ✅ Processo: Ações sob meu controle direto (ex: horas de foco, prospecções feitas, treinos realizados).
     - Nível 2 · 💪 Consistência: Dias consecutivos mantendo um hábito não-negociável (ex: 30, 90, 180 dias seguidos).
     - Nível 3 · 🏆 Resultado: O efeito conquistado no ano (ex: Faturar R\$ 100.000, fechar X clientes, atingir X% de gordura).
     - Nível 4 · 🧭 Jornada: Grandes marcos acumulados de longo prazo conectados a um Grande Sonho.

Instruções para conduzir nossa conversa:
Apresente-se brevemente como o Mentor de Metas do Triforce e me faça esta pergunta inicial:
"Vamos desenhar as metas do seu ano! Queremos construir metas para um objetivo principal agora (ex: bater R\$ 100.000 no ano e criar as metas de processo que sustentam isso) ou mapear de 2 a 3 metas para cada um dos seus 3 Pilares (Carreira/Negócios, Desenvolvimento Pessoal e Bem-estar)?"

Após a minha resposta:
1. Faça de 1 a 2 perguntas rápidas para calibrar meus números atuais (ponto de partida, capacidade semanal e principal alavanca).
2. Para cada meta principal de RESULTADO (🏆), sugira também a meta de PROCESSO (✅) e/ou CONSISTÊNCIA (💪) que vai garantir que o resultado aconteça na prática.
3. Entregue a ficha final de cada meta exatamente no formato abaixo, já com o cálculo do Desdobramento (÷) pronto para eu cadastrar no Planner de Metas do Triforce:

=========================================
🎯 FICHA DA META [Nº] — [TÍTULO CURTO E CLARO]
=========================================
• Pilar da Vida: [Bem-estar | Desenvolvimento Pessoal | Carreira & Negócios]
• Tipo de Meta: [🏆 Resultado (Nível 3) | ✅ Processo (Nível 1) | 💪 Consistência (Nível 2) | 🧭 Jornada (Nível 4)]
• Unidade de Medida: [Ex: R\$, clientes, propostas, horas, treinos, livros, dias]
• Fonte de Medição no Triforce: [Manual | Hábito / Check-ins | Tarefas / Planos | Financeiro]
• Sustenta qual Resultado? (se for Processo/Consistência): [Nome da meta de Resultado que ela apoia]

📊 OS 3 NÍVEIS ELÁSTICOS:
• 🥉 Realista: [Valor numérico] [Unidade]
• 🥈 Difícil: [Valor numérico] [Unidade]
• 🚀 Audaciosa: [Valor numérico] [Unidade]

➗ DESDOBRAMENTO AUTOMÁTICO (baseado no alvo Realista):
• ✨ Anual: [Valor]
• 🎯 Trimestral (÷ 4): [Valor por trimestre]
• 📅 Mensal (÷ 12): [Valor por mês]
• 🗓️ Semanal (÷ 48): [Valor por semana]
• ✅ Diária (÷ 365): [Valor por dia]
''';

BoxDecoration _card({Color? borda}) => BoxDecoration(
  color: kAlnSurface,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: borda ?? kAlnBorder),
);

String _n(num? x) => x == null ? '—' : (x % 1 == 0 ? '${x.toInt()}' : x.toStringAsFixed(2).replaceAll('.', ','));

String _ddmm(String? iso) => iso == null || iso.length < 10 ? '' : '${iso.substring(8, 10)}/${iso.substring(5, 7)}';

void invalidarMetas(WidgetRef ref) {
  ref.invalidate(plannerMetasProvider);
  ref.invalidate(metasHojeProvider);
  ref.invalidate(semanaRegistroProvider);
  ref.invalidate(mesProvider);
  ref.invalidate(trimestreRevisaoProvider);
  ref.invalidate(anoProvider);
}

Future<void> _mut(BuildContext context, WidgetRef ref, String nome, Map<String, dynamic> dados, {String? ok}) async {
  try {
    final r = await ref.read(alinhamentoRepositoryProvider).plannerAcao(nome, dados);
    invalidarMetas(ref);
    if (!context.mounted) return;
    final nivel = r['nivel'];
    final msg = nivel is Map
        ? '🎉 Nível ${nivel['nivel'] ?? ''} batido! Próximo alvo: ${_n(nivel['para'] as num?)}'
        : (r['criadas'] is List && (r['criadas'] as List).isNotEmpty
              ? '÷ ${(r['criadas'] as List).map((c) => '${c['nivel']}: ${_n(c['alvo'] as num?)}').join(' · ')}'
              : (r['ajustes'] is List
                    ? ((r['ajustes'] as List).isEmpty
                          ? 'Nada a replanejar: as submetas já estão no ritmo.'
                          : '🔁 ${(r['ajustes'] as List).map((a) => '${a['nivel']}: ${_n(a['para'] as num?)}').join(' · ')}')
                    : ok));
    if (msg != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }
}

/// Lança um avanço (+valor) na meta (vai para a submeta do período atual).
Future<void> registrarAvanco(BuildContext context, WidgetRef ref, MetaPlanner m) async {
  final c = TextEditingController(text: '1');
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text('➕ Avanço · ${m.titulo}', style: alnText(16, weight: FontWeight.w700)),
      content: TextField(
        controller: c,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
        style: alnText(16),
        decoration: alnInputDecoration(label: 'Quanto avançou${m.unidade != null ? ' (${m.unidade})' : ''}?'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Registrar')),
      ],
    ),
  );
  if (ok == true && context.mounted) {
    await _mut(context, ref, 'registrarAvancoMeta', {'id': m.id, 'valor': c.text.trim()}, ok: '✅ Avanço registrado');
  }
}

/// Linha compacta de meta com ritmo (usada nas revisões de semana, mês, trimestre e ano).
class MetaRitmoTile extends ConsumerWidget {
  final MetaPlanner m;
  final bool comAvanco;
  const MetaRitmoTile({super.key, required this.m, this.comAvanco = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = m.ritmo;
    final alvo = m.alvo;
    final esperado = r['esperado'] as num?;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${m.tipoEmoji.isEmpty ? '' : '${m.tipoEmoji} '}${m.atingida ? '🏆 ' : ''}${m.titulo}${m.automatica ? ' ·⚙️' : ''}',
                  style: alnText(13.5, weight: FontWeight.w600),
                ),
              ),
              Text('${_n(m.valor)}/${_n(alvo)} ${m.unidade ?? ''}', style: alnText(12.5, weight: FontWeight.w800)),
              if (comAvanco && !m.atingida && !m.automatica)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Registrar avanço',
                  icon: const Icon(Icons.add_circle_rounded, color: _corMeta, size: 22),
                  onPressed: () => registrarAvanco(context, ref, m),
                ),
            ],
          ),
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (context, c) {
              final w = c.maxWidth;
              final pEsp = alvo == null || alvo == 0 || esperado == null
                  ? null
                  : (esperado / alvo).clamp(0, 1).toDouble();
              return Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: m.progresso / 100,
                      minHeight: 8,
                      color: m.progresso >= 100 ? _verde : _corMeta,
                      backgroundColor: kAlnSurfaceAlt,
                    ),
                  ),
                  if (pEsp != null)
                    Positioned(
                      left: (w * pEsp - 1).clamp(0, w - 2).toDouble(),
                      child: Container(width: 2, height: 8, color: Colors.white),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 3),
          Text(
            '${r['status'] ?? ''}${esperado != null ? ' · esperado hoje ${_n(esperado)}' : ''}'
            '${r['projecao'] != null ? ' · nesse ritmo termina ${_ddmm(r['projecao'] as String?)}' : ''}',
            style: alnText(11, color: kAlnTextSec),
          ),
        ],
      ),
    );
  }
}

/// Seção "🎯 Metas do ciclo" para as telas de revisão.
/// [destaque]: tipos principais deste ciclo (processo → dias/semanas; consistência → meses; resultado → meses/trimestres;
/// jornada → anos). Ficam no topo com o selo "principal neste ciclo".
Widget secaoMetasCiclo(
  String titulo,
  List<Map<String, dynamic>> metas, {
  VoidCallback? onPlanner,
  List<String> destaque = const [],
}) => Container(
  margin: const EdgeInsets.only(bottom: 12),
  padding: const EdgeInsets.all(14),
  decoration: _card(borda: _corMeta.withValues(alpha: 0.5)),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(titulo, style: alnText(15, weight: FontWeight.w800)),
          ),
          if (onPlanner != null) TextButton(onPressed: onPlanner, child: const Text('Planner de Metas')),
        ],
      ),
      if (metas.isEmpty)
        Text(
          'Nenhuma meta deste ciclo. Desdobre as metas anuais no Planner de Metas.',
          style: alnText(12.5, color: kAlnTextSec),
        ),
      if (destaque.isNotEmpty)
        Text(
          'Principal neste ciclo: ${destaque.map((t) => kTiposMeta.firstWhere((x) => x.$1 == t, orElse: () => (t, '', t)).$2 + kTiposMeta.firstWhere((x) => x.$1 == t, orElse: () => (t, '', t)).$3).join(' · ')}',
          style: alnText(11.5, color: _corMeta),
        ),
      for (final m in [
        ...metas.where((x) => destaque.contains(x['tipo'])),
        ...metas.where((x) => !destaque.contains(x['tipo'])),
      ])
        MetaRitmoTile(m: MetaPlanner(m)),
    ],
  ),
);

/// Configura o tipo da meta (níveis 1–4), a fonte de medição, o que ela sustenta e a jornada.
Future<void> configurarTipoMeta(BuildContext context, WidgetRef ref, MetaPlanner m) async {
  Map<String, dynamic> op;
  try {
    op = await ref.read(opcoesTiposMetaProvider.future);
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    return;
  }
  if (!context.mounted) return;
  List<Map<String, dynamic>> l(String k) =>
      ((op[k] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  final tipos = l('tipos');
  final fontes = l('fontes');
  String tipo = m.tipo ?? 'resultado';
  String fonte = m.fonte;
  String? ref0 = m.fonteRef;
  String? apoia = m.apoiaId;
  String? visao = m.visionId;
  String? horizonte = m.horizonte;
  final alvo = TextEditingController(text: m.alvo == null ? '' : _n(m.alvo));
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) {
        final t = tipos.firstWhere((x) => x['chave'] == tipo, orElse: () => tipos.first);
        final f = fontes.firstWhere((x) => x['chave'] == fonte, orElse: () => fontes.first);
        final refOpcoes = f['ref'] == 'habito'
            ? l('habitos')
            : (f['ref'] == 'plano' ? l('planos') : <Map<String, dynamic>>[]);
        final apoiaveis = l('apoiaveis')
            .where(
              (a) =>
                  a['_id'] != m.id && (tipo == 'resultado' ? a['tipoMeta'] == 'jornada' : a['tipoMeta'] == 'resultado'),
            )
            .toList();
        return AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('🎯 Tipo de meta · ${m.titulo}', style: alnText(16, weight: FontWeight.w700)),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final x in tipos)
                        ChoiceChip(
                          selected: tipo == x['chave'],
                          showCheckmark: false,
                          label: Text('${x['emoji']} ${x['titulo']} (${x['nivel']})'),
                          onSelected: (_) => setD(() {
                            tipo = x['chave'] as String;
                            if (tipo == 'consistencia' && !fonte.startsWith('habito_')) fonte = 'habito_checkins';
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: kAlnSurfaceAlt, borderRadius: BorderRadius.circular(10)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${t['definicao']}', style: alnText(12.5, weight: FontWeight.w600)),
                        Text('Ex.: ${t['exemplos']}', style: alnText(11.5, color: kAlnTextSec)),
                        Text('Ciclo principal: ${t['ciclo']}', style: alnText(11.5, color: _corMeta)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tipo == 'consistencia' ? '💪 Hábito (dias consecutivos)' : '📏 Fonte de medição',
                    style: alnText(13, weight: FontWeight.w600),
                  ),
                  if (tipo != 'consistencia')
                    DropdownButton<String>(
                      value: fonte,
                      isExpanded: true,
                      dropdownColor: kAlnSurface,
                      items: [
                        for (final x in fontes)
                          DropdownMenuItem(
                            value: x['chave'] as String,
                            child: Text('${x['titulo']}', style: alnText(13.5)),
                          ),
                      ],
                      onChanged: (v) => setD(() {
                        fonte = v ?? 'manual';
                        ref0 = null;
                      }),
                    ),
                  if (refOpcoes.isNotEmpty || tipo == 'consistencia')
                    DropdownButton<String>(
                      value: (tipo == 'consistencia' ? l('habitos') : refOpcoes).any((x) => x['_id'] == ref0)
                          ? ref0
                          : null,
                      isExpanded: true,
                      hint: Text(
                        f['ref'] == 'plano' ? 'Escolha o plano' : 'Escolha o hábito',
                        style: alnText(13, color: kAlnTextSec),
                      ),
                      dropdownColor: kAlnSurface,
                      items: [
                        for (final x in (tipo == 'consistencia' ? l('habitos') : refOpcoes))
                          DropdownMenuItem(
                            value: x['_id'] as String,
                            child: Text('${x['icone'] ?? ''} ${x['titulo']}', style: alnText(13.5)),
                          ),
                      ],
                      onChanged: (v) => setD(() => ref0 = v),
                    ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: alvo,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: alnText(14),
                    decoration: alnInputDecoration(
                      label: tipo == 'consistencia'
                          ? 'Alvo de dias consecutivos (ex.: 30)'
                          : 'Alvo (deixe como está para manter os níveis)',
                    ),
                  ),
                  if (tipo == 'processo' || tipo == 'consistencia' || tipo == 'resultado') ...[
                    const SizedBox(height: 12),
                    Text(
                      tipo == 'resultado' ? '🧭 Constrói qual jornada? (opcional)' : '🏆 Sustenta qual resultado?',
                      style: alnText(13, weight: FontWeight.w600),
                    ),
                    DropdownButton<String?>(
                      value: apoiaveis.any((a) => a['_id'] == apoia) ? apoia : null,
                      isExpanded: true,
                      hint: Text('—', style: alnText(13, color: kAlnTextSec)),
                      dropdownColor: kAlnSurface,
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('— nenhum')),
                        for (final a in apoiaveis)
                          DropdownMenuItem<String?>(
                            value: a['_id'] as String,
                            child: Text('${a['titulo']}', style: alnText(13.5)),
                          ),
                      ],
                      onChanged: (v) => setD(() => apoia = v),
                    ),
                  ],
                  if (tipo == 'jornada') ...[
                    const SizedBox(height: 12),
                    Text('🧭 Visão / grande sonho', style: alnText(13, weight: FontWeight.w600)),
                    DropdownButton<String?>(
                      value: l('visoes').any((v) => v['_id'] == visao) ? visao : null,
                      isExpanded: true,
                      dropdownColor: kAlnSurface,
                      hint: Text('—', style: alnText(13, color: kAlnTextSec)),
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('— nenhuma')),
                        for (final v in l('visoes'))
                          DropdownMenuItem<String?>(
                            value: v['_id'] as String,
                            child: Text('${v['titulo']}', style: alnText(13.5)),
                          ),
                      ],
                      onChanged: (v) => setD(() => visao = v),
                    ),
                    Text('Horizonte', style: alnText(13, weight: FontWeight.w600)),
                    DropdownButton<String?>(
                      value: horizonte,
                      isExpanded: true,
                      dropdownColor: kAlnSurface,
                      hint: Text('🚀 Grandes Sonhos (padrão)', style: alnText(13, color: kAlnTextSec)),
                      items: [
                        for (final h in l('horizontes'))
                          DropdownMenuItem<String?>(
                            value: h['chave'] as String,
                            child: Text('${h['titulo']}', style: alnText(13.5)),
                          ),
                      ],
                      onChanged: (v) => setD(() => horizonte = v),
                    ),
                    Text(
                      'A jornada soma o histórico inteiro da fonte (vários anos).',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
          ],
        );
      },
    ),
  );
  if (ok == true && context.mounted) {
    await _mut(context, ref, 'configurarTipoMeta', {
      'id': m.id,
      'tipo': tipo,
      'fonte': tipo == 'consistencia' && !fonte.startsWith('habito_') ? 'habito_checkins' : fonte,
      'fonteRef': ref0,
      'apoiaId': apoia,
      'visionId': visao,
      'horizonte': horizonte,
      'alvo': alvo.text.trim(),
    }, ok: '🎯 Tipo de meta salvo');
  }
}

// ── Tela ──

class MetasPlannerScreen extends ConsumerStatefulWidget {
  const MetasPlannerScreen({super.key});

  @override
  ConsumerState<MetasPlannerScreen> createState() => _MetasPlannerScreenState();
}

class _MetasPlannerScreenState extends ConsumerState<MetasPlannerScreen> {
  int? _ano;
  bool _mostrarPausadas = false;
  String? _filtroPilarId; // null = todos, 'sem_pilar' = sem pilar, ou uuid do pilar
  String? _filtroTipo; // null = todos, ou 'resultado' | 'processo' | 'consistencia' | 'jornada'
  final Set<String> _pilaresAbertos = <String>{};

  void _copiarPromptIA() {
    Clipboard.setData(const ClipboardData(text: _promptPlannerMetasIA));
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
                'Prompt de Metas copiado! Cole no Mentor IA, ChatGPT ou Claude para estruturar suas metas e níveis.',
                style: alnText(12.5, color: Colors.white, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _categorias(PlannerMetas p) async {
    final nome = TextEditingController();
    final emoji = TextEditingController(text: '📌');
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: kAlnSurface,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('📌 Pilares da Vida Significativa', style: alnText(17, weight: FontWeight.w800)),
                Text(
                  'Pelo menos 1 meta por pilar (ideal 2 a 3). Ex.: Bem-estar, Desenvolvimento Pessoal e Carreira.',
                  style: alnText(12, color: kAlnTextSec),
                ),
                const SizedBox(height: 8),
                for (final c in p.categorias)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('${c['emoji'] ?? ''} ${c['nome']} · ${c['total']} meta(s)', style: alnText(14)),
                    trailing: IconButton(
                      tooltip: 'Abrir pilares',
                      icon: const Icon(Icons.open_in_new_rounded, color: kAlnTextSec),
                      onPressed: () {
                        Navigator.pop(ctx);
                        context.push('/alinhamento/pilares');
                      },
                    ),
                  ),
                Row(
                  children: [
                    SizedBox(
                      width: 64,
                      child: TextField(controller: emoji, style: alnText(14), decoration: alnInputDecoration()),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: nome,
                        style: alnText(14),
                        decoration: alnInputDecoration(hint: 'Novo pilar'),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle_rounded, color: _corMeta),
                      onPressed: () async {
                        if (nome.text.trim().isEmpty) return;
                        Navigator.pop(ctx);
                        await _mut(context, ref, 'salvarCategoriaMeta', {
                          'nome': nome.text.trim(),
                          'emoji': emoji.text.trim(),
                        });
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(plannerMetasProvider(_ano));
    final anoAtivo = async.asData?.value.ano ?? _ano ?? DateTime.now().year;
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
            Text('🎯 Planner de Metas', style: alnText(18, weight: FontWeight.w800)),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _corMeta.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: _corMeta.withValues(alpha: 0.45)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: () => setState(() => _ano = anoAtivo - 1),
                    child: const Icon(Icons.chevron_left_rounded, color: _corMeta, size: 18),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text('$anoAtivo', style: alnText(13, color: _corMeta, weight: FontWeight.w900)),
                  ),
                  InkWell(
                    onTap: () => setState(() => _ano = anoAtivo + 1),
                    child: const Icon(Icons.chevron_right_rounded, color: _corMeta, size: 18),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Nova Meta Anual',
            icon: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [kAlnPrimary, kAlnPrimary.withValues(alpha: 0.78)],
                ),
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: kAlnPrimary.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.add_rounded, color: Colors.white, size: 16),
                  const SizedBox(width: 4),
                  Text('Nova Meta', style: alnText(12, color: Colors.white, weight: FontWeight.w800)),
                ],
              ),
            ),
            onPressed: () => abrirAssistente(context, fluxo: 'meta'),
          ),
          IconButton(
            tooltip: 'Copiar prompt Mentor IA (ajuda a criar metas, níveis e desdobramentos)',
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
                  const Icon(Icons.auto_awesome_rounded, color: Color(0xFF00E5FF), size: 15),
                  const SizedBox(width: 5),
                  Text(
                    'Prompt IA',
                    style: alnText(12, color: const Color(0xFF00E5FF), weight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            onPressed: _copiarPromptIA,
          ),
          IconButton(
            tooltip: 'Mapa de Decomposição por Pilar',
            icon: const Icon(Icons.track_changes_rounded, color: Colors.white),
            onPressed: () => context.push('/alinhamento/mapa'),
          ),
          IconButton(
            tooltip: 'Matriz de Diferenciação Estratégica (QQPC)',
            icon: const Text('💎', style: TextStyle(fontSize: 17)),
            onPressed: () => abrirMatrizDiferenciacaoDialog(context),
          ),
          const AlnInfo(
            titulo: 'Planner de Metas',
            texto:
                'Planeje ÷ · Execute × · Mensure · Replaneje · Conquiste.\n\n'
                'Metas anuais por pilar, desdobradas em trimestre → mês → semana. '
                'Os limites (quantidade ideal de metas, faixas do ritmo) ficam em ⚙️ Configurações.',
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => Center(
          child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
        ),
        data: (p) {
          final todasAtivas = p.metas.where((m) => !m.pausada).toList();
          final pausadas = p.metas.where((m) => m.pausada).toList();

          // Contadores por tipo de meta (Pirâmide de Execução)
          final qtdResultado = todasAtivas.where((m) => m.tipo == 'resultado').length;
          final qtdConsistencia = todasAtivas.where((m) => m.tipo == 'consistencia').length;
          final qtdProcesso = todasAtivas.where((m) => m.tipo == 'processo').length;
          final qtdJornada = todasAtivas.where((m) => m.tipo == 'jornada').length;

          // Aplica filtros selecionados
          final ativasFiltradas = todasAtivas.where((m) {
            if (_filtroPilarId != null) {
              if (_filtroPilarId == 'sem_pilar' && m.categoriaId != null) return false;
              if (_filtroPilarId != 'sem_pilar' && m.categoriaId != _filtroPilarId) return false;
            }
            if (_filtroTipo != null && m.tipo != _filtroTipo) return false;
            return true;
          }).toList();

          final gruposPilares = <Map<String, dynamic>>[
            ...p.categorias,
            if (todasAtivas.any((m) => m.categoriaId == null))
              {'_id': null, 'nome': 'Sem pilar', 'emoji': '🏷'},
          ];

          return RefreshIndicator(
            color: kAlnPrimary,
            onRefresh: () async => invalidarMetas(ref),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 72),
              children: [
                AlnCentro(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── 1. COMMAND CENTER HERO (Visão Estratégica do Ano) ──
                      _PlannerCommandHeader(
                        ano: p.ano,
                        ativasCount: todasAtivas.length,
                        pausadasCount: pausadas.length,
                        pilaresCriterios: p.pilares,
                        alertas: p.alertas,
                        qtdResultado: qtdResultado,
                        qtdConsistencia: qtdConsistencia,
                        qtdProcesso: qtdProcesso,
                        qtdJornada: qtdJornada,
                        filtroTipo: _filtroTipo,
                        onSelectTipo: (t) => setState(() => _filtroTipo = _filtroTipo == t ? null : t),
                        onNovaMeta: () => abrirAssistente(context, fluxo: 'meta'),
                        onAbrirMapa: () => context.push('/alinhamento/mapa'),
                        onGerenciarPilares: () => _categorias(p),
                      ),
                      const SizedBox(height: 16),

                      // ── 2. BARRA DE FILTROS POR PILAR & ARQUIVADAS ──
                      Row(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _PilarFilterChip(
                                    label: 'Todos os Pilares',
                                    emoji: '🏛️',
                                    count: todasAtivas.length,
                                    selected: _filtroPilarId == null,
                                    onTap: () => setState(() => _filtroPilarId = null),
                                  ),
                                  for (final c in p.categorias)
                                    _PilarFilterChip(
                                      label: '${c['nome']}',
                                      emoji: '${c['emoji'] ?? '📌'}',
                                      count: todasAtivas.where((m) => m.categoriaId == c['_id']).length,
                                      selected: _filtroPilarId == c['_id'],
                                      onTap: () => setState(
                                        () => _filtroPilarId = _filtroPilarId == c['_id'] ? null : c['_id'] as String?,
                                      ),
                                    ),
                                  if (todasAtivas.any((m) => m.categoriaId == null))
                                    _PilarFilterChip(
                                      label: 'Sem pilar',
                                      emoji: '🏷',
                                      count: todasAtivas.where((m) => m.categoriaId == null).length,
                                      selected: _filtroPilarId == 'sem_pilar',
                                      onTap: () => setState(
                                        () => _filtroPilarId = _filtroPilarId == 'sem_pilar' ? null : 'sem_pilar',
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (pausadas.isNotEmpty)
                            TextButton.icon(
                              onPressed: () => setState(() => _mostrarPausadas = !_mostrarPausadas),
                              style: TextButton.styleFrom(
                                backgroundColor: _mostrarPausadas
                                    ? kAlnPrimary.withValues(alpha: 0.16)
                                    : kAlnSurface,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  side: BorderSide(
                                    color: _mostrarPausadas ? kAlnPrimary : kAlnBorder,
                                  ),
                                ),
                              ),
                              icon: Icon(
                                _mostrarPausadas ? Icons.visibility_off_outlined : Icons.archive_outlined,
                                size: 16,
                                color: _mostrarPausadas ? Colors.white : kAlnTextSec,
                              ),
                              label: Text(
                                _mostrarPausadas ? 'Ocultar (${pausadas.length})' : 'Arquivadas (${pausadas.length})',
                                style: alnText(
                                  12,
                                  color: _mostrarPausadas ? Colors.white : kAlnTextSec,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // ── 3. SEÇÕES POR PILAR DA VIDA (Colapsáveis e Organizadas) ──
                      for (final (idx, c) in gruposPilares.indexed) ...[
                        Builder(
                          builder: (context) {
                            final cid = c['_id'] as String?;
                            final chavePilar = cid ?? 'sem_pilar';
                            final metasDoPilar = ativasFiltradas.where((m) => m.categoriaId == cid).toList();
                            if (metasDoPilar.isEmpty) return const SizedBox.shrink();
                            final aberto = _pilaresAbertos.contains(chavePilar) || _filtroPilarId == chavePilar;
                            final fechado = !aberto;
                            final corPilar = _coresPilares[idx % _coresPilares.length];

                            // Ordena dentro do pilar: Jornada (4) → Resultado (3) → Consistência (2) → Processo (1)
                            const pesoTipo = {'jornada': 0, 'resultado': 1, 'consistencia': 2, 'processo': 3};
                            metasDoPilar.sort(
                              (a, b) => (pesoTipo[a.tipo] ?? 9).compareTo(pesoTipo[b.tipo] ?? 9),
                            );

                            final nRes = metasDoPilar.where((m) => m.tipo == 'resultado').length;
                            final nCon = metasDoPilar.where((m) => m.tipo == 'consistencia').length;
                            final nProc = metasDoPilar.where((m) => m.tipo == 'processo').length;
                            final nJor = metasDoPilar.where((m) => m.tipo == 'jornada').length;

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () => setState(() {
                                      if (aberto) {
                                        _pilaresAbertos.remove(chavePilar);
                                        if (_filtroPilarId == chavePilar) _filtroPilarId = null;
                                      } else {
                                        _pilaresAbertos.add(chavePilar);
                                      }
                                    }),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            corPilar.withValues(alpha: 0.18),
                                            kAlnSurface,
                                          ],
                                          begin: Alignment.centerLeft,
                                          end: Alignment.centerRight,
                                        ),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: corPilar.withValues(alpha: 0.45)),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            fechado
                                                ? Icons.keyboard_arrow_right_rounded
                                                : Icons.keyboard_arrow_down_rounded,
                                            color: corPilar,
                                            size: 22,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            '${c['emoji'] ?? '📌'}',
                                            style: const TextStyle(fontSize: 18),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  '${c['nome']}',
                                                  style: alnText(15.5, weight: FontWeight.w800),
                                                ),
                                                Text(
                                                  [
                                                    if (nJor > 0) '🧭 $nJor jornada(s)',
                                                    if (nRes > 0) '🏆 $nRes resultado(s)',
                                                    if (nCon > 0) '💪 $nCon consistência',
                                                    if (nProc > 0) '✅ $nProc processo(s)',
                                                  ].join('  ·  '),
                                                  style: alnText(11.5, color: kAlnTextSec),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: corPilar.withValues(alpha: 0.2),
                                              borderRadius: BorderRadius.circular(999),
                                              border: Border.all(color: corPilar.withValues(alpha: 0.5)),
                                            ),
                                            child: Text(
                                              '${metasDoPilar.length} meta${metasDoPilar.length == 1 ? '' : 's'}',
                                              style: alnText(12, color: Colors.white, weight: FontWeight.w800),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (!fechado) ...[
                                    const SizedBox(height: 10),
                                    for (final m in metasDoPilar)
                                      _MetaCard(m: m, categorias: p.categorias, corPilar: corPilar),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                      ],

                      if (ativasFiltradas.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(28),
                          decoration: _card(),
                          child: Column(
                            children: [
                              const Text('🎯', style: TextStyle(fontSize: 34)),
                              const SizedBox(height: 8),
                              Text(
                                todasAtivas.isEmpty
                                    ? 'Nenhuma meta anual ativa em ${p.ano}'
                                    : 'Nenhuma meta corresponde ao filtro selecionado',
                                style: alnText(15, weight: FontWeight.w800),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                todasAtivas.isEmpty
                                    ? 'Crie de 10 a 15 metas anuais distribuídas entre seus Pilares da Vida ou use o botão "Prompt IA" no topo.'
                                    : 'Limpe os filtros de pilar ou tipo de meta para visualizar todas as metas.',
                                textAlign: TextAlign.center,
                                style: alnText(12.5, color: kAlnTextSec),
                              ),
                              if (_filtroPilarId != null || _filtroTipo != null) ...[
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  onPressed: () => setState(() {
                                    _filtroPilarId = null;
                                    _filtroTipo = null;
                                  }),
                                  icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
                                  label: const Text('Limpar filtros'),
                                ),
                              ],
                            ],
                          ),
                        ),

                      // ── 4. METAS PAUSADAS / ARQUIVADAS ──
                      if (_mostrarPausadas && pausadas.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: kAlnSurface.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: kAlnBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.archive_outlined, color: kAlnTextSec, size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Metas Pausadas / Arquivadas (${pausadas.length})',
                                      style: alnText(14.5, weight: FontWeight.w800, color: kAlnTextSec),
                                    ),
                                  ),
                                  Text(
                                    'Não contam nos alertas de limite',
                                    style: alnText(11.5, color: kAlnTextSec),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              for (final m in pausadas)
                                _MetaCard(m: m, categorias: p.categorias, corPilar: kAlnTextSec),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

const _coresPilares = [
  Color(0xFF10B981), // Esmeralda (Bem-estar)
  Color(0xFF3B82F6), // Azul Royal (Carreira)
  Color(0xFF8B5CF6), // Violeta (Desenvolvimento Pessoal)
  Color(0xFFF59E0B), // Âmbar (Finanças & Patrimônio)
  Color(0xFFEC4899), // Pink
  Color(0xFF06B6D4), // Ciano
];

class _PlannerCommandHeader extends StatefulWidget {
  final int ano;
  final int ativasCount;
  final int pausadasCount;
  final List<Map<String, dynamic>> pilaresCriterios;
  final List<String> alertas;
  final int qtdResultado;
  final int qtdConsistencia;
  final int qtdProcesso;
  final int qtdJornada;
  final String? filtroTipo;
  final ValueChanged<String> onSelectTipo;
  final VoidCallback onNovaMeta;
  final VoidCallback onAbrirMapa;
  final VoidCallback onGerenciarPilares;

  const _PlannerCommandHeader({
    required this.ano,
    required this.ativasCount,
    required this.pausadasCount,
    required this.pilaresCriterios,
    required this.alertas,
    required this.qtdResultado,
    required this.qtdConsistencia,
    required this.qtdProcesso,
    required this.qtdJornada,
    required this.filtroTipo,
    required this.onSelectTipo,
    required this.onNovaMeta,
    required this.onAbrirMapa,
    required this.onGerenciarPilares,
  });

  @override
  State<_PlannerCommandHeader> createState() => _PlannerCommandHeaderState();
}

class _PlannerCommandHeaderState extends State<_PlannerCommandHeader> {
  bool _verDetalhes = false;

  @override
  Widget build(BuildContext context) {
    final atendidos = widget.pilaresCriterios.where((pl) => pl['ok'] == true).length;
    final totalCrit = widget.pilaresCriterios.length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF1A1429),
            kAlnSurface,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kAlnPrimary.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Linha Superior: Título do Painel + Ações Rápidas
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: _verde.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: _verde.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          'ARQUITETURA ${widget.ano}',
                          style: alnText(10.5, color: _verde, weight: FontWeight.w900),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${widget.ativasCount} metas ativas',
                        style: alnText(16, weight: FontWeight.w900),
                      ),
                      if (widget.pausadasCount > 0) ...[
                        const SizedBox(width: 6),
                        Text(
                          '· ${widget.pausadasCount} arquivada(s)',
                          style: alnText(12.5, color: kAlnTextSec),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Clique em um nível abaixo para filtrar a pirâmide (Processo → Consistência → Resultado → Jornada).',
                    style: alnText(12, color: kAlnTextSec),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: widget.onGerenciarPilares,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: kAlnBorder),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.account_balance_outlined, size: 15),
                    label: Text('Pilares', style: alnText(12, weight: FontWeight.w700)),
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.onAbrirMapa,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _corMeta,
                      side: BorderSide(color: _corMeta.withValues(alpha: 0.45)),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.track_changes_rounded, size: 15),
                    label: Text('Mapa de Decomposição', style: alnText(12, color: _corMeta, weight: FontWeight.w700)),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          // ── PIRÂMIDE DE EXECUÇÃO (4 Cartões Filtráveis por Tipo de Meta) ──
          LayoutBuilder(
            builder: (context, c) {
              final cards = [
                (
                  chave: 'processo',
                  nivel: 'NÍVEL 1 · BASE',
                  emoji: '✅',
                  titulo: 'Processos',
                  sub: 'Ações sob seu controle',
                  count: widget.qtdProcesso,
                  cor: const Color(0xFF10B981),
                ),
                (
                  chave: 'consistencia',
                  nivel: 'NÍVEL 2 · RITMO',
                  emoji: '💪',
                  titulo: 'Consistência',
                  sub: 'Hábitos e dias seguidos',
                  count: widget.qtdConsistencia,
                  cor: const Color(0xFF8B5CF6),
                ),
                (
                  chave: 'resultado',
                  nivel: 'NÍVEL 3 · ALVO',
                  emoji: '🏆',
                  titulo: 'Resultados',
                  sub: 'Conquistas numéricas',
                  count: widget.qtdResultado,
                  cor: const Color(0xFFF59E0B),
                ),
                (
                  chave: 'jornada',
                  nivel: 'NÍVEL 4 · LEGADO',
                  emoji: '🧭',
                  titulo: 'Jornada',
                  sub: 'Grandes marcos de longo prazo',
                  count: widget.qtdJornada,
                  cor: const Color(0xFF3B82F6),
                ),
              ];
              final isWide = c.maxWidth >= 680;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final item in cards)
                    SizedBox(
                      width: isWide ? (c.maxWidth - 30) / 4 : (c.maxWidth - 10) / 2,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => widget.onSelectTipo(item.chave),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: widget.filtroTipo == item.chave
                                ? item.cor.withValues(alpha: 0.22)
                                : kAlnBackground.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: widget.filtroTipo == item.chave
                                  ? item.cor
                                  : item.cor.withValues(alpha: 0.3),
                              width: widget.filtroTipo == item.chave ? 1.6 : 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    item.nivel,
                                    style: alnText(9.5, color: item.cor, weight: FontWeight.w900),
                                  ),
                                  const Spacer(),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: item.cor.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '${item.count}',
                                      style: alnText(11.5, color: Colors.white, weight: FontWeight.w900),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${item.emoji} ${item.titulo}',
                                style: alnText(13.5, weight: FontWeight.w800),
                              ),
                              Text(
                                item.sub,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: alnText(11, color: kAlnTextSec),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),

          // ── FAIXA DOS 3 CRITÉRIOS METODOLÓGICOS + ALERTAS ──
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => setState(() => _verDetalhes = !_verDetalhes),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: kAlnBackground.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: kAlnBorder),
              ),
              child: Row(
                children: [
                  Icon(
                    atendidos == totalCrit ? Icons.verified_rounded : Icons.auto_graph_rounded,
                    color: atendidos == totalCrit ? _verde : _corMeta,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Critérios Triforce ($atendidos/$totalCrit):',
                          style: alnText(12, weight: FontWeight.w800),
                        ),
                        for (final pl in widget.pilaresCriterios)
                          Text(
                            '${pl['ok'] == true ? '✅' : '⚠️'} ${pl['titulo']}',
                            style: alnText(
                              12,
                              color: pl['ok'] == true ? _verde : _corMeta,
                              weight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (widget.alertas.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: _corMeta.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${widget.alertas.length} dica(s)',
                        style: alnText(11, color: _corMeta, weight: FontWeight.w700),
                      ),
                    ),
                  Icon(
                    _verDetalhes ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                    color: kAlnTextSec,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          if (_verDetalhes) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: kAlnBackground.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kAlnBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final pl in widget.pilaresCriterios)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        '${pl['ok'] == true ? '✅' : '○'} ${pl['emoji']} ${pl['titulo']} · ${pl['detalhe']}',
                        style: alnText(12.5),
                      ),
                    ),
                  if (widget.alertas.isNotEmpty) ...[
                    const Divider(color: kAlnBorder, height: 16),
                    for (final a in widget.alertas)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(a, style: alnText(12, color: _corMeta)),
                      ),
                  ],
                  const SizedBox(height: 8),
                  const ReferenciaTiposMeta(),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PilarFilterChip extends StatelessWidget {
  final String label;
  final String emoji;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _PilarFilterChip({
    required this.label,
    required this.emoji,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? kAlnPrimary.withValues(alpha: 0.22) : kAlnSurface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? kAlnPrimary : kAlnBorder,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 13)),
              const SizedBox(width: 6),
              Text(
                label,
                style: alnText(
                  12.5,
                  color: selected ? Colors.white : kAlnTextSec,
                  weight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: selected ? kAlnPrimary.withValues(alpha: 0.35) : kAlnSurfaceAlt,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$count',
                  style: alnText(11, color: Colors.white, weight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaCard extends ConsumerWidget {
  final MetaPlanner m;
  final List<Map<String, dynamic>> categorias;
  final Color corPilar;
  const _MetaCard({
    required this.m,
    required this.categorias,
    this.corPilar = _corMeta,
  });

  Color _corTipo(String? t) => switch (t) {
    'processo' => const Color(0xFF10B981),
    'consistencia' => const Color(0xFF8B5CF6),
    'resultado' => const Color(0xFFF59E0B),
    'jornada' => const Color(0xFF3B82F6),
    _ => kAlnTextSec,
  };

  Color _corRitmo(String? st) {
    if (st == null || st.isEmpty) return kAlnTextSec;
    if (st.startsWith('🟢') || st.startsWith('🏆')) return _verde;
    if (st.startsWith('🟡')) return _corMeta;
    if (st.startsWith('🔴')) return const Color(0xFFF87171);
    return const Color(0xFF94A3B8);
  }

  Future<void> _niveis(BuildContext context, WidgetRef ref) async {
    final re = TextEditingController(text: m.niveis['realista'] == null ? '' : _n(m.niveis['realista'] as num));
    final di = TextEditingController(text: m.niveis['dificil'] == null ? '' : _n(m.niveis['dificil'] as num));
    final au = TextEditingController(text: m.niveis['audacioso'] == null ? '' : _n(m.niveis['audacioso'] as num));
    final un = TextEditingController(text: m.unidade);
    String? cat = m.categoriaId;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('✅ Níveis · ${m.titulo}', style: alnText(16, weight: FontWeight.w700)),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ao bater um nível, o próximo vira o alvo ativo (a meta evolui com você).',
                  style: alnText(12, color: kAlnTextSec),
                ),
                const SizedBox(height: 10),
                for (final (c, l) in [(re, '🥉 Realista'), (di, '🥈 Difícil'), (au, '🚀 Audaciosa')])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TextField(
                      controller: c,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: alnText(14),
                      decoration: alnInputDecoration(label: l),
                    ),
                  ),
                TextField(
                  controller: un,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Unidade'),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final c in categorias)
                      ChoiceChip(
                        selected: cat == c['_id'],
                        showCheckmark: false,
                        label: Text('${c['emoji'] ?? ''} ${c['nome']}'),
                        onSelected: (s) => setD(() => cat = s ? c['_id'] as String? : null),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      await _mut(context, ref, 'definirNiveisMeta', {
        'id': m.id,
        'realista': re.text.trim(),
        'dificil': di.text.trim(),
        'audacioso': au.text.trim(),
        'unidade': un.text.trim(),
        'categoriaId': cat,
      }, ok: '✅ Níveis salvos');
    }
  }

  Future<void> _desdobrar(BuildContext context, WidgetRef ref) async {
    if (m.alvo == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Defina os níveis (alvo numérico) antes de desdobrar.')));
      return;
    }
    final sel = <String>{'trimestral', 'mensal', 'semanal'};
    final a = m.alvo!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('÷ Desdobrar · ${m.titulo}', style: alnText(16, weight: FontWeight.w700)),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cria as submetas do período atual. Os avanços entram na menor e somam para cima.',
                  style: alnText(12, color: kAlnTextSec),
                ),
                const SizedBox(height: 8),
                for (final (k, l, d) in [
                  ('trimestral', '🎯 Trimestral', 4),
                  ('mensal', '📅 Mensal', 12),
                  ('semanal', '🗓 Semanal', 48),
                ])
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: sel.contains(k),
                    onChanged: (v) => setD(() => v == true ? sel.add(k) : sel.remove(k)),
                    title: Text(
                      '$l = ${_n(a)} ÷ $d = ${_n((a / d * 100).round() / 100)} ${m.unidade ?? ''}',
                      style: alnText(13.5),
                    ),
                  ),
                Text(
                  '✅ Diária = ${_n(a)} ÷ 365 = ${_n((a / 365 * 100).round() / 100)} (calculada na Zona de Ação)',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Desdobrar')),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      await _mut(context, ref, 'desdobrarMeta', {
        'id': m.id,
        'niveis': sel.toList(),
      }, ok: 'As submetas deste período já existem.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = m.ritmo;
    final corTipo = _corTipo(m.tipo);
    final statusStr = (r['status'] as String?) ?? '';
    final corStatus = _corRitmo(statusStr);
    final alvoAtivo = m.alvo ?? (m.niveis['realista'] as num?) ?? 0;
    final pctAtivo = alvoAtivo == 0 ? 0.0 : (m.valor / alvoAtivo).clamp(0.0, 1.0);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: m.foco
              ? kAlnGold.withValues(alpha: 0.65)
              : corPilar.withValues(alpha: 0.25),
          width: m.foco ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── 1. CABEÇALHO DO CARD (Badge de Nível + Título + Status + Ações Rápidas) ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Badge de Tipo / Nível na Pirâmide
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => configurarTipoMeta(context, ref, m),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          color: corTipo.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: corTipo.withValues(alpha: 0.45)),
                        ),
                        child: Text(
                          m.tipoInfo != null
                              ? '${m.tipoEmoji} Nível ${m.tipoInfo!['nivel']} · ${m.tipoInfo!['titulo']}'
                              : '⚠️ Definir Tipo & Nível',
                          style: alnText(11, color: m.tipoInfo != null ? corTipo : kAlnGold, weight: FontWeight.w800),
                        ),
                      ),
                    ),
                    // Badge de Fonte de Medição
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: kAlnBackground.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: kAlnBorder),
                      ),
                      child: Text(
                        m.consistencia?['habito'] != null
                            ? '⚙️ Hábito: 💪 ${m.consistencia!['habito']}'
                            : (m.automatica ? '⚙️ Medição automática' : '✍️ Medição manual'),
                        style: alnText(11, color: kAlnTextSec, weight: FontWeight.w600),
                      ),
                    ),
                    // Badge de Status do Ritmo
                    if (statusStr.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          color: corStatus.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: corStatus.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          statusStr,
                          style: alnText(11, color: corStatus, weight: FontWeight.w800),
                        ),
                      ),
                    if (m.dataAlvo != null)
                      Text(
                        '📅 Prazo: ${_ddmm(m.dataAlvo)}/${m.dataAlvo!.substring(0, 4)}',
                        style: alnText(11, color: kAlnTextSec),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => context.push('/alinhamento/metas/${m.id}'),
                        child: Text(
                          '${m.foco ? '⭐ ' : ''}${m.titulo}',
                          style: alnText(16, weight: FontWeight.w800),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Valor Atual vs Alvo Ativo em destaque numérico
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              _n(m.valor),
                              style: alnText(18, color: Colors.white, weight: FontWeight.w900),
                            ),
                            Text(
                              ' / ${_n(m.alvo)} ${m.unidade ?? ''}',
                              style: alnText(13, color: _corMeta, weight: FontWeight.w800),
                            ),
                          ],
                        ),
                        if (r['diarioReplanejado'] != null)
                          Text(
                            'Cadência: ${_n(r['diarioReplanejado'] as num?)} ${m.unidade ?? ''}/dia',
                            style: alnText(11, color: kAlnTextSec),
                          ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          // ── 2. BARRA DE PROGRESSO + OS 3 NÍVEIS ELÁSTICOS (🥉 Realista · 🥈 Difícil · 🚀 Audaciosa) ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: pctAtivo,
                    minHeight: 8,
                    color: pctAtivo >= 1.0 ? _verde : corTipo,
                    backgroundColor: kAlnBackground,
                  ),
                ),
                const SizedBox(height: 10),
                // Grade dos 3 Níveis Elásticos clicável
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _niveis(context, ref),
                  child: Row(
                    children: [
                      for (final (i, (chave, emoji, rotulo)) in kNiveisMeta.indexed) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: Builder(
                            builder: (context) {
                              final valNivel = m.niveis[chave] as num?;
                              final isAlvoAtual = valNivel != null && m.alvo != null && valNivel == m.alvo;
                              final batido = valNivel != null && m.valor >= valNivel && valNivel > 0;
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: batido
                                      ? _verde.withValues(alpha: 0.15)
                                      : (isAlvoAtual
                                            ? _corMeta.withValues(alpha: 0.14)
                                            : kAlnBackground.withValues(alpha: 0.5)),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: batido
                                        ? _verde.withValues(alpha: 0.6)
                                        : (isAlvoAtual ? _corMeta.withValues(alpha: 0.55) : kAlnBorder),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Text(emoji, style: const TextStyle(fontSize: 14)),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            rotulo.toUpperCase(),
                                            style: alnText(
                                              9.5,
                                              color: isAlvoAtual ? _corMeta : kAlnTextSec,
                                              weight: FontWeight.w800,
                                            ),
                                          ),
                                          Text(
                                            valNivel == null ? 'Definir' : '${_n(valNivel)} ${m.unidade ?? ''}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: alnText(
                                              12,
                                              color: Colors.white,
                                              weight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (isAlvoAtual)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: _corMeta.withValues(alpha: 0.22),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          'ATIVO',
                                          style: alnText(8.5, color: _corMeta, weight: FontWeight.w900),
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── 3. CONEXÕES DA PIRÂMIDE (O que sustenta este Resultado ou o que esta meta apoia) ──
          if (m.apoiadores.isNotEmpty || m.tipo == 'resultado')
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: m.apoiadores.isNotEmpty
                  ? Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: _verde.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _verde.withValues(alpha: 0.3)),
                      ),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '🧱 Sustentada na base por:',
                            style: alnText(11.5, color: _verde, weight: FontWeight.w800),
                          ),
                          for (final a in m.apoiadores)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: kAlnSurface,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: kAlnBorder),
                              ),
                              child: Text(
                                '${kTiposMeta.firstWhere((t) => t.$1 == a['tipo'], orElse: () => ('', '•', '')).$2} ${a['titulo']}',
                                style: alnText(11.5, weight: FontWeight.w600),
                              ),
                            ),
                        ],
                      ),
                    )
                  : InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => configurarTipoMeta(context, ref, m),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: kAlnGold.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: kAlnGold.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.link_rounded, size: 15, color: kAlnGold),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Resultado sem base vinculada — vincule uma meta de Processo (✅) ou Consistência (💪)',
                                style: alnText(11.5, color: kAlnGold, weight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),

          // ── 4. DESDOBRAMENTO EM CICLOS MENORES (Trimestral · Mensal · Semanal) ──
          if (m.submetas.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: kAlnBackground.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: kAlnBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '➗ Desdobramento do Ciclo Atual',
                      style: alnText(11, color: kAlnTextSec, weight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    for (final s in m.submetas)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 108,
                              child: Text(
                                kRotuloCiclo[s.ciclo] ?? s.ciclo ?? '',
                                style: alnText(11.5, color: kAlnTextSec, weight: FontWeight.w600),
                              ),
                            ),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: LinearProgressIndicator(
                                  value: s.progresso / 100,
                                  minHeight: 6,
                                  color: s.progresso >= 100 ? _verde : const Color(0xFF60A5FA),
                                  backgroundColor: kAlnSurfaceAlt,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '${_n(s.valor)} / ${_n(s.alvo)} ${m.unidade ?? ''}',
                              style: alnText(11.5, weight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),

          const SizedBox(height: 10),
          const Divider(color: kAlnBorder, height: 1),

          // ── 5. BARRA DE AÇÕES DO CARD ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (!m.atingida && !m.automatica)
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: _corMeta.withValues(alpha: 0.18),
                            foregroundColor: _corMeta,
                          ),
                          onPressed: () => registrarAvanco(context, ref, m),
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: Text('Avanço ×', style: alnText(12, color: _corMeta, weight: FontWeight.w800)),
                        ),
                      TextButton.icon(
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: () => configurarTipoMeta(context, ref, m),
                        icon: const Icon(Icons.tune_rounded, size: 15, color: kAlnTextSec),
                        label: Text(
                          m.tipo == null ? '⚠️ Tipo & medição' : 'Tipo & medição',
                          style: alnText(12, color: m.tipo == null ? kAlnGold : kAlnTextSec, weight: FontWeight.w600),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: () => _niveis(context, ref),
                        icon: const Icon(Icons.equalizer_rounded, size: 15, color: kAlnTextSec),
                        label: Text(
                          m.temNiveis ? '3 Níveis' : '⚠️ 3 Níveis',
                          style: alnText(12, color: m.temNiveis ? kAlnTextSec : kAlnGold, weight: FontWeight.w600),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: () => _desdobrar(context, ref),
                        icon: const Icon(Icons.account_tree_outlined, size: 15, color: kAlnTextSec),
                        label: Text(
                          m.submetas.isEmpty ? 'Desdobrar ÷' : 'Ciclos (${m.submetas.length})',
                          style: alnText(12, color: kAlnTextSec, weight: FontWeight.w600),
                        ),
                      ),
                      if (m.submetas.isNotEmpty)
                        TextButton(
                          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                          onPressed: () => _mut(context, ref, 'replanejarMeta', {'id': m.id}),
                          child: Text('Replanejar 🔁', style: alnText(12, color: kAlnTextSec, weight: FontWeight.w600)),
                        ),
                      TextButton.icon(
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: () => context.push('/alinhamento/metas/${m.id}'),
                        icon: const Icon(Icons.open_in_new_rounded, size: 14, color: kAlnTextSec),
                        label: Text('Abrir', style: alnText(12, color: kAlnTextSec, weight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: m.pausada ? 'Reativar meta' : 'Pausar / Arquivar meta',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _mut(
                    context,
                    ref,
                    'pausarMetaPlanner',
                    {'id': m.id, 'pausada': !m.pausada},
                    ok: m.pausada ? '▶️ Meta reativada!' : '⏸️ Meta pausada / arquivada.',
                  ),
                  icon: Icon(
                    m.pausada ? Icons.play_circle_outline_rounded : Icons.pause_circle_outline_rounded,
                    color: m.pausada ? _verde : kAlnGold,
                    size: 20,
                  ),
                ),
                IconButton(
                  tooltip: 'Excluir meta',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => excluirMetaPlanner(context, ref, m),
                  icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171), size: 20),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Exclui a meta; se ela foi desdobrada, pergunta se leva junto as submetas (trimestral → mensal → semanal).
Future<void> excluirMetaPlanner(BuildContext context, WidgetRef ref, MetaPlanner m) async {
  final temSub = m.submetas.isNotEmpty;
  final escolha = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text('Excluir "${m.titulo}"?', style: alnText(17, weight: FontWeight.w800)),
      content: Text(
        temSub
            ? 'Esta meta foi desdobrada em ciclos menores. Quer excluir também as submetas (trimestral, mensal e semanal)?'
            : 'Esta ação não pode ser desfeita.',
        style: alnText(14, color: kAlnTextSec),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        if (temSub) TextButton(onPressed: () => Navigator.pop(ctx, 'so'), child: const Text('Só esta meta')),
        TextButton(
          onPressed: () => Navigator.pop(ctx, 'tudo'),
          child: Text(temSub ? 'Excluir com as submetas' : 'Excluir', style: const TextStyle(color: Color(0xFFF87171))),
        ),
      ],
    ),
  );
  if (escolha == null || !context.mounted) return;
  await _mut(context, ref, 'excluirMetaPlanner', {
    'id': m.id,
    'comDesdobramentos': escolha == 'tudo',
  }, ok: '🗑 Meta excluída');
  ref.invalidate(metasProvider);
  ref.invalidate(mapaDecomposicaoProvider);
}

/// Referência dos 4 tipos de meta (definição, exemplos e ciclo principal).
class ReferenciaTiposMeta extends ConsumerWidget {
  const ReferenciaTiposMeta({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(opcoesTiposMetaProvider)
      .maybeWhen(
        orElse: () => const SizedBox.shrink(),
        data: (op) => Container(
          decoration: _card(),
          child: ExpansionTile(
            collapsedIconColor: kAlnTextSec,
            iconColor: Colors.white,
            title: Text('🗺 Tipos de meta (níveis 1 a 4)', style: alnText(14, weight: FontWeight.w800)),
            subtitle: Text('Processo → Consistência → Resultado → Jornada', style: alnText(11.5, color: kAlnTextSec)),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            children: [
              for (final t in ((op['tipos'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${t['emoji']} ${t['titulo']} (nível ${t['nivel']})',
                        style: alnText(13.5, weight: FontWeight.w800),
                      ),
                      Text('${t['definicao']}', style: alnText(12.5)),
                      Text('Ex.: ${t['exemplos']}', style: alnText(11.5, color: kAlnTextSec)),
                      Text('⭕ ${t['ciclo']}', style: alnText(11.5, color: _corMeta)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
}
