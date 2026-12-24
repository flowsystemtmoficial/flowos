import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flow_os/features/imobgrowth/data/imob_push.dart';
import 'package:flow_os/features/imobgrowth/data/imob_runtime_config.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/core/screens/screen_access.dart';
import 'package:flow_os/core/theme/design_tokens.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_theme.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_top_bar.dart';

export 'package:flow_os/features/imobgrowth/presentation/imob_theme.dart';

/// Texto padrão do app. Sem [color], herda a do tema (ou a do botão onde estiver).
/// A fonte vem do Design System; título a partir de 18.
TextStyle imobText(double size, {FontWeight weight = FontWeight.w500, Color? color}) => GoogleFonts.getFont(
      size >= 18 ? ImobFonts.heading : ImobFonts.body,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: 1.3,
    );

/// Caixa cinza pulsante usada como "esqueleto" enquanto os dados carregam.
class ImobSkeleton extends StatefulWidget {
  final double? width;
  final double height;
  final double radius;
  const ImobSkeleton({super.key, this.width, required this.height, this.radius = 16});

  @override
  State<ImobSkeleton> createState() => _ImobSkeletonState();
}

class _ImobSkeletonState extends State<ImobSkeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, _) => Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            color: Color.lerp(context.imob.surface, context.imob.surfaceAlt, 0.3 + 0.7 * _c.value),
          ),
        ),
      );
}

/// Lista de cards "esqueleto" (imóveis/leads) para o estado de carregamento.
class ImobListSkeleton extends StatelessWidget {
  final int count;
  final double itemHeight;
  const ImobListSkeleton({super.key, this.count = 3, this.itemHeight = 250});

  @override
  Widget build(BuildContext context) => ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 56, 16, 0),
        children: [
          const ImobSkeleton(height: 28, width: 180, radius: 10),
          const SizedBox(height: 16),
          const ImobSkeleton(height: 96, radius: 22),
          const SizedBox(height: 12),
          for (var i = 0; i < count; i++) ...[
            ImobSkeleton(height: itemHeight, radius: 22),
            const SizedBox(height: 14),
          ],
        ],
      );
}

/// Cor de destaque: a do corretor; sem cor escolhida, a primária do Design System.
Color imobAccent(WidgetRef ref) {
  // O banco grava este azul por padrão, então ele conta como "não escolheu".
  const fallback = Color(0xFF0EA5E9);
  final chosen = ref.watch(imobMyTenantProvider).valueOrNull?.color ?? ImobAccentCache.color;
  final system = ref.watch(designTokensProvider)?.color('primary');
  final whiteLabel = ref.watch(imobRuntimeConfigProvider) != null;
  var color = chosen ?? fallback;
  if (!whiteLabel && color.toARGB32() == fallback.toARGB32()) color = system ?? color;
  // No claro, cor muito clara (amarelo) some no fundo branco: escurece.
  if (imobIsLight(ref) && color.computeLuminance() > 0.45) {
    color = HSLColor.fromColor(color).withLightness(0.28).toColor();
  }
  return color;
}

void imobSnack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg, style: const TextStyle(color: Colors.white)),
    backgroundColor: error ? context.imob.danger : context.imob.success,
  ));
}

/// Cor de texto legível sobre a cor da marca (amarelo → preto, azul → branco).
Color imobOn(Color c) => c.computeLuminance() > 0.5 ? const Color(0xFF0B0F17) : Colors.white;

/// Fundo com brilho (glow) da cor da marca.
class ImobBackdrop extends StatelessWidget {
  final Color accent;
  final Widget child;
  const ImobBackdrop({super.key, required this.accent, required this.child});

