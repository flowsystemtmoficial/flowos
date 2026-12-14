import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';

const kImobBg = Color(0xFF0B0F17);
const kImobSurface = Color(0xFF121826);
const kImobSurfaceAlt = Color(0xFF1A2233);
const kImobBorder = Color(0xFF243047);
const kImobTextSec = Color(0xFF94A3B8);

/// Texto padrão do app (Plus Jakarta Sans, já usada em outros módulos via google_fonts).
TextStyle imobText(double size, {FontWeight weight = FontWeight.w500, Color color = Colors.white}) =>
    GoogleFonts.plusJakartaSans(fontSize: size, fontWeight: weight, color: color, height: 1.3);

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
            color: Color.lerp(kImobSurface, kImobSurfaceAlt, 0.3 + 0.7 * _c.value),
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

/// Cor da marca do tenant (fallback azul ImobGrowth enquanto carrega).
Color imobAccent(WidgetRef ref) =>
    ref.watch(imobMyTenantProvider).valueOrNull?.color ?? ImobAccentCache.color ?? const Color(0xFF0EA5E9);

void imobSnack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg),
    backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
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
                const Positioned.fill(child: ColoredBox(color: kImobBg)),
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

/// Shell do app ImobGrowth: sidebar (desktop) ou barra flutuante (celular).
class ImobShell extends ConsumerWidget {
  final Widget child;
  final String location;
  const ImobShell({super.key, required this.child, required this.location});

