import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/widgets/flow_error_view.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import '../data/business.dart';
import 'alinhamento_theme.dart';
import 'imob_ai_io_dialogs.dart' show imobLines;
import 'triforce_imobgrowth_clients_screen.dart' show ImobTenantHealth;
import 'triforce_imobgrowth_niche_common.dart';

const _kAccent = Color(0xFF0EA5E9);
const _kDone = Color(0xFF10B981);

/// Andamento do corretor no Plano de onboarding (Posicionamento › Manuais).
Future<void> showImobOnboarding(BuildContext context, WidgetRef ref, String slug) {
  ref.invalidate(imobAdminTenantsProvider);
  ref.invalidate(businessProvider);
  return showDialog<void>(context: context, builder: (_) => _OnboardingDialog(slug: slug));
}

class _OnboardingDialog extends ConsumerStatefulWidget {
  final String slug;
  const _OnboardingDialog({required this.slug});

  @override
  ConsumerState<_OnboardingDialog> createState() => _OnboardingDialogState();
}

class _OnboardingDialogState extends ConsumerState<_OnboardingDialog> {
  /// Marcações feitas nesta janela, por cima do que veio do servidor.
  final _changed = <String, bool>{};

  /// Etapas com gravação em andamento.
  final _saving = <String>{};

  Future<void> _toggle(ImobTenant tenant, String step, bool done) async {
    final previous = _changed[step];
    setState(() {
      _changed[step] = done;
      _saving.add(step);
    });
    try {
      await ref.read(imobGrowthRepositoryProvider).adminSetOnboardingStep(tenant.id, step, done);
      if (mounted) ref.invalidate(imobAdminTenantsProvider);
    } catch (e) {
      if (!mounted) return;
      setState(() => previous == null ? _changed.remove(step) : _changed[step] = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao salvar: $e'), backgroundColor: Colors.redAccent),
      );
    } finally {
      if (mounted) setState(() => _saving.remove(step));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tenants = ref.watch(imobAdminTenantsProvider);
    final business = ref.watch(businessProvider);
    final tenant = tenants.valueOrNull?.where((t) => t.slug.toLowerCase() == widget.slug).firstOrNull;
    final data = business.valueOrNull;
    final infra = data == null ? null : watchImobGrowthInfra(ref, data);

    final Widget content;
    if (tenants.hasError && tenant == null) {
      content = FlowErrorView(error: tenants.error!, onRetry: () => ref.invalidate(imobAdminTenantsProvider));
    } else if (business.hasError && data == null) {
      content = FlowErrorView(error: business.error!, onRetry: () => ref.invalidate(businessProvider));
    } else if (tenants.valueOrNull == null || data == null) {
      content = const Center(child: CircularProgressIndicator());
    } else if (tenant == null) {
      content = Center(child: Text('Cliente não encontrado.', style: alnText(13, color: kAlnTextSec)));
    } else if (infra == null) {
      content = const ImobWorkspaceGate();
    } else {
      final manual = data.manuals.where((m) => m.infrastructureId == infra.id).firstOrNull;
      content = _content(tenant, imobLines(manual?.onboardingPlan ?? ''));
    }

    return Dialog(
      backgroundColor: kAlnBackground,
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960, maxHeight: 720),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 8, 6),
            child: Row(children: [
              Expanded(
                child: Text('Onboarding · ${tenant?.name ?? widget.slug}', style: alnText(17, weight: FontWeight.w800)),
              ),
              IconButton(
                tooltip: 'Fechar',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded, color: kAlnTextSec),
              ),
            ]),
          ),
          Expanded(child: content),
        ]),
      ),
    );
  }

  Widget _content(ImobTenant tenant, List<String> steps) {
    bool isDone(String step) => _changed[step] ?? tenant.onboardingDoneSteps.contains(step);
    final done = steps.where(isDone).length;

    final plan = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (steps.isEmpty)
        Text(
          'O Plano de onboarding ainda não foi preenchido em Posicionamento › Manuais.',
          style: alnText(13, color: kAlnTextSec),
        )
      else ...[
        Text('$done de ${steps.length} etapas', style: alnText(13, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: done / steps.length,
            minHeight: 6,
            backgroundColor: kAlnBorder,
            color: _kAccent,
          ),
        ),
        const SizedBox(height: 10),
        for (final step in steps)
          CheckboxListTile(
            value: isDone(step),
            onChanged: _saving.contains(step) ? null : (v) => _toggle(tenant, step, v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: _kDone,
            contentPadding: EdgeInsets.zero,
            title: Text(step, style: alnText(13, color: isDone(step) ? kAlnTextSec : Colors.white).copyWith(height: 1.4)),
          ),
      ],
    ]);

    final published = tenant.publishedCount;
    final signals = <(String, bool)>[
      ('Creci informado', (tenant.creci ?? '').isNotEmpty),
      ...tenant.onboarding,
      ...tenant.healthSignals,
    ];
    final facts = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('NO SISTEMA', style: alnText(11, weight: FontWeight.w800, color: kAlnTextSec)),
      const SizedBox(height: 4),
      Text(
        '$published imóveis publicados · ${tenant.leadsTotal} leads · ${tenant.lastSeenLabel}',
        style: alnText(12, color: kAlnTextSec),
      ),
      const SizedBox(height: 10),
      for (final (label, ok) in signals)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            Icon(
              ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              size: 16,
              color: ok ? _kDone : kAlnTextSec,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(label, style: alnText(12.5, color: ok ? Colors.white : kAlnTextSec))),
          ]),
        ),
    ]);

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: constraints.maxWidth > 700
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: plan),
                const SizedBox(width: 24),
                SizedBox(width: 260, child: facts),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [plan, const SizedBox(height: 20), facts]),
      ),
    );
  }
}
