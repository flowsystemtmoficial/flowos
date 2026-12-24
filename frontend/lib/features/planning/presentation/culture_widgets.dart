import 'package:flutter/material.dart';

import '../../alinhamento/presentation/alinhamento_theme.dart';
import '../data/culture_identity.dart';

/// Cor de cada capítulo (índice 0 = capa).
const kCultureColors = <Color>[
  Color(0xFF00E5FF),
  Color(0xFFF472B6),
  Color(0xFF00E5FF),
  Color(0xFFA78BFA),
  Color(0xFF34D399),
  Color(0xFFFBBF24),
];

/// Capa: nome, manifesto, quanto falta e ações.
class CultureHero extends StatelessWidget {
  final String name;
  final String manifesto;
  final int filled;
  final int total;
  final String? nextMissing;
  final ValueChanged<CultureField> onEdit;
  final VoidCallback onPrompt;
  final VoidCallback onImport;
  final VoidCallback onCopy;

  const CultureHero({
    super.key,
    required this.name,
    required this.manifesto,
    required this.filled,
    required this.total,
    required this.nextMissing,
    required this.onEdit,
    required this.onPrompt,
    required this.onImport,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final accent = kCultureColors[0];
    final ratio = total == 0 ? 0.0 : filled / total;

    final titulo = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('CONSTITUIÇÃO DA EMPRESA', style: alnText(11, weight: FontWeight.w800, color: accent, spacing: 2)),
      const SizedBox(height: 10),
      InkWell(
        onTap: () => onEdit(CultureField.companyName),
        borderRadius: BorderRadius.circular(8),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: Text(
              name.isEmpty ? 'Nome da empresa' : name,
              style: alnText(38, weight: FontWeight.w900, spacing: -1, color: name.isEmpty ? Colors.white30 : Colors.white),
            ),
          ),
          const SizedBox(width: 10),
          const Icon(Icons.edit_rounded, size: 18, color: Colors.white38),
        ]),
      ),
      const SizedBox(height: 12),
      InkWell(
        onTap: () => onEdit(CultureField.manifesto),
        borderRadius: BorderRadius.circular(8),
        child: Text(
          manifesto.isEmpty ? 'Toque para escrever o manifesto, ou gere tudo com a IA.' : '“$manifesto”',
          style: alnText(16, color: manifesto.isEmpty ? Colors.white38 : Colors.white70)
              .copyWith(height: 1.5, fontStyle: FontStyle.italic),
        ),
      ),
    ]);

    final anel = Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        width: 108,
        height: 108,
        child: Stack(fit: StackFit.expand, children: [
          CircularProgressIndicator(
            value: ratio,
            strokeWidth: 9,
            strokeCap: StrokeCap.round,
            backgroundColor: Colors.white10,
            color: accent,
          ),
          Center(child: Text('${(ratio * 100).round()}%', style: alnText(24, weight: FontWeight.w900))),
        ]),
      ),
      const SizedBox(height: 10),
      Text('$filled de $total blocos', style: alnText(12, color: kAlnTextSec)),
      if (nextMissing != null)
        Text('Falta: $nextMissing', style: alnText(12, color: accent, weight: FontWeight.w700)),
    ]);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF132B3A), kAlnSurface, Color(0xFF1F1633)],
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        LayoutBuilder(
          builder: (_, c) => c.maxWidth < 620
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [titulo, const SizedBox(height: 20), anel])
              : Row(children: [Expanded(child: titulo), const SizedBox(width: 24), anel]),
        ),
        const SizedBox(height: 22),
        Wrap(spacing: 10, runSpacing: 10, children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.black),
            onPressed: onPrompt,
            icon: const Icon(Icons.auto_awesome_rounded, size: 18),
            label: const Text('Preencher com IA'),
          ),
          OutlinedButton.icon(
            onPressed: onImport,
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('Importar resposta'),
          ),
          OutlinedButton.icon(
            onPressed: onCopy,
            icon: const Icon(Icons.copy_all_rounded, size: 18),
            label: const Text('Copiar documento'),
          ),
        ]),
      ]),
    );
  }
}

/// Um bloco da identidade: conteúdo preenchido ou convite para preencher.
class CultureFieldCard extends StatelessWidget {
  final CultureField field;
  final String value;
  final VoidCallback onEdit;
  final VoidCallback onPrompt;

  const CultureFieldCard({
    super.key,
    required this.field,
    required this.value,
    required this.onEdit,
    required this.onPrompt,
  });