  static const _tabs = [
    (path: '/imobgrowth/imoveis', icon: Icons.home_work_outlined, active: Icons.home_work_rounded, label: 'Imóveis'),
    (path: '/imobgrowth/leads', icon: Icons.mark_chat_unread_outlined, active: Icons.mark_chat_unread_rounded, label: 'Leads'),
    (path: '/imobgrowth/site', icon: Icons.storefront_outlined, active: Icons.storefront_rounded, label: 'Meu site'),
    (path: '/imobgrowth/perfil', icon: Icons.person_outline_rounded, active: Icons.person_rounded, label: 'Perfil'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = imobAccent(ref);
    final acting = ref.watch(imobActingTenantSlugProvider);
    final tenant = ref.watch(imobMyTenantProvider).valueOrNull;
    // Suporte e Meu plano abrem a partir do Perfil: mantém a aba Perfil destacada.
    final fromProfile = location.startsWith('/imobgrowth/suporte') || location.startsWith('/imobgrowth/plano');
    final tabLocation = fromProfile ? '/imobgrowth/perfil' : location;
    final index = _tabs.indexWhere((t) => tabLocation.startsWith(t.path)).clamp(0, _tabs.length - 1);
    final wide = MediaQuery.sizeOf(context).width >= 900;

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
                      style: imobText(12.5, weight: FontWeight.w700)),
                ),
                TextButton(
                  onPressed: () {
                    ref.read(imobActingTenantSlugProvider.notifier).state = null;
                    context.go('/alinhamento/operacao/infra-ia/imobgrowth/clientes');
                  },
                  child: Text('Voltar ao Triforce', style: imobText(12, weight: FontWeight.w700)),
                ),
              ]),
            ),
          ),
        ),
      Expanded(child: child),
    ]);

    return Theme(
      data: Theme.of(context).copyWith(
        scaffoldBackgroundColor: kImobBg,
        colorScheme: ColorScheme.dark(primary: accent, secondary: accent, surface: kImobSurface),
        snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      ),
      child: Scaffold(
        backgroundColor: kImobBg,
        extendBody: !wide,
        body: ImobBackdrop(
          accent: accent,
          child: wide
              ? Row(children: [
                  _Sidebar(
                    accent: accent,
                    tenant: tenant,
                    index: index,
                    extended: MediaQuery.sizeOf(context).width >= 1100,
                    onTap: (i) => context.go(_tabs[i].path),
                  ),
                  Expanded(child: content),
                ])
              : content,
        ),
        bottomNavigationBar: wide
            ? null
            : _FloatingNav(accent: accent, index: index, onTap: (i) => context.go(_tabs[i].path)),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  final Color accent;
  final ImobTenant? tenant;
  final int index;
  final bool extended;
  final ValueChanged<int> onTap;
  const _Sidebar({required this.accent, required this.tenant, required this.index, required this.extended, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final logo = tenant?.logoUrl;
    final hasLogo = logo != null && logo.isNotEmpty;
    return Container(
      width: extended ? 248 : 84,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [kImobSurface.withValues(alpha: 0.92), const Color(0xFF0D121D)],
        ),
        border: const Border(right: BorderSide(color: kImobBorder)),
      ),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: extended ? 14 : 12, vertical: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(mainAxisAlignment: extended ? MainAxisAlignment.start : MainAxisAlignment.center, children: [
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: [accent, accent.withValues(alpha: 0.2)]),
                  boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.45), blurRadius: 22)],
                ),
                child: CircleAvatar(
                  radius: 22,
                  backgroundColor: kImobSurfaceAlt,
                  backgroundImage: hasLogo ? NetworkImage(logo) : null,
                  child: hasLogo ? null : Icon(Icons.home_work_rounded, color: accent, size: 22),
                ),
              ),
              if (extended) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tenant?.appName?.isNotEmpty == true ? tenant!.appName! : (tenant?.name ?? 'ImobGrowth'),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(15, weight: FontWeight.w800)),
                    Text('Painel do corretor', style: imobText(11, color: kImobTextSec)),
                  ]),
                ),
              ],
            ]),
            const SizedBox(height: 32),
            for (var i = 0; i < ImobShell._tabs.length; i++)
              _SideItem(
                tab: ImobShell._tabs[i],
                selected: i == index,
                extended: extended,
                accent: accent,
                onTap: () => onTap(i),
              ),
            const Spacer(),
            if (extended)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(colors: [accent.withValues(alpha: 0.22), accent.withValues(alpha: 0.04)]),
                  border: Border.all(color: accent.withValues(alpha: 0.35)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.rocket_launch_rounded, color: accent, size: 20),
                  const SizedBox(height: 8),
                  Text('Destaque seus melhores imóveis', style: imobText(12.5, weight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text('Use a ⭐ para subir no site.', style: imobText(11, color: kImobTextSec)),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}

class _SideItem extends StatelessWidget {
  final ({String path, IconData icon, IconData active, String label}) tab;
  final bool selected;
  final bool extended;
  final Color accent;
  final VoidCallback onTap;
  const _SideItem({required this.tab, required this.selected, required this.extended, required this.accent, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fg = selected ? imobOn(accent) : kImobTextSec;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Tooltip(
        message: extended ? '' : tab.label,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            height: 48,
            padding: EdgeInsets.symmetric(horizontal: extended ? 14 : 0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: selected ? LinearGradient(colors: [accent, Color.lerp(accent, Colors.white, 0.18)!]) : null,
              boxShadow: selected ? [BoxShadow(color: accent.withValues(alpha: 0.4), blurRadius: 18, offset: const Offset(0, 6))] : null,
            ),
            child: Row(mainAxisAlignment: extended ? MainAxisAlignment.start : MainAxisAlignment.center, children: [
              Icon(selected ? tab.active : tab.icon, color: fg, size: 22),
              if (extended) ...[
                const SizedBox(width: 12),
                Text(tab.label, style: imobText(14, weight: selected ? FontWeight.w800 : FontWeight.w600, color: fg)),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

class _FloatingNav extends StatelessWidget {
  final Color accent;
  final int index;
  final ValueChanged<int> onTap;
  const _FloatingNav({required this.accent, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: kImobSurface.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: kImobBorder),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 28, offset: const Offset(0, 10))],
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            for (var i = 0; i < ImobShell._tabs.length; i++) ...[
              // Botão "+" central (entre Leads e Meu site) com as ações de criação.
              if (i == 2)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Builder(
                    builder: (context) => GestureDetector(
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        _showCreateSheet(context, accent);
                      },
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent,
                          boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.5), blurRadius: 16, offset: const Offset(0, 4))],
                        ),
                        child: Icon(Icons.add_rounded, color: imobOn(accent), size: 28),
                      ),
                    ),
                  ),
                ),
              // Aba ativa vira "pílula" com ícone + nome; as demais mostram só o ícone.
              Tooltip(
                message: i == index ? '' : ImobShell._tabs[i].label,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onTap(i);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    height: 46,
                    padding: EdgeInsets.symmetric(horizontal: i == index ? 16 : 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(23),
                      color: i == index ? accent : Colors.transparent,
                      boxShadow: i == index ? [BoxShadow(color: accent.withValues(alpha: 0.4), blurRadius: 14)] : null,
                    ),
                    child: AnimatedSize(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(i == index ? ImobShell._tabs[i].active : ImobShell._tabs[i].icon,
                            size: 22, color: i == index ? imobOn(accent) : kImobTextSec),
                        if (i == index) ...[
                          const SizedBox(width: 8),
                          Text(ImobShell._tabs[i].label,
                              maxLines: 1,
                              overflow: TextOverflow.fade,
                              softWrap: false,
                              style: imobText(13.5, weight: FontWeight.w800, color: imobOn(accent))),
                        ],
                      ]),
                    ),
                  ),
                ),
              ),
            ],
          ]),
        ),
      );

  void _showCreateSheet(BuildContext context, Color accent) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kImobSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: kImobBorder, borderRadius: BorderRadius.circular(2))),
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
              subtitle: Text('Cadastre e publique no seu site', style: imobText(12, color: kImobTextSec)),
              onTap: () {
                Navigator.pop(ctx);
                context.push('/imobgrowth/imoveis/novo');
              },
            ),
          ]),
        ),
      ),
    );
  }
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
                Text(eyebrow, style: imobText(13, color: kImobTextSec, weight: FontWeight.w600)),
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
        color: kImobSurface,
        shape: const CircleBorder(side: BorderSide(color: kImobBorder)),
        child: IconButton(tooltip: tooltip, onPressed: onPressed, icon: Icon(icon, color: kImobTextSec)),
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
      backgroundColor: kImobBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      leading: leading,
      title: Text(title, style: imobText(18, weight: FontWeight.w800)),
      actions: actions,
    );

InputDecoration imobInput(String label, {String? hint, String? prefix, String? suffix}) => InputDecoration(
      labelText: label,
      hintText: hint,
      prefixText: prefix,
      suffixText: suffix,
      isDense: true,
      filled: true,
      fillColor: kImobSurfaceAlt,
      labelStyle: imobText(13, color: kImobTextSec),
      hintStyle: imobText(13, color: Colors.white24),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
    );
