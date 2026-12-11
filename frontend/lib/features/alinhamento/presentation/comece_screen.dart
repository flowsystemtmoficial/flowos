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
const _corFase = {'dia1': Color(0xFFF97316), 'semana1': Color(0xFF14B8A6), 'mes1': Color(0xFF8B5CF6)};

List<Map<String, dynamic>> _maps(dynamic v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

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
      await ref.read(alinhamentoRepositoryProvider).acaoDia('ocultarComeceAqui', {'oculto': oculto});
      ref.invalidate(comeceAquiProvider);
      if (oculto && mounted) context.go('/alinhamento/acao');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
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
      title: Text('🚀 Comece aqui', style: alnText(19, weight: FontWeight.w800)),
    ),
    body: ref
        .watch(comeceAquiProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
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
            if (!widget.forcar && !_redirecionado && (d['concluido'] == true || d['oculto'] == true)) {
              _redirecionado = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) context.go('/alinhamento/acao');
              });
            }
            final passos = _maps(d['passos']);
            final fases = _maps(d['fases']);
            final prox = d['proximo'] is Map ? Map<String, dynamic>.from(d['proximo'] as Map) : null;
            final feitos = (d['feitos'] as num?)?.toInt() ?? 0;
            final total = (d['total'] as num?)?.toInt() ?? 1;
            return RefreshIndicator(
              color: kAlnPrimary,
              onRefresh: () async => ref.invalidate(comeceAquiProvider),
              child: ListView(
                padding: const EdgeInsets.only(bottom: 48),
                children: [
                  AlnCentro(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Bem-vindo ao Triforce 👋', style: alnText(20, weight: FontWeight.w900)),
                        const SizedBox(height: 4),
                        Text(
                          'Não configure tudo de uma vez. Siga um passo por vez: cada um é marcado sozinho quando você conclui.',
                          style: alnText(13, color: kAlnTextSec),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: feitos / total,
                                  minHeight: 10,
                                  color: _verde,
                                  backgroundColor: kAlnSurfaceAlt,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '$feitos/$total',
                              style: alnText(15, weight: FontWeight.w900, color: _verde),
                            ),
                          ],
                        ),
                        if (prox != null) ...[const SizedBox(height: 14), _Proximo(p: prox)],
                        if (d['concluido'] == true) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: _card(borda: _verde),
                            child: Text(
                              '🎉 Dia 1 e Semana 1 concluídos! O app agora abre na Zona de Ação. Continue o Mês 1 quando quiser.',
                              style: alnText(13.5, weight: FontWeight.w600),
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        for (final f in fases) ...[
                          _Fase(
                            f: f,
                            passos: passos.where((p) => p['fase'] == f['chave']).toList(),
                            atual: d['faseAtual'] == f['chave'],
                            aberta: _aberta,
                            onAbrir: (k) => setState(() => _aberta = _aberta == k ? null : k),
                          ),
                          const SizedBox(height: 12),
                        ],
                        const SizedBox(height: 8),
                        Center(
                          child: TextButton(
                            onPressed: () => _ocultar(d['oculto'] != true),
                            child: Text(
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

class _Proximo extends ConsumerWidget {
  final Map<String, dynamic> p;
  const _Proximo({required this.p});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cor = _corFase[p['fase']] ?? kAlnPrimary;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [cor.withValues(alpha: 0.35), kAlnSurface]),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '👉 PRÓXIMO PASSO',
            style: alnText(11, weight: FontWeight.w900, color: cor, spacing: 1),
          ),
          const SizedBox(height: 6),
          Text('${p['emoji']} ${p['titulo']}', style: alnText(18, weight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text('${p['como']}', style: alnText(13.5)),
          const SizedBox(height: 4),
          Text('Por quê: ${p['porque']}', style: alnText(12, color: kAlnTextSec)),
          const SizedBox(height: 12),
          Row(
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: cor),
                onPressed: () => _abrir(context, ref, '${p['rota']}'),
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('Fazer agora'),
              ),
              const SizedBox(width: 10),
              Text('~${p['minutos']} min · ${p['progresso']}', style: alnText(12, color: kAlnTextSec)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Fase extends ConsumerWidget {
  final Map<String, dynamic> f;
  final List<Map<String, dynamic>> passos;
  final bool atual;
  final String? aberta;
  final ValueChanged<String> onAbrir;
  const _Fase({
    required this.f,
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
    return Container(
      decoration: _card(borda: ok ? _verde.withValues(alpha: 0.6) : (atual ? cor : null)),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${ok ? '✅ ' : ''}${f['titulo']}',
                  style: alnText(15.5, weight: FontWeight.w900, color: ok ? _verde : Colors.white),
                ),
              ),
              Text(
                '$feitos/$total',
                style: alnText(14, weight: FontWeight.w900, color: cor),
              ),
            ],
          ),
          Text('${f['sub']}', style: alnText(12, color: kAlnTextSec)),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: feitos / total,
              minHeight: 6,
              color: ok ? _verde : cor,
              backgroundColor: kAlnSurfaceAlt,
            ),
          ),
          const SizedBox(height: 8),
          for (final p in passos)
            _Passo(p: p, cor: cor, aberto: aberta == p['chave'], onAbrir: () => onAbrir('${p['chave']}')),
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
  const _Passo({required this.p, required this.cor, required this.aberto, required this.onAbrir});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ok = p['ok'] == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onAbrir,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                Icon(
                  ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  color: ok ? _verde : kAlnTextSec,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${p['emoji']} ${p['titulo']}',
                    style: alnText(
                      14,
                      weight: FontWeight.w600,
                      color: ok ? kAlnTextSec : Colors.white,
                    ).copyWith(decoration: ok ? TextDecoration.lineThrough : null),
                  ),
                ),
                Text('${p['progresso']}', style: alnText(11.5, color: kAlnTextSec)),
                Icon(aberto ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: kAlnTextSec, size: 20),
              ],
            ),
          ),
        ),
        if (aberto)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(left: 32, bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: cor.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Como: ${p['como']}', style: alnText(12.5)),
                const SizedBox(height: 4),
                Text('Por quê: ${p['porque']}', style: alnText(12, color: kAlnTextSec)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: () => _abrir(context, ref, '${p['rota']}'),
                      child: Text(ok ? 'Abrir' : 'Fazer agora'),
                    ),
                    const SizedBox(width: 10),
                    Text('~${p['minutos']} min', style: alnText(11.5, color: kAlnTextSec)),
                  ],
                ),
              ],
            ),
          ),
      ],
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
          final prox = d['proximo'] is Map ? Map<String, dynamic>.from(d['proximo'] as Map) : null;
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
                        Text('Comece aqui · ${d['feitos']}/${d['total']}', style: alnText(14, weight: FontWeight.w800)),
                        if (prox != null)
                          Text('Próximo: ${prox['emoji']} ${prox['titulo']}', style: alnText(12, color: kAlnTextSec)),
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
