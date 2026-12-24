import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/imobgrowth/data/imob_theme_mode.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Configurações do app neste aparelho.
class ImobSettingsScreen extends ConsumerWidget {
  const ImobSettingsScreen({super.key});

  static const _themes = [
    (mode: ThemeMode.light, icon: Icons.light_mode_outlined, label: 'Claro', hint: 'Fundo claro, bom para ambientes iluminados'),
    (mode: ThemeMode.dark, icon: Icons.dark_mode_outlined, label: 'Escuro', hint: 'Fundo escuro, cansa menos a vista à noite'),
    (mode: ThemeMode.system, icon: Icons.brightness_auto_outlined, label: 'Automático', hint: 'Segue o tema do seu aparelho'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = imobAccent(ref);
    final tenant = ref.watch(imobMyTenantProvider).valueOrNull;
    // Sem escolha salva, marca o tema que a marca está mostrando.
    final selected = ref.watch(imobThemeChoiceProvider) ??
        (ref.watch(imobBrandBrightnessProvider) == Brightness.light ? ThemeMode.light : ThemeMode.dark);

    void choose(ThemeMode mode) {
      ref.read(imobThemeChoiceProvider.notifier).state = mode;
      ImobThemePrefs.save(mode);
    }

    Future<void> setRequireApproval(bool required) async {
      try {
        await ref
            .read(imobGrowthRepositoryProvider)
            .setRequireApproval(required, tenantSlug: ref.read(imobActingTenantSlugProvider));
        ref.invalidate(imobMyTenantProvider);
      } catch (e) {
        if (context.mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
      }
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ImobCentered(
        maxWidth: 680,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            const ImobHeader(eyebrow: 'Preferências deste aparelho', title: 'Configurações'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Text('Aparência', style: imobText(14, weight: FontWeight.w800)),
            ),
            for (final t in _themes)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Material(
                  color: context.imob.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(context.imob.card(16)),
                    side: BorderSide(
                      color: t.mode == selected ? accent : context.imob.border,
                      width: t.mode == selected ? 2 : 1,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    selected: t.mode == selected,
                    onTap: () => choose(t.mode),
                    leading: Icon(t.icon, color: t.mode == selected ? accent : context.imob.textSec),
                    title: Text(t.label, style: imobText(15, weight: FontWeight.w800, color: context.imob.text)),
                    subtitle: Text(t.hint, style: imobText(12.5, color: context.imob.textSec)),
                    trailing: Icon(
                      t.mode == selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                      color: t.mode == selected ? accent : context.imob.border,
                    ),
                  ),
                ),
              ),
            if (tenant?.isManager ?? false)
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                value: tenant!.requireApproval,
                onChanged: setRequireApproval,
                title: Text('Exigir aprovação de imóveis', style: imobText(15, weight: FontWeight.w800)),
                subtitle: Text('Imóvel novo de corretor só vai para o site depois que você aprovar.',
                    style: imobText(12.5, color: context.imob.textSec)),
              ),
          ],
        ),
      ),
    );
  }
}
