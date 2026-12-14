import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;

// 🚀 Comece aqui — onboarding guiado em 3 fases (Dia 1 · Semana 1 · Mês 1). Cada passo é marcado sozinho quando
// você conclui, leva à tela certa e explica o porquê. Ao concluir (ou ocultar), o app passa a abrir na Zona de Ação.

const _verde = Color(0xFF10B981);
const _corFase = {
  'dia1': Color(0xFFF97316),
  'semana1': Color(0xFF14B8A6),
  'mes1': Color(0xFF8B5CF6),
};

List<Map<String, dynamic>> _maps(dynamic v) => ((v as List?) ?? const [])
    .map((e) => Map<String, dynamic>.from(e as Map))
    .toList();

BoxDecoration _card({Color? borda}) => BoxDecoration(
  color: kAlnSurface,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: borda ?? kAlnBorder),
);

/// Abre uma tela do passo e, ao voltar, recalcula o checklist.
Future<void> _abrir(BuildContext context, WidgetRef ref, String rota) async {
  if (rota.startsWith('bot:')) {
    await abrirAssistente(context, fluxo: rota.substring(4));
  } else {
    await context.push(rota);
  }
  ref.invalidate(comeceAquiProvider);
}

class ComeceAquiScreen extends ConsumerStatefulWidget {
  /// true = abrir mesmo se já concluído/oculto (vindo de um atalho).
  final bool forcar;
  const ComeceAquiScreen({super.key, this.forcar = false});

  @override
  ConsumerState<ComeceAquiScreen> createState() => _ComeceAquiScreenState();
}

class _ComeceAquiScreenState extends ConsumerState<ComeceAquiScreen> {
  bool _redirecionado = false;
  String? _aberta;

