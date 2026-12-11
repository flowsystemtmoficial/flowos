import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../data/capsulas.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';

String dataCapsula(String iso) =>
    '${iso.substring(8, 10)}/${iso.substring(5, 7)}/${iso.substring(0, 4)}';

class CapsulasScreen extends ConsumerStatefulWidget {
  const CapsulasScreen({super.key});
  @override
  ConsumerState<CapsulasScreen> createState() => _CapsulasScreenState();
}

class _CapsulasScreenState extends ConsumerState<CapsulasScreen> {
  String? _abrindo;
  Future<void> _abrir(Capsula c) async {
    setState(() => _abrindo = c.id);
    try {
      final conteudo = await ref.read(capsulasRepositoryProvider).abrir(c.id);
      ref.invalidate(capsulasProvider);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(conteudo['titulo'] as String),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (conteudo['mensagem'] != null)
                  SelectableText(conteudo['mensagem'] as String),
                if (conteudo['videoUrl'] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.play_circle_outline),
                      label: const Text('Assistir ao vídeo'),
                      onPressed: () async {
                        try {
                          if (!await launchUrl(
                            Uri.parse(conteudo['videoUrl'] as String),
                            mode: LaunchMode.externalApplication,
                          )) {
                            throw Exception('Não foi possível abrir o vídeo.');
                          }
                        } catch (e) {
                          if (mounted) _erro(e);
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Fechar'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) _erro(e);
    } finally {
      if (mounted) setState(() => _abrindo = null);
    }
  }

  void _erro(Object e) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(e.toString())));

  @override
  Widget build(BuildContext context) => AlnScaffold(
    backgroundColor: kAlnBackground,
    bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.zona),
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      title: const FlowAppBarTitle(
        title: 'Cápsula do tempo',
        icon: Icons.hourglass_bottom_rounded,
      ),
    ),
    body: ref
        .watch(capsulasProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Não foi possível carregar suas cápsulas.'),
                TextButton(
                  onPressed: () => ref.invalidate(capsulasProvider),
                  child: const Text('Tentar novamente'),
                ),
              ],
            ),
          ),
          data: (capsulas) => RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(capsulasProvider);
              await ref.read(capsulasProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Text(
                  'Uma mensagem para quem você vai se tornar.',
                  style: alnText(22, weight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  'Guarde suas expectativas, sonhos e um vídeo. Volte daqui a dois ou três anos para reencontrar seu eu de hoje.',
                  style: alnText(14, color: kAlnTextSec),
                ),
                const SizedBox(height: 24),
                if (capsulas.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Sua primeira cápsula começa com uma mensagem para o futuro. Use o Triforce Bot no canto inferior direito para selar uma nova cápsula.',
                      style: alnText(13, color: kAlnTextSec),
                    ),
                  ),
                for (final c in capsulas)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: kAlnPrimary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: kAlnPrimary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.titulo,
                          style: alnText(17, weight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${c.aberta
                              ? 'Revisitada'
                              : c.disponivel
                              ? 'Pronta para abrir'
                              : 'Selada'} · ${dataCapsula(c.abertura)}${c.temVideo ? ' · Com vídeo' : ''}',
                          style: alnText(13, color: kAlnTextSec),
                        ),
                        const SizedBox(height: 12),
                        if (c.disponivel)
                          OutlinedButton.icon(
                            onPressed: _abrindo != null
                                ? null
                                : () => _abrir(c),
                            icon: Icon(
                              c.aberta ? Icons.history : Icons.mail_outline,
                            ),
                            label: Text(
                              _abrindo == c.id
                                  ? 'Abrindo…'
                                  : c.aberta
                                  ? 'Revisitar'
                                  : 'Abrir cápsula',
                            ),
                          )
                        else
                          const Text(
                            '🔒 O conteúdo será liberado na data de abertura.',
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
  );
}