  @override
  Widget build(BuildContext context) => Stack(children: [
        // Glows estáticos em camada própria: não são repintados a cada frame de rolagem.
        Positioned.fill(
          child: RepaintBoundary(
            child: IgnorePointer(
              child: Stack(children: [
                Positioned.fill(child: ColoredBox(color: context.imob.bg)),
                Positioned(
                  top: -180,
                  right: -120,
                  child: Container(
                    width: 520,
                    height: 520,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [accent.withValues(alpha: 0.20), accent.withValues(alpha: 0)]),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -220,
                  left: -160,
                  child: Container(
                    width: 460,
                    height: 460,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [accent.withValues(alpha: 0.09), accent.withValues(alpha: 0)]),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
        Positioned.fill(child: child),
      ]);
}

/// Shell do app ImobGrowth: barra superior (computador) ou barra inferior (celular).
class ImobShell extends ConsumerWidget {
  final Widget child;
  final String location;
  const ImobShell({super.key, required this.child, required this.location});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = imobAccent(ref);
    final acting = ref.watch(imobActingTenantSlugProvider);
    final tenant = ref.watch(imobMyTenantProvider).valueOrNull;
    final wide = MediaQuery.sizeOf(context).width >= kImobWideWidth;
    // Admin gerenciando um cliente não deve receber a agenda dele.
    if (acting == null && tenant != null) {
      ImobPush.sync(tenantId: tenant.id, memberId: tenant.memberId, isManager: tenant.isManager);
    }

    final content = Column(children: [
      if (acting != null)
        Material(
          color: const Color(0xFF7C2D12),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(children: [
                const Icon(Icons.admin_panel_settings_rounded, size: 18, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Modo admin · gerenciando ${tenant?.name ?? acting}',
                      style: imobText(12.5, weight: FontWeight.w700, color: Colors.white)),
                ),
                TextButton(
                  onPressed: () {
                    ref.read(imobActingTenantSlugProvider.notifier).state = null;
                    context.go('/alinhamento/operacao/clientes');
                  },
                  child: Text('Voltar ao Triforce', style: imobText(12, weight: FontWeight.w700, color: Colors.white)),
                ),
              ]),
            ),
          ),
        ),
      if (wide) ImobTopBar(accent: accent, location: location),
      Expanded(child: wide ? MediaQuery.removePadding(context: context, removeTop: true, child: child) : child),
    ]);

    return ImobThemeScope(
      accent: accent,
      child: Scaffold(
        backgroundColor: context.imob.bg,
        body: ImobBackdrop(
          accent: accent,
          child: content,
        ),
        // Ficha e novo atendimento ocupam a tela toda no celular.
        bottomNavigationBar: wide || location.startsWith('/imobgrowth/leads/')
            ? null
            : _BottomNav(accent: accent, location: location),
      ),
    );
  }
}

/// Barra inferior do celular: Início, Indicadores, Atendimentos, Imóveis e Menu.
class _BottomNav extends ConsumerWidget {
  final Color accent;
  final String location;
  const _BottomNav({required this.accent, required this.location});

  static const _tabs = [
    (path: '/imobgrowth/inicio', icon: Icons.dashboard_outlined, label: 'Início'),
    (path: '/imobgrowth/indicadores', icon: Icons.insights_outlined, label: 'Indicadores'),
    (path: '/imobgrowth/leads', icon: Icons.assignment_ind_outlined, label: 'Atendimentos'),
    (path: '/imobgrowth/imoveis', icon: Icons.home_outlined, label: 'Imóveis'),
    (path: '/imobgrowth/menu', icon: Icons.menu_rounded, label: 'Menu'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allowed = ref.watch(screenGateProvider);
    final tabs = _tabs.where((t) => allowed(t.path)).toList();
    // Tudo que não é uma das outras abas foi aberto pelo Menu.
    var index = tabs.indexWhere((t) => location.startsWith(t.path));
    if (index < 0) index = tabs.length - 1;
    return Container(
      decoration: BoxDecoration(
        color: context.imob.surface,
        border: Border(top: BorderSide(color: context.imob.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(children: [
          for (var i = 0; i < tabs.length; i++)
            Expanded(
              child: InkWell(
                onTap: () => context.go(tabs[i].path),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(tabs[i].icon, size: 22, color: i == index ? accent : context.imob.textSec),
                    const SizedBox(height: 3),
                    // Com cinco abas, o nome encolhe em tela estreita em vez de cortar.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(tabs[i].label,
                          maxLines: 1,
                          style: imobText(11,
                              weight: i == index ? FontWeight.w800 : FontWeight.w600,
                              color: i == index ? accent : context.imob.textSec)),
                    ),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Folha "Novo": imóvel ou atendimento.
void showImobCreateSheet(BuildContext context, Color accent) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.imob.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: context.imob.border, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 16),
          ListTile(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            leading: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(14)),
              child: Icon(Icons.add_home_rounded, color: imobOn(accent)),
            ),
            title: Text('Novo imóvel', style: imobText(15, weight: FontWeight.w800)),
            subtitle: Text('Cadastre e publique no seu site', style: imobText(12, color: context.imob.textSec)),
            onTap: () {
              Navigator.pop(ctx);
              context.push('/imobgrowth/imoveis/novo');
            },
          ),
          ListTile(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            leading: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: context.imob.surfaceAlt, borderRadius: BorderRadius.circular(context.imob.card(14))),
              child: Icon(Icons.person_add_alt_1_rounded, color: accent),
            ),
            title: Text('Novo atendimento', style: imobText(15, weight: FontWeight.w800)),
            subtitle: Text('Ligação, indicação ou plantão', style: imobText(12, color: context.imob.textSec)),
            onTap: () {
              Navigator.pop(ctx);
              context.push('/imobgrowth/leads/novo');
            },
          ),
        ]),
      ),
    ),
  );
}

/// Cabeçalho grande das telas (eyebrow + título + ação opcional).
class ImobHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final Widget? trailing;
  const ImobHeader({super.key, required this.eyebrow, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) => SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(eyebrow, style: imobText(13, color: context.imob.textSec, weight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(title, style: imobText(28, weight: FontWeight.w900).copyWith(letterSpacing: -0.8)),
              ]),
            ),
            ?trailing,
          ]),
        ),
      );
}

/// Botão redondo de ícone para o cabeçalho.
class ImobHeaderButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  const ImobHeaderButton({super.key, required this.icon, required this.tooltip, required this.onPressed});

  @override
  Widget build(BuildContext context) => Material(
        color: context.imob.surface,
        shape: CircleBorder(side: BorderSide(color: context.imob.border)),
        child: IconButton(tooltip: tooltip, onPressed: onPressed, icon: Icon(icon, color: context.imob.textSec)),
      );
}

/// Limita a largura do conteúdo em telas grandes.
class ImobCentered extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  const ImobCentered({super.key, required this.child, this.maxWidth = 760});

  @override
  Widget build(BuildContext context) =>
      Align(alignment: Alignment.topCenter, child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child));
}

/// AppBar padrão das telas do app.
PreferredSizeWidget imobAppBar(String title, {List<Widget>? actions, Widget? leading}) => AppBar(
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      leading: leading,
      title: Text(title, style: imobText(18, weight: FontWeight.w800)),
      actions: actions,
    );

InputDecoration imobInput(BuildContext context, String label, {String? hint, String? prefix, String? suffix}) => InputDecoration(
      labelText: label,
      hintText: hint,
      prefixText: prefix,
      suffixText: suffix,
      isDense: true,
      filled: true,
      fillColor: context.imob.surfaceAlt,
      labelStyle: imobText(13, color: context.imob.textSec),
      hintStyle: imobText(13, color: context.imob.textSec.withValues(alpha: 0.6)),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(context.imob.input(10)), borderSide: BorderSide.none),
    );
