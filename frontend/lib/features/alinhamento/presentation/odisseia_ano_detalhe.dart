import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/vida.dart';
import 'alinhamento_theme.dart';
import 'odisseia_trimestre_mapa.dart';

const _ramo = Color(0xFFE11D48);
const _temas = [
  'Trabalho duro',
  'Proteção e Nutrição',
  'Garantia de suprimentos (Solidez)',
  'Bônus',
];
const _periodos = [
  'Janeiro · Fevereiro · Março',
  'Abril · Maio · Junho',
  'Julho · Agosto · Setembro',
  'Outubro · Novembro · Dezembro',
];

class OdisseiaAnoDetalhe extends ConsumerStatefulWidget {
  final int ano;
  const OdisseiaAnoDetalhe({super.key, required this.ano});

  @override
  ConsumerState<OdisseiaAnoDetalhe> createState() => _OdisseiaAnoCardState();
}

class _OdisseiaAnoCardState extends ConsumerState<OdisseiaAnoDetalhe> {
  int get _ano => widget.ano;
  int? _aberto;

  String _temaTrimestre(int i) =>
      ref.read(anoProvider(_ano)).value?.m('temasTrimestres')['${i + 1}']
          as String? ??
      _temas[i];

  Future<void> _editarTema(String tema, {int? trimestre}) async {
    final controller = TextEditingController(text: tema);
    final novo = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text(
          trimestre == null
              ? 'Tema de $_ano'
              : 'Tema do ${trimestre + 1}º trimestre · $_ano',
          style: alnText(18, weight: FontWeight.w800),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          style: alnText(16),
          decoration: const InputDecoration(
            labelText: 'Direcionamento e alcance',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    // O campo permanece montado durante a animação de fechamento do diálogo.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    controller.dispose();
    if (novo == null || !mounted) return;
    try {
      await ref
          .read(alinhamentoRepositoryProvider)
          .acaoDia(
            trimestre == null ? 'salvarAnoRegistro' : 'salvarTemaTrimestre',
            trimestre == null
                ? {'ano': _ano, 'palavra': novo}
                : {'ano': _ano, 'trimestre': trimestre + 1, 'tema': novo},
          );
      ref.invalidate(anoProvider(_ano));
      ref.invalidate(anosProvider);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível salvar o tema. Tente novamente.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ano = ref.watch(anoProvider(_ano));
    final ciclos = ref.watch(ciclosProvider);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.07),
            Colors.white.withValues(alpha: 0.02),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Meu ano · Plano Odisseia',
                  style: alnText(16, weight: FontWeight.w800),
                ),
              ),
              Text('$_ano', style: alnText(14, weight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 12),
          ano.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => TextButton(
              onPressed: () => ref.invalidate(anoProvider(_ano)),
              child: const Text(
                'Não foi possível carregar o ano. Tentar novamente',
              ),
            ),
            data: (a) {
              final tema = a.s('palavra') ?? '';
              final raiz = Material(
                color: Colors.white.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _editarTema(tema),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ano $_ano: ${tema.isEmpty ? 'Definir tema do ano' : tema}',
                          style: alnText(21, weight: FontWeight.w900),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Direcionamento e alcance',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Bem-estar · Aprendizado · Carreira',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                        const SizedBox(height: 12),
                        const Icon(
                          Icons.edit_outlined,
                          size: 18,
                          color: kAlnTextSec,
                        ),
                      ],
                    ),
                  ),
                ),
              );
              return LayoutBuilder(
                builder: (context, constraints) {
                  final ramos = Column(
                    children: [
                      for (var i = 0; i < 4; i++)
                        _trimestre(i, ciclos.value ?? []),
                    ],
                  );
                  if (constraints.maxWidth < 680) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [raiz, const SizedBox(height: 12), ramos],
                    );
                  }
                  return Row(
                    children: [
                      SizedBox(width: constraints.maxWidth * 0.34, child: raiz),
                      SizedBox(
                        width: 64,
                        height: 288,
                        child: CustomPaint(painter: _RamosAnoPainter()),
                      ),
                      Expanded(child: ramos),
                    ],
                  );
                },
              );
            },
          ),
          if (ciclos.isLoading)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(),
            ),
          if (ciclos.hasError)
            TextButton(
              onPressed: () => ref.invalidate(ciclosProvider),
              child: const Text(
                'Não foi possível carregar os ciclos. Tentar novamente',
              ),
            ),
          if (_aberto != null && ciclos.hasValue) _detalhes(ciclos.value ?? []),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => context.push('/alinhamento/anos/$_ano'),
            child: const Text('Abrir revisão e resultados do ano →'),
          ),
        ],
      ),
    );
  }

  List<Ciclo> _ciclosTrimestre(List<Ciclo> ciclos, int trimestre) => ciclos
      .where(
        (c) =>
            c.inicio.isBefore(DateTime(_ano, (trimestre + 1) * 3 + 1)) &&
            !c.fim.isBefore(DateTime(_ano, trimestre * 3 + 1)),
      )
      .toList();

  Widget _trimestre(int i, List<Ciclo> ciclos) {
    final atual =
        DateTime.now().year == _ano && (DateTime.now().month - 1) ~/ 3 == i;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 72),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _aberto = _aberto == i ? null : i),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Row(
              children: [
                Container(width: 18, height: 3, color: _ramo),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${i + 1}º Trimestre: ${_temaTrimestre(i)}',
                        style: alnText(14, weight: FontWeight.w800),
                      ),
                      if (atual)
                        Text(
                          'Você está aqui',
                          style: alnText(11, color: _ramo),
                        ),
                    ],
                  ),
                ),
                Tooltip(
                  message: 'Ciclos vinculados a este trimestre',
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _ramo.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${_ciclosTrimestre(ciclos, i).length}',
                      style: alnText(12, weight: FontWeight.w700),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Editar tema do ${i + 1}º trimestre',
                  onPressed: () => _editarTema(_temaTrimestre(i), trimestre: i),
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 17,
                    color: kAlnTextSec,
                  ),
                ),
                Icon(
                  _aberto == i ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                  color: kAlnTextSec,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _detalhes(List<Ciclo> ciclos) {
    final itens = _ciclosTrimestre(ciclos, _aberto!);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _ramo.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _ramo.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OdisseiaTrimestreMapa(
            ano: _ano,
            trimestre: _aberto!,
            tema: _temaTrimestre(_aberto!),
          ),
          const SizedBox(height: 12),
          Text(
            _periodos[_aberto!],
            style: alnText(13, weight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (itens.isEmpty)
            Text(
              'Nenhum ciclo planejado para este trimestre.',
              style: alnText(12, color: kAlnTextSec),
            ),
          for (final ciclo in itens)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(ciclo.titulo, style: alnText(14)),
              subtitle: Text(
                ciclo.status,
                style: alnText(12, color: kAlnTextSec),
              ),
              trailing: const Icon(Icons.arrow_forward, size: 18),
              onTap: () => context.push(
                '/alinhamento/trimestre?ciclo=${Uri.encodeQueryComponent(ciclo.id)}',
              ),
            ),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: () => context.push('/alinhamento/ciclos'),
                child: const Text('Gerenciar ciclos'),
              ),
              TextButton(
                onPressed: () => context.push('/alinhamento/meses'),
                child: const Text('Revisar meses'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RamosAnoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final tinta = Paint()
      ..color = _ramo
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < 4; i++) {
      final y = (i + 0.5) * size.height / 4;
      canvas.drawPath(
        Path()
          ..moveTo(0, size.height / 2)
          ..cubicTo(
            size.width * 0.4,
            size.height / 2,
            size.width * 0.45,
            y,
            size.width,
            y,
          ),
        tinta,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RamosAnoPainter oldDelegate) => false;
}
