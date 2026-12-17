import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import 'package:flow_os/features/grillflow/core/config/client_config.dart' as grill;
import 'velopack_api.dart';
import 'velopack_config.dart';
import 'velopack_update_dialog.dart';

/// Dispara checagem Velopack uma vez após o boot (desktop Windows empacotado).
class VelopackUpdateHost extends ConsumerStatefulWidget {
  const VelopackUpdateHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<VelopackUpdateHost> createState() => _VelopackUpdateHostState();
}

class _VelopackUpdateHostState extends ConsumerState<VelopackUpdateHost> {
  bool _checked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_checked) return;
    final config = ref.read(appConfigProvider);
    if (!VelopackConfig.enabledForFlavor(config.flavor)) return;
    _checked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _runCheck());
  }

  Future<void> _runCheck() async {
    await Future<void>.delayed(const Duration(seconds: 4));
    if (!mounted) return;
    try {
      await VelopackUpdateDialog.showIfAvailable(context);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Tile reutilizável (ex.: Configurações) para checar update manualmente.
class VelopackCheckUpdateTile extends StatelessWidget {
  const VelopackCheckUpdateTile({super.key});

  @override
  Widget build(BuildContext context) {
    if (!velopackSupported) return const SizedBox.shrink();

    return ListTile(
      leading: const Icon(Icons.system_update_alt, color: Color(0xFFFF4500)),
      title: const Text('Verificar atualizações', style: TextStyle(color: Colors.white)),
      subtitle: FutureBuilder<String?>(
        future: velopackCurrentVersion(),
        builder: (context, snap) {
          final v = snap.data;
          return Text(
            v == null ? 'Windows · Velopack' : 'Versão instalada: $v',
            style: const TextStyle(color: Color(0xFF8B8F9A), fontSize: 12),
          );
        },
      ),
      onTap: () async {
        final ok = await VelopackUpdateDialog.showIfAvailable(context);
        if (!context.mounted) return;
        if (!ok) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Você já está na versão mais recente.')),
          );
        }
      },
    );
  }
}

/// Bootstrap chamado no `main` antes do `runApp`.
Future<void> bootstrapVelopackForGrillflow(List<String> args) async {
  if (!VelopackConfig.enabledForFlavor(Flavor.grillflow)) return;
  final url = VelopackConfig.resolveUpdateUrl(orgSlug: grill.ClientConfig.orgSlug);
  if (url.isEmpty) return;
  await velopackBootstrap(args, updateUrl: url);
}