  @override
  Widget build(BuildContext context) {
    final color = kCultureColors[field.chapter];
    final empty = value.trim().isEmpty;
    final limite = field == CultureField.neverDo;
    final accent = limite ? const Color(0xFFF87171) : color;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: limite && !empty ? accent.withValues(alpha: 0.06) : kAlnSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: empty ? Colors.white10 : accent.withValues(alpha: 0.28)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(field.title, style: alnText(16, weight: FontWeight.w800))),
          IconButton(
            tooltip: 'Editar',
            onPressed: onEdit,
            icon: Icon(Icons.edit_note_rounded, color: accent),
          ),
        ]),
        const SizedBox(height: 6),
        if (empty) ...[
          Text(field.hint, style: alnText(13, color: Colors.white38).copyWith(fontStyle: FontStyle.italic)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [
            TextButton(onPressed: onEdit, child: Text('Preencher', style: alnText(13, weight: FontWeight.w700, color: accent))),
            TextButton.icon(
              onPressed: onPrompt,
              icon: const Icon(Icons.auto_awesome_rounded, size: 14, color: Colors.white54),
              label: Text('Gerar com IA', style: alnText(13, color: Colors.white54)),
            ),
          ]),
        ] else
          _content(accent),
      ]),
    );
  }

  Widget _content(Color color) {
    final corpo = alnText(14.5, color: Colors.white.withValues(alpha: 0.9)).copyWith(height: 1.5);
    if (!field.isList) return SelectableText(value.trim(), style: corpo);

    final rows = [
      for (final l in cultureLines(value))
        field.columns.isEmpty ? [l] : cultureCells(l, field.columns.length),
    ];

    switch (field) {
      case CultureField.milestones:
        return Column(children: [
          for (var i = 0; i < rows.length; i++)
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Column(children: [
                  Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color.withValues(alpha: 0.14),
                      border: Border.all(color: color),
                    ),
                    child: Text('${rows[i][0]}a', style: alnText(13, weight: FontWeight.w900, color: color)),
                  ),
                  if (i < rows.length - 1) Expanded(child: Container(width: 2, color: color.withValues(alpha: 0.35))),
                ]),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(rows[i][1], style: corpo),
                      if (rows[i][2].isNotEmpty) Text(rows[i][2], style: alnText(12.5, color: kAlnTextSec)),
                    ]),
                  ),
                ),
              ]),
            ),
        ]);
      case CultureField.coreValues:
        return LayoutBuilder(builder: (_, c) {
          final cols = c.maxWidth >= 720 ? 3 : (c.maxWidth >= 460 ? 2 : 1);
          final w = (c.maxWidth - 10 * (cols - 1)) / cols;
          return Wrap(spacing: 10, runSpacing: 10, children: [
            for (final r in rows)
              Container(
                width: w,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: color.withValues(alpha: 0.2)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r[0], style: alnText(15, weight: FontWeight.w900, color: color)),
                  if (r[1].isNotEmpty) ...[const SizedBox(height: 6), Text(r[1], style: alnText(13, color: Colors.white70))],
                ]),
              ),
          ]);
        });
      case CultureField.rituals:
        return Column(children: [
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.repeat_rounded, size: 18, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(r[1].isEmpty ? r[0] : '${r[0]} · ${r[1]}', style: alnText(14, weight: FontWeight.w800)),
                    if (r[2].isNotEmpty) Text(r[2], style: alnText(13, color: kAlnTextSec)),
                  ]),
                ),
              ]),
            ),
        ]);
      default:
        final icon = field == CultureField.neverDo ? Icons.block_rounded : Icons.check_circle_outline_rounded;
        return Column(children: [
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon, size: 17, color: color),
                const SizedBox(width: 10),
                Expanded(child: Text(r[0], style: corpo)),
              ]),
            ),
        ]);
    }
  }
}

/// Cabeçalho "01 Alma" com a pergunta que o capítulo responde.
class CultureChapterTitle extends StatelessWidget {
  final int chapter;
  const CultureChapterTitle(this.chapter, {super.key});

  @override
  Widget build(BuildContext context) {
    final (name, question) = kCultureChapters[chapter - 1];
    return Padding(
      padding: const EdgeInsets.only(top: 36, bottom: 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Text('0$chapter', style: alnText(34, weight: FontWeight.w900, color: kCultureColors[chapter].withValues(alpha: 0.55))),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name.toUpperCase(), style: alnText(17, weight: FontWeight.w900, spacing: 2)),
            Text(question, style: alnText(12.5, color: kAlnTextSec)),
          ]),
        ),
      ]),
    );
  }
}