  Future<void> _ocultar(bool oculto) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).acaoDia(
        'ocultarComeceAqui',
        {'oculto': oculto},
      );
      ref.invalidate(comeceAquiProvider);
      if (oculto && mounted) context.go('/alinhamento/acao');
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => AlnScaffold(
    backgroundColor: kAlnBackground,
    bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.comece),
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.flag_rounded, color: kAlnPrimary, size: 22),
          const SizedBox(width: 8),
          Text('Comece aqui', style: alnText(19, weight: FontWeight.w800)),
        ],
      ),
    ),
    body: ref
        .watch(comeceAquiProvider)
        .when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: kAlnPrimary),
          ),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    e.toString(),
                    style: alnText(13, color: kAlnTextSec),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => context.go('/alinhamento/acao'),
                    child: const Text('Ir para a Zona de Ação'),
                  ),
                ],
              ),
            ),
          ),
          data: (d) {
            // Concluído ou oculto: a tela inicial passa a ser a Zona de Ação.
            if (!widget.forcar &&
                !_redirecionado &&
                (d['concluido'] == true || d['oculto'] == true)) {
              _redirecionado = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) context.go('/alinhamento/acao');
              });
            }
            final passos = _maps(d['passos']);
            final fases = _maps(d['fases']);
            final prox = d['proximo'] is Map
                ? Map<String, dynamic>.from(d['proximo'] as Map)
                : null;
            final feitos = (d['feitos'] as num?)?.toInt() ?? 0;
            final total = (d['total'] as num?)?.toInt() ?? 1;

            Widget faseW(Map<String, dynamic> f, int i) => _Fase(
              f: f,
              indice: i + 1,
              passos: passos.where((p) => p['fase'] == f['chave']).toList(),
              atual: d['faseAtual'] == f['chave'],
              aberta: _aberta,
              onAbrir: (k) => setState(() => _aberta = _aberta == k ? null : k),
            );

            // Fase atual em largura total; as demais lado a lado no desktop.
            final idxAtual = fases.indexWhere(
              (f) => d['faseAtual'] == f['chave'],
            );
            final outras = [
              for (var i = 0; i < fases.length; i++)
                if (i != idxAtual) i,
            ];

            return RefreshIndicator(
              color: kAlnPrimary,
              onRefresh: () async => ref.invalidate(comeceAquiProvider),
              child: ListView(
                padding: const EdgeInsets.only(top: 8, bottom: 56),
                children: [
                  AlnCentro(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Hero(feitos: feitos, total: total, fases: fases),
                        if (prox != null) ...[
                          const SizedBox(height: 18),
                          _Proximo(p: prox),
                        ],
                        if (d['concluido'] == true) ...[
                          const SizedBox(height: 18),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: _verde.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: _verde.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.celebration_rounded,
                                  color: _verde,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Dia 1 e Semana 1 concluídos! O app agora abre na Zona de Ação. Continue o Mês 1 quando quiser.',
                                    style: alnText(
                                      13.5,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        if (idxAtual >= 0) ...[
                          faseW(fases[idxAtual], idxAtual),
                          const SizedBox(height: 16),
                        ],
                        LayoutBuilder(
                          builder: (context, c) {
                            if (c.maxWidth >= 900 && outras.length > 1) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (var k = 0; k < outras.length; k++) ...[
                                    if (k > 0) const SizedBox(width: 16),
                                    Expanded(
                                      child: faseW(fases[outras[k]], outras[k]),
                                    ),
                                  ],
                                ],
                              );
                            }
                            return Column(
                              children: [
                                for (final i in outras) ...[
                                  faseW(fases[i], i),
                                  const SizedBox(height: 16),
                                ],
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: TextButton.icon(
                            onPressed: () => _ocultar(d['oculto'] != true),
                            icon: Icon(
                              d['oculto'] == true
                                  ? Icons.visibility_rounded
                                  : Icons.visibility_off_outlined,
                              size: 16,
                              color: kAlnTextSec,
                            ),
                            label: Text(
                              d['oculto'] == true
                                  ? 'Voltar a abrir o app por aqui'
                                  : 'Já sei usar · ocultar e ir para a Zona de Ação',
                              style: alnText(13, color: kAlnTextSec),
                            ),
                          ),
                        ),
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

/// Chip compacto (ícone opcional + texto) usado em metadados.
class _Chip extends StatelessWidget {
  final String label;
  final Color cor;
  final IconData? icone;
  const _Chip({required this.label, required this.cor, this.icone});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: cor.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: cor.withValues(alpha: 0.3)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icone != null) ...[
          Icon(icone, size: 13, color: cor),
          const SizedBox(width: 5),
        ],
        Text(
          label,
          style: alnText(11.5, weight: FontWeight.w700, color: cor),
        ),
      ],
    ),
  );
}

/// Quadrado tintado com emoji (identidade visual de fase/passo).
class _EmojiBox extends StatelessWidget {
  final String emoji;
  final Color cor;
  final double size;
  const _EmojiBox({required this.emoji, required this.cor, this.size = 34});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: cor.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(size * 0.3),
    ),
    child: Text(emoji, style: TextStyle(fontSize: size * 0.5)),
  );
}

class _Hero extends StatelessWidget {
  final int feitos;
  final int total;
  final List<Map<String, dynamic>> fases;
  const _Hero({required this.feitos, required this.total, required this.fases});

