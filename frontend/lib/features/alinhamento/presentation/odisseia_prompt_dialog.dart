import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import '../data/projeto.dart';
import 'alinhamento_theme.dart';
import 'triforce_equipe_screen.dart' show disponibilidadeDaEquipe, equipeProvider;

const _temasPadraoTrimestres = [
  'Trabalho duro',
  'Proteção e Nutrição',
  'Garantia de suprimentos (Solidez)',
  'Bônus',
];

String _fmtDate(DateTime? d) {
  if (d == null) return 'sem prazo';
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

String _buildAnnualPrompt({
  required int ano,
  required List<Meta> metas,
  required List<OpcaoRef> pilares,
  required List<Projeto> projetos,
  required String temaAno,
  required Map<String, dynamic> temasTrimestres,
  String disponibilidade = '',
}) {
  final pilarById = {for (final p in pilares) p.id: p.titulo};
  final metasAtivas = metas.where((m) => m.atingidaEm == null).toList();
  final projetosAtivos = projetos
      .where(
        (p) =>
            p.status == StatusProjeto.planejado ||
            p.status == StatusProjeto.emAndamento,
      )
      .toList();

  final dirAno = temasTrimestres['dir_ano']?.toString() ?? '';
  final sb = StringBuffer()
    ..writeln(
      'Atue como meu Estrategista Pessoal e Arquiteto de Execução Anual (Sistema Triforce · Plano Odisseia $ano).',
    )
    ..writeln(
      'Quero planejar o ano de $ano completo — do Tema Anual até os Trimestres, Objetivos, Metas, Projetos, Meses e Semanas — usando os meus dados reais abaixo.',
    )
    ..writeln();
  if (disponibilidade.isNotEmpty) {
    sb
      ..writeln('=== MINHA DISPONIBILIDADE ===')
      ..writeln(disponibilidade)
      ..writeln('O plano precisa caber nesse tempo: não planeje tarefas fora dele.')
      ..writeln();
  }
  sb
    ..writeln('=== 1. ESTADO ATUAL DO PLANO ODISSEIA ($ano) ===')
    ..writeln('• Tema do Ano atual: ${temaAno.isNotEmpty ? temaAno : "(ainda não definido)"}')
    ..writeln('• Direcionamento Central Sugerido: ${dirAno.isNotEmpty ? dirAno : "(ainda não definido)"}');

  for (var i = 0; i < 4; i++) {
    final t = temasTrimestres['${i + 1}']?.toString() ?? _temasPadraoTrimestres[i];
    final papel = temasTrimestres['papel_${i + 1}']?.toString() ?? '';
    final foco = temasTrimestres['foco_${i + 1}']?.toString() ?? '';
    sb.writeln(
      '• ${i + 1}º Trimestre: $t${papel.isNotEmpty ? ' | Papel Estratégico: $papel' : ''}${foco.isNotEmpty ? ' | Foco Dominante: $foco' : ''}',
    );
  }
  const mesesNomes = [
    'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho',
    'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro',
  ];
  final mesesPreenchidos = <String>[];
  for (var m = 1; m <= 12; m++) {
    final mTema = temasTrimestres['mes_${m}_tema']?.toString() ?? '';
    final mMarco = temasTrimestres['mes_${m}_marco']?.toString() ?? '';
    final mRev = temasTrimestres['mes_${m}_revisao']?.toString() ?? '';
    if (mTema.isNotEmpty || mMarco.isNotEmpty || mRev.isNotEmpty) {
      mesesPreenchidos.add(
        '  - ${mesesNomes[m - 1]}: Tema="${mTema.isEmpty ? '-' : mTema}" | Marco="${mMarco.isEmpty ? '-' : mMarco}" | Revisão="${mRev.isEmpty ? '-' : mRev}"',
      );
    }
  }
  if (mesesPreenchidos.isNotEmpty) {
    sb.writeln('• Meses já planejados:');
    for (final line in mesesPreenchidos) {
      sb.writeln(line);
    }
  }

  sb
    ..writeln()
    ..writeln('=== 2. MINHAS METAS ATIVAS (${metasAtivas.length}) ===');
  if (metasAtivas.isEmpty) {
    sb.writeln('• Nenhuma meta ativa cadastrada ainda.');
  } else {
    for (final m in metasAtivas) {
      final pilar = m.pillarId != null ? pilarById[m.pillarId] : null;
      final tags = <String>[
        if (m.foco) 'FOCO',
        if (m.audaciosa) 'AUDACIOSA',
        if (pilar != null) 'Pilar: $pilar',
        if (m.ciclo != null) 'Ciclo: ${m.ciclo!.label}',
      ];
      final alvoTxt = m.alvo != null
          ? '${m.atual}/${m.alvo} ${m.unidade ?? ''}'.trim()
          : '${m.progresso}%';
      sb.writeln(
        '• ${m.titulo} | Progresso: ${m.progresso}% ($alvoTxt) | Prazo: ${_fmtDate(m.dataAlvo)}${tags.isNotEmpty ? ' | ${tags.join(' · ')}' : ''}',
      );
    }
  }

  sb
    ..writeln()
    ..writeln('=== 3. MEUS PROJETOS / PLANOS DE AÇÃO (${projetosAtivos.length}) ===');
  if (projetosAtivos.isEmpty) {
    sb.writeln('• Nenhum projeto ativo/planejado cadastrado ainda.');
  } else {
    for (final p in projetosAtivos) {
      sb.writeln(
        '• ${p.icone ?? '📁'} ${p.titulo} | Status: ${p.status.label}${p.foco ? ' · FOCO' : ''} | Prazo: ${_fmtDate(p.prazo)}${p.expectativas != null && p.expectativas!.trim().isNotEmpty ? ' | Expectativa: ${p.expectativas!.trim()}' : ''}',
      );
    }
  }

  sb
    ..writeln()
    ..writeln('=== 4. COMO QUERO QUE VOCÊ ME AJUDE (PASSO A PASSO) ===')
    ..writeln('Conduza comigo, de forma objetiva e prática, as 5 etapas abaixo:')
    ..writeln('1. TEMA ANUAL ($ano): Com base nas minhas metas acima, sugira 3 opções de Tema/Palavra-chave do Ano e um direcionamento central.')
    ..writeln('2. TEMA DOS 4 TRIMESTRES (Q1, Q2, Q3, Q4): Defina o tema e o papel estratégico de cada trimestre (ex: construção, tração, consolidação, expansão).')
    ..writeln('3. OBJETIVOS, METAS E PROJETOS ALVO POR TRIMESTRE: Distribua minhas metas e projetos acima entre Q1, Q2, Q3 e Q4, apontando lacunas (metas sem projeto ou projetos sem meta).')
    ..writeln('4. PLANEJAMENTO MENSAL (Janeiro a Dezembro): Para cada mês, defina o marco principal (entregável do mês) e o foco da Revisão Mensal.')
    ..writeln('5. PLANEJAMENTO SEMANAL (Semanas 1 a 4 de cada mês): Quebre os marcos do 1º trimestre em entregas semanais claras (Semana 1, Semana 2, Semana 3 e Semana 4/Revisão).')
    ..writeln()
    ..writeln('Comece pela Etapa 1 (ou apresente um rascunho completo e me faça perguntas cirúrgicas para ajustarmos juntos).');

  return sb.toString();
}

Future<void> abrirGeradorPromptOdisseia(
  BuildContext context,
  WidgetRef ref, {
  required int anoInicial,
}) async {
  int anoSelecionado = anoInicial;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        return _OdisseiaPromptDialog(
          ano: anoSelecionado,
          onAnoChanged: (novoAno) => setDialogState(() => anoSelecionado = novoAno),
        );
      },
    ),
  );
}

