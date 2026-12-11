import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/flow_app_bar_title.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'inicio_jornada_cards.dart';
import 'inicio_semana_card.dart';

class InicioScreen extends StatelessWidget {
  const InicioScreen({super.key});

  @override
  Widget build(BuildContext context) => AlnScaffold(
    navIndex: AlnBottomNav.inicio,
    appBar: AppBar(
      backgroundColor: kAlnBackground,
      title: const FlowAppBarTitle(icon: Icons.home_rounded, title: 'Início'),
    ),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1280),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _BoasVindasCard(),
              const SizedBox(height: 24),
              const InicioJornadaCards(),
              const SizedBox(height: 24),
              const InicioSemanaCard(),
            ],
          ),
        ),
      ),
    ),
  );
}

class _BoasVindasCard extends StatelessWidget {
  const _BoasVindasCard();

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white.withValues(alpha: .12)),
      gradient: const LinearGradient(
        colors: [Color(0xF5111023), Color(0xED292044)],
      ),
    ),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final compacto = constraints.maxWidth < 760;
        const texto = _BoasVindasTexto();
        const guia = _GuiaCard();
        return Padding(
          padding: EdgeInsets.all(compacto ? 24 : 44),
          child: compacto
              ? const Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [texto, SizedBox(height: 32), guia],
                )
              : const Row(
                  children: [
                    Expanded(flex: 6, child: texto),
                    SizedBox(width: 48),
                    Expanded(flex: 4, child: guia),
                  ],
                ),
        );
      },
    ),
  );
}

class _BoasVindasTexto extends StatelessWidget {
  const _BoasVindasTexto();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '• BOM TE VER POR AQUI',
        style: alnText(10, color: const Color(0xFFC4B5FD), spacing: 2),
      ),
      const SizedBox(height: 20),
      Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: 'Você entrou\npara '),
            TextSpan(
              text: 'construir.',
              style: const TextStyle(
                fontStyle: FontStyle.italic,
                color: Color(0xFFC4B5FD),
              ),
            ),
          ],
        ),
        style: alnText(
          40,
          weight: FontWeight.w400,
        ).copyWith(height: 1.12, letterSpacing: -1.2),
      ),
      const SizedBox(height: 18),
      Text(
        'Seu plano, seus próximos passos e o que aprender esta semana — tudo começa aqui.',
        style: alnText(
          13,
          color: const Color(0xFFB5B1C5),
        ).copyWith(height: 1.7),
      ),
      const SizedBox(height: 26),
      Wrap(
        spacing: 10,
        runSpacing: 12,
        children: [
          FilledButton.icon(
            onPressed: () => context.go('/alinhamento/comece?ver=1'),
            icon: const Icon(Icons.play_arrow_rounded, size: 18),
            label: const Text('Explorar o Triforce'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF7960E8),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => context.go('/alinhamento/acao'),
            icon: const Icon(Icons.arrow_forward_rounded, size: 16),
            label: const Text('Ir para meu plano'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: .05),
              side: BorderSide(color: Colors.white.withValues(alpha: .18)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
    ],
  );
}

class _GuiaCard extends StatelessWidget {
  const _GuiaCard();

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    borderRadius: BorderRadius.circular(14),
    clipBehavior: Clip.antiAlias,
    child: Ink(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: .15)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF101020), Color(0xFF493375)],
        ),
      ),
      child: InkWell(
        onTap: () => context.go('/alinhamento/comece?ver=1'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '△ TRIFORCE',
                style: alnText(11, weight: FontWeight.w700, spacing: 2),
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'CONSTRUA\nSUA PRÓXIMA\nCONQUISTA',
                      style: alnText(
                        25,
                        weight: FontWeight.w800,
                      ).copyWith(height: 1.1),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const CircleAvatar(
                    radius: 26,
                    backgroundColor: Color(0xFF7960E8),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Text(
                'Seu primeiro passo no Triforce',
                style: alnText(12, weight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Conheça o método · Comece aqui',
                style: alnText(11, color: const Color(0xFFB5B1C5)),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