  @override
  Widget build(BuildContext context) {
    final pct = total == 0 ? 0 : (feitos * 100 / total).round();
    final textos = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Bem-vindo ao Triforce 👋',
          style: alnText(24, weight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        Text(
          'Um passo por vez. Cada um é marcado sozinho quando você conclui.',
          style: alnText(13.5, color: kAlnTextSec),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final f in fases)
              _Chip(
                label:
                    '${'${f['titulo']}'.split('·').first.trim()}  ${f['feitos'] ?? 0}/${f['total'] ?? 0}',
                cor: _corFase[f['chave']] ?? kAlnPrimary,
              ),
          ],
        ),
      ],
    );
    final anel = SizedBox(
      width: 92,
      height: 92,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 92,
            height: 92,
            child: CircularProgressIndicator(
              value: total == 0 ? 0 : feitos / total,
              strokeWidth: 8,
              strokeCap: StrokeCap.round,
              color: _verde,
              backgroundColor: kAlnSurfaceAlt,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$pct%',
                style: alnText(20, weight: FontWeight.w900, color: _verde),
              ),
              Text('$feitos/$total', style: alnText(11, color: kAlnTextSec)),
            ],
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [kAlnPrimary.withValues(alpha: 0.22), kAlnSurface],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kAlnPrimary.withValues(alpha: 0.35)),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth < 560) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                textos,
                const SizedBox(height: 16),
                Center(child: anel),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: textos),
              const SizedBox(width: 24),
              anel,
            ],
          );
        },
      ),
    );
  }
}

class _Proximo extends ConsumerWidget {
  final Map<String, dynamic> p;
  const _Proximo({required this.p});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cor = _corFase[p['fase']] ?? kAlnPrimary;
    return Container(
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cor.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: cor.withValues(alpha: 0.18),
            blurRadius: 28,
            spreadRadius: -6,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: cor),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Chip(
                      label: 'PRÓXIMO PASSO',
                      cor: cor,
                      icone: Icons.bolt_rounded,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _EmojiBox(emoji: '${p['emoji']}', cor: cor, size: 44),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${p['titulo']}',
                                style: alnText(19, weight: FontWeight.w900),
                              ),
                              const SizedBox(height: 6),
                              Text('${p['como']}', style: alnText(13.5)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: kAlnSurfaceAlt,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.lightbulb_outline_rounded,
                            size: 15,
                            color: cor,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${p['porque']}',
                              style: alnText(12.5, color: kAlnTextSec),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: cor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => _abrir(context, ref, '${p['rota']}'),
                          icon: const Icon(
                            Icons.arrow_forward_rounded,
                            size: 18,
                          ),
                          label: Text(
                            'Fazer agora',
                            style: alnText(14, weight: FontWeight.w800),
                          ),
                        ),
                        _Chip(
                          label: '~${p['minutos']} min',
                          cor: kAlnTextSec,
                          icone: Icons.schedule_rounded,
                        ),
                        _Chip(
                          label: '${p['progresso']}',
                          cor: kAlnTextSec,
                          icone: Icons.flag_outlined,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _iconeFase = {
  'dia1': Icons.wb_sunny_rounded,
  'semana1': Icons.date_range_rounded,
  'mes1': Icons.calendar_month_rounded,
};

class _Fase extends ConsumerWidget {
  final Map<String, dynamic> f;
  final int indice;
  final List<Map<String, dynamic>> passos;
  final bool atual;
  final String? aberta;
  final ValueChanged<String> onAbrir;
  const _Fase({
    required this.f,
    required this.indice,
    required this.passos,
    required this.atual,
    required this.aberta,
    required this.onAbrir,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cor = _corFase[f['chave']] ?? kAlnPrimary;
    final feitos = (f['feitos'] as num?)?.toInt() ?? 0;
    final total = (f['total'] as num?)?.toInt() ?? 1;
    final ok = feitos >= total;
    final corBorda = ok
        ? _verde.withValues(alpha: 0.55)
        : (atual ? cor : kAlnBorder);
    return Container(
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: corBorda),
        boxShadow: atual && !ok
            ? [
                BoxShadow(
                  color: cor.withValues(alpha: 0.14),
                  blurRadius: 24,
                  spreadRadius: -8,
                ),
              ]
            : null,
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: (ok ? _verde : cor).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  ok
                      ? Icons.check_rounded
                      : (_iconeFase[f['chave']] ?? Icons.flag_rounded),
                  color: ok ? _verde : cor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${f['titulo']}',
                      style: alnText(
                        15.5,
                        weight: FontWeight.w900,
                        color: ok ? _verde : Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text('${f['sub']}', style: alnText(12, color: kAlnTextSec)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _Chip(label: '$feitos/$total', cor: ok ? _verde : cor),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : feitos / total,
              minHeight: 8,
              color: ok ? _verde : cor,
              backgroundColor: kAlnSurfaceAlt,
            ),
          ),
          const SizedBox(height: 10),
          for (final p in passos)
            _Passo(
              p: p,
              cor: cor,
              aberto: aberta == p['chave'],
              onAbrir: () => onAbrir('${p['chave']}'),
            ),
        ],
      ),
    );
  }
}