class _OdisseiaPromptDialog extends ConsumerWidget {
  final int ano;
  final ValueChanged<int> onAnoChanged;

  const _OdisseiaPromptDialog({
    required this.ano,
    required this.onAnoChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metasAsync = ref.watch(metasProvider);
    final projetosAsync = ref.watch(projetosProvider);
    final anoAsync = ref.watch(anoProvider(ano));

    // Sem a equipe (erro ou sem cadastro), o prompt sai sem a disponibilidade.
    final equipeAsync = ref.watch(equipeProvider);

    final isLoading = metasAsync.isLoading ||
        projetosAsync.isLoading ||
        anoAsync.isLoading ||
        equipeAsync.isLoading;

    String? promptText;
    if (!isLoading) {
      final metasData = metasAsync.valueOrNull;
      final projetosData = projetosAsync.valueOrNull;
      final anoReg = anoAsync.valueOrNull;

      promptText = _buildAnnualPrompt(
        ano: ano,
        metas: metasData?.metas ?? const [],
        pilares: metasData?.pilares ?? const [],
        projetos: projetosData?.projetos ?? const [],
        temaAno: anoReg?.s('palavra') ?? '',
        temasTrimestres: anoReg?.m('temasTrimestres') ?? const {},
        disponibilidade: disponibilidadeDaEquipe(equipeAsync.valueOrNull),
      );
    }

    return Dialog(
      backgroundColor: const Color(0xFF14161D),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: kAlnBorder),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: kAlnPrimary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: Color(0xFFA78BFA),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Prompt IA • Planejamento Anual',
                          style: alnText(16, weight: FontWeight.w800),
                        ),
                        Text(
                          'Puxa suas metas, projetos e temas do Plano Odisseia automaticamente',
                          style: alnText(11.5, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                  DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: ano,
                      dropdownColor: const Color(0xFF1A1D26),
                      style: alnText(13, weight: FontWeight.w700),
                      items: [
                        for (var y = DateTime.now().year - 1;
                            y <= DateTime.now().year + 5;
                            y++)
                          DropdownMenuItem(value: y, child: Text('Ano $y')),
                      ],
                      onChanged: (v) {
                        if (v != null) onAnoChanged(v);
                      },
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: kAlnTextSec),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: isLoading
                    ? const Center(
                        child: CircularProgressIndicator(color: kAlnPrimary),
                      )
                    : Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0B0C10),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: kAlnBorder),
                        ),
                        child: SingleChildScrollView(
                          child: SelectableText(
                            promptText ?? '',
                            style: alnText(12.5, color: Colors.white70)
                                .copyWith(height: 1.5),
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 10,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: promptText == null
                        ? null
                        : () {
                            Clipboard.setData(ClipboardData(text: promptText!));
                            Navigator.pop(context);
                            context.go('/alinhamento/mentor');
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Prompt copiado! Cole no Mentor IA para planejar seu ano.',
                                ),
                                backgroundColor: kAlnPrimary,
                              ),
                            );
                          },
                    icon: const Icon(Icons.psychology_rounded, size: 17),
                    label: const Text('Copiar e abrir Mentor IA'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFA78BFA),
                      side: const BorderSide(color: kAlnPrimary),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: promptText == null
                        ? null
                        : () {
                            Clipboard.setData(ClipboardData(text: promptText!));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Prompt IA Anual copiado com sucesso!',
                                ),
                                backgroundColor: Color(0xFF10B981),
                              ),
                            );
                          },
                    icon: const Icon(Icons.copy_rounded, size: 17),
                    label: const Text('Copiar Prompt'),
                    style: FilledButton.styleFrom(
                      backgroundColor: kAlnPrimary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

