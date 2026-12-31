import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/auth/auth_service.dart';
import '../../core/grill_access.dart';
import '../grill_theme.dart';

/// Aviso para o dono que abre o app: a gestão saiu daqui e foi para a web.
class GrillOwnerPanelNotice extends ConsumerWidget {
  const GrillOwnerPanelNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!isGrillAdminRole(ref.watch(currentUserProvider)?.role)) {
      return const SizedBox.shrink();
    }
    // No celular em modo garçom o link fica no menu da pessoa.
    if (ref.watch(grillGarcomModeProvider) && MediaQuery.sizeOf(context).width < 600) {
      return const SizedBox.shrink();
    }
    final primary = grillPrimary(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: primary.withValues(alpha: 0.14),
      child: Row(
        children: [
          Icon(Icons.computer, color: primary, size: 20),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'A gestão agora é no painel web.',
              style: TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
          TextButton(
            onPressed: () => launchUrl(
              Uri.parse(grillPanelUrl),
              mode: LaunchMode.externalApplication,
            ),
            child: Text('Abrir painel', style: TextStyle(color: primary)),
          ),
        ],
      ),
    );
  }
}