class _Passo extends ConsumerWidget {
  final Map<String, dynamic> p;
  final Color cor;
  final bool aberto;
  final VoidCallback onAbrir;
  const _Passo({
    required this.p,
    required this.cor,
    required this.aberto,
    required this.onAbrir,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ok = p['ok'] == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: aberto ? cor.withValues(alpha: 0.07) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            hoverColor: Colors.white.withValues(alpha: 0.04),
            onTap: onAbrir,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    ok
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: ok ? _verde : kAlnTextSec,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Opacity(
                    opacity: ok ? 0.55 : 1,
                    child: _EmojiBox(
                      emoji: '${p['emoji']}',
                      cor: cor,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${p['titulo']}',
                      style: alnText(
                        14,
                        weight: ok ? FontWeight.w500 : FontWeight.w700,
                        color: ok ? kAlnTextSec : Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${p['progresso']}',
                    style: alnText(
                      11.5,
                      weight: FontWeight.w700,
                      color: ok ? _verde : kAlnTextSec,
                    ),
                  ),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: aberto ? 0.5 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: const Icon(
                      Icons.expand_more_rounded,
                      color: kAlnTextSec,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: !aberto
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(50, 0, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: 'Como  ',
                                style: alnText(
                                  12.5,
                                  weight: FontWeight.w800,
                                  color: cor,
                                ),
                              ),
                              TextSpan(text: '${p['como']}'),
                            ],
                          ),
                          style: alnText(12.5),
                        ),
                        const SizedBox(height: 6),
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: 'Por quê  ',
                                style: alnText(
                                  12,
                                  weight: FontWeight.w800,
                                  color: kAlnTextSec,
                                ),
                              ),
                              TextSpan(text: '${p['porque']}'),
                            ],
                          ),
                          style: alnText(12, color: kAlnTextSec),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 10,
                          runSpacing: 6,
                          children: [
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: cor,
                                side: BorderSide(
                                  color: cor.withValues(alpha: 0.6),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: () =>
                                  _abrir(context, ref, '${p['rota']}'),
                              child: Text(ok ? 'Abrir' : 'Fazer agora'),
                            ),
                            _Chip(
                              label: '~${p['minutos']} min',
                              cor: kAlnTextSec,
                              icone: Icons.schedule_rounded,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Atalho compacto para a Zona de Alinhamento enquanto o onboarding não terminou.
class ComeceAquiAtalho extends ConsumerWidget {
  const ComeceAquiAtalho({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(comeceAquiProvider)
      .maybeWhen(
        orElse: () => const SizedBox.shrink(),
        data: (d) {
          if (d['concluido'] == true) return const SizedBox.shrink();
          final prox = d['proximo'] is Map
              ? Map<String, dynamic>.from(d['proximo'] as Map)
              : null;
          return InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => context.push('/alinhamento/comece?ver=1'),
            child: Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: _card(borda: const Color(0xFFF97316)),
              child: Row(
                children: [
                  const Text('🚀', style: TextStyle(fontSize: 22)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Comece aqui · ${d['feitos']}/${d['total']}',
                          style: alnText(14, weight: FontWeight.w800),
                        ),
                        if (prox != null)
                          Text(
                            'Próximo: ${prox['emoji']} ${prox['titulo']}',
                            style: alnText(12, color: kAlnTextSec),
                          ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: kAlnTextSec),
                ],
              ),
            ),
          );
        },
      );
}
