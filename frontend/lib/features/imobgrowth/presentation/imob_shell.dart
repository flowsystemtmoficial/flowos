import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';

const kImobBg = Color(0xFF0B0F17);
const kImobSurface = Color(0xFF121826);
const kImobSurfaceAlt = Color(0xFF1A2233);
const kImobBorder = Color(0xFF243047);
const kImobTextSec = Color(0xFF94A3B8);

TextStyle imobText(double size, {FontWeight weight = FontWeight.w500, Color color = Colors.white}) =>
    TextStyle(fontSize: size, fontWeight: weight, color: color, height: 1.3);

/// Cor da marca do tenant (fallback azul ImobGrowth enquanto carrega).
Color imobAccent(WidgetRef ref) => ref.watch(imobMyTenantProvider).valueOrNull?.color ?? const Color(0xFF0EA5E9);

void imobSnack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg),
    backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
  ));
}

/// Shell do app ImobGrowth: navegação inferior Imóveis · Leads · Meu site · Perfil.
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
    final index = _tabs.indexWhere((t) => location.startsWith(t.path)).clamp(0, _tabs.length - 1);

    return Theme(
      data: Theme.of(context).copyWith(
        scaffoldBackgroundColor: kImobBg,
        colorScheme: ColorScheme.dark(primary: accent, secondary: accent, surface: kImobSurface),
        snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      ),
      child: Scaffold(
        backgroundColor: kImobBg,
        body: Column(children: [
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
        ]),
        bottomNavigationBar: NavigationBar(
          backgroundColor: kImobSurface,
          indicatorColor: accent.withValues(alpha: 0.25),
          selectedIndex: index,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (i) => context.go(_tabs[i].path),
          destinations: [
            for (final t in _tabs)
              NavigationDestination(
                icon: Icon(t.icon, color: kImobTextSec),
                selectedIcon: Icon(t.active, color: accent),
                label: t.label,
              ),
          ],
        ),
      ),
    );
  }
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
