import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/imobgrowth/data/imob_plan_catalog.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'imob_shell.dart';

const _kPaymentColors = {
  'em_dia': Color(0xFF10B981),
  'atrasado': Color(0xFFEF4444),
  'cortesia': Color(0xFFA78BFA),
  'cancelado': Color(0xFF94A3B8),
};

String _brl(double v) {
  final cents = (v * 100).round();
  final intPart = (cents ~/ 100).abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buf.write('.');
    buf.write(intPart[i]);
  }
  final dec = (cents.abs() % 100).toString().padLeft(2, '0');
  return 'R\$ ${cents < 0 ? '-' : ''}$buf,$dec';
}

String? _dateBr(String? iso) {
  final d = DateTime.tryParse(iso ?? '');
  if (d == null) return null;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year}';
}

/// App do corretor › Perfil › Meu plano: plano contratado, o que está incluso,
/// outros planos e adicionais (catálogo publicado em Triforce › Precificação).
class ImobPlanScreen extends ConsumerWidget {
  const ImobPlanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = imobAccent(ref);
    final async = ref.watch(imobMyPlanProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: async.when(
        loading: () => const ImobListSkeleton(count: 2, itemHeight: 200),
        error: (e, _) => ImobError(e, onRetry: () => ref.invalidate(imobMyPlanProvider)),
        data: (p) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(imobMyPlanProvider),
          child: ImobCentered(
            maxWidth: 680,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 130),
              children: [
                ImobHeader(
                  eyebrow: 'Sua assinatura',
                  title: 'Meu plano',
                  trailing: ImobHeaderButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Voltar',
                    onPressed: () => context.canPop() ? context.pop() : context.go('/imobgrowth/perfil'),
                  ),
                ),
                _CurrentPlanCard(plan: p, accent: accent),
                if (p.hasPlan && p.monthlyFee > 0 && p.paymentStatus != 'cortesia' && p.paymentStatus != 'cancelado')
                  _PixCard(plan: p, accent: accent),
                _ReferralCard(accent: accent),
                if (p.plan != null && p.rows.isNotEmpty) _IncludedCard(plan: p.plan!, rows: p.rows, accent: accent),
                if (p.otherPlans.isNotEmpty) _OtherPlans(myPlan: p, accent: accent),
                if (p.addons.isNotEmpty) _Addons(addons: p.addons, accent: accent),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.imob.text,
                      side: BorderSide(color: context.imob.border),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(context.imob.button(16))),
                    ),
                    onPressed: () => context.push('/imobgrowth/suporte'),
                    icon: Icon(Icons.support_agent_rounded, color: accent),
                    label: Text(
                      p.hasPlan ? 'Quero mudar de plano ou contratar adicional' : 'Falar com o suporte sobre meu plano',
                      style: imobText(14, weight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final String? title;
  final Widget child;
  final Gradient? gradient;
  final Color? borderColor;
  const _Card({this.title, required this.child, this.gradient, this.borderColor});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: gradient == null ? context.imob.surface : null,
          gradient: gradient,
          borderRadius: BorderRadius.circular(context.imob.card(22)),
          border: Border.all(color: borderColor ?? context.imob.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (title != null) ...[
            Text(title!, style: imobText(15, weight: FontWeight.w800)),
            const SizedBox(height: 12),
          ],
          child,
        ]),
      );
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const _Pill(this.text, this.color, {this.icon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
          Text(text, style: imobText(11, weight: FontWeight.w800, color: color)),
        ]),
      );
}

class _CurrentPlanCard extends StatelessWidget {
  final ImobMyPlan plan;
  final Color accent;
  const _CurrentPlanCard({required this.plan, required this.accent});

  @override
  Widget build(BuildContext context) {
    final p = plan;
    if (!p.hasPlan) {
      return _Card(
        child: Row(children: [
          Icon(Icons.info_outline_rounded, color: accent, size: 28),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Seu plano ainda não foi definido', style: imobText(15, weight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Fale com o suporte para conferir sua assinatura.', style: imobText(12.5, color: context.imob.textSec)),
            ]),
          ),
        ]),
      );
    }
    final statusColor = _kPaymentColors[p.paymentStatus] ?? context.imob.textSec;
    final price = p.monthlyFee > 0 ? p.monthlyFee : (p.plan?.monthlyPrice ?? 0);
    final since = _dateBr(p.startedAt);
    final audience = p.plan?.audience ?? '';
    return _Card(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [accent.withValues(alpha: 0.30), context.imob.surface],
      ),
      borderColor: accent.withValues(alpha: 0.45),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 6, children: [
          _Pill('PLANO ATUAL', accent, icon: Icons.workspace_premium_rounded),
          _Pill((kImobPaymentStatuses[p.paymentStatus] ?? p.paymentStatus).toUpperCase(), statusColor),
          if (p.plan?.popular == true) const _Pill('MAIS POPULAR', Color(0xFFF59E0B), icon: Icons.star_rounded),
        ]),
        const SizedBox(height: 14),
        Text(p.displayName, style: imobText(26, weight: FontWeight.w900).copyWith(letterSpacing: -0.6)),
        if (audience.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(audience, style: imobText(13, color: context.imob.textSec)),
        ],
        const SizedBox(height: 14),
        if (p.paymentStatus == 'cortesia')
          Text('Cortesia', style: imobText(22, weight: FontWeight.w900, color: accent))
        else if (price > 0)
          Text.rich(TextSpan(children: [
            TextSpan(text: _brl(price), style: imobText(24, weight: FontWeight.w900, color: accent)),
            TextSpan(text: ' /mês', style: imobText(13, color: context.imob.textSec)),
          ])),
        const SizedBox(height: 12),
        Wrap(spacing: 16, runSpacing: 8, children: [
          if (p.billingDay != null) _Meta(Icons.event_rounded, 'Vence todo dia ${p.billingDay}'),
          if (since != null) _Meta(Icons.handshake_rounded, 'Cliente desde $since'),
          if (p.setupFee > 0) _Meta(Icons.build_circle_outlined, 'Setup: ${_brl(p.setupFee)}'),
        ]),
        if (p.paymentStatus == 'atrasado') ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.4)),
            ),
            child: Row(children: [
              const Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444)),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Há uma mensalidade em aberto. Fale com o suporte para regularizar e evitar a suspensão do site.',
                    style: imobText(12.5)),
              ),
            ]),
          ),
        ],
      ]),
    );
  }
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Meta(this.icon, this.text);

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: context.imob.textSec),
        const SizedBox(width: 6),
        Text(text, style: imobText(12.5, color: context.imob.textSec)),
      ]);
}

/// Linha "incluso / não incluso / observação" de um plano.
class _FeatureLine extends StatelessWidget {
  final String label;
  final ImobPlanValue value;
  final Color accent;
  const _FeatureLine({required this.label, required this.value, required this.accent});

  @override
  Widget build(BuildContext context) {
    final (icon, color, note) = switch (value) {
      ImobPlanIncluded() => (Icons.check_circle_rounded, const Color(0xFF10B981), null),
      ImobPlanNote(:final note) => (Icons.info_rounded, accent, note),
      ImobPlanExcluded() => (Icons.remove_circle_outline_rounded, context.imob.textSec.withValues(alpha: 0.6), null),
    };
    final excluded = value is ImobPlanExcluded;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label,
                style: imobText(13.5,
                        weight: excluded ? FontWeight.w500 : FontWeight.w600,
                        color: excluded ? context.imob.textSec : context.imob.text)
                    .copyWith(decoration: excluded ? TextDecoration.lineThrough : null)),
            if (note != null) Text(note, style: imobText(12, color: context.imob.textSec)),
          ]),
        ),
      ]),
    );
  }
}

class _IncludedCard extends StatelessWidget {
  final ImobSitePlan plan;
  final List<ImobPlanRow> rows;
  final Color accent;
  const _IncludedCard({required this.plan, required this.rows, required this.accent});

  @override
  Widget build(BuildContext context) {
    // Incluídos primeiro, depois observações, depois não incluídos.
    int rank(ImobPlanValue v) => v is ImobPlanIncluded ? 0 : (v is ImobPlanNote ? 1 : 2);
    final sorted = [...rows]..sort((a, b) => rank(plan.value(a.id)).compareTo(rank(plan.value(b.id))));
    final included = rows.where((r) => plan.value(r.id) is! ImobPlanExcluded).length;
    return _Card(
      title: 'O que está incluso ($included de ${rows.length})',
      child: Column(children: [
        for (final r in sorted) _FeatureLine(label: r.label, value: plan.value(r.id), accent: accent),
      ]),
    );
  }
}

class _OtherPlans extends StatelessWidget {
  final ImobMyPlan myPlan;
  final Color accent;
  const _OtherPlans({required this.myPlan, required this.accent});

  @override
  Widget build(BuildContext context) {
    final current = myPlan.plan;
    return _Card(
      title: current == null ? 'Planos disponíveis' : 'Outros planos',
      child: Column(children: [
        for (final p in myPlan.otherPlans) _OtherPlanTile(plan: p, current: current, rows: myPlan.rows, accent: accent),
      ]),
    );
  }
}

class _OtherPlanTile extends StatelessWidget {
  final ImobSitePlan plan;
  final ImobSitePlan? current;
  final List<ImobPlanRow> rows;
  final Color accent;
  const _OtherPlanTile({required this.plan, required this.current, required this.rows, required this.accent});

  @override
  Widget build(BuildContext context) {
    // Diferenças em relação ao plano atual: o que este plano tem e o atual não.
    final gains = [
      for (final r in rows)
        if (plan.value(r.id) is! ImobPlanExcluded && (current == null || current!.value(r.id) is ImobPlanExcluded)) r.label,
    ];
    final upgrade = current != null && plan.monthlyPrice > current!.monthlyPrice;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.imob.surfaceAlt,
        borderRadius: BorderRadius.circular(context.imob.card(16)),
        border: Border.all(color: plan.popular ? accent.withValues(alpha: 0.5) : context.imob.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(plan.name, style: imobText(15, weight: FontWeight.w800)),
              if (plan.popular) const _Pill('POPULAR', Color(0xFFF59E0B)),
              if (upgrade) _Pill('UPGRADE', accent, icon: Icons.arrow_upward_rounded),
            ]),
          ),
          Text.rich(TextSpan(children: [
            TextSpan(text: _brl(plan.monthlyPrice), style: imobText(15, weight: FontWeight.w900, color: accent)),
            TextSpan(text: '/mês', style: imobText(11, color: context.imob.textSec)),
          ])),
        ]),
        if (plan.audience.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(plan.audience, style: imobText(12, color: context.imob.textSec)),
        ],
        if (gains.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(current == null ? 'Inclui:' : 'Você ganha:', style: imobText(12, weight: FontWeight.w700, color: context.imob.textSec)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final g in gains.take(6))
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('+ $g', style: imobText(11.5, color: context.imob.successText)),
              ),
            if (gains.length > 6) Text('e mais ${gains.length - 6}', style: imobText(11.5, color: context.imob.textSec)),
          ]),
        ],
      ]),
    );
  }
}

class _Addons extends StatelessWidget {
  final List<ImobPlanAddon> addons;
  final Color accent;
  const _Addons({required this.addons, required this.accent});

  static const _icons = {
    'globe': Icons.language_rounded,
    'palette': Icons.palette_rounded,
    'rocket': Icons.rocket_launch_rounded,
    'sparkles': Icons.auto_awesome_rounded,
    'shield': Icons.shield_rounded,
    'chart': Icons.insights_rounded,
    'users': Icons.groups_rounded,
    'phone': Icons.phone_iphone_rounded,
  };

  @override
  Widget build(BuildContext context) => _Card(
        title: 'Adicionais',
        child: Column(children: [
          for (final a in addons)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(color: accent.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
                  child: Icon(_icons[a.icon] ?? Icons.auto_awesome_rounded, color: accent, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(a.label, style: imobText(13.5, weight: FontWeight.w700)),
                    if (a.description.isNotEmpty) Text(a.description, style: imobText(12, color: context.imob.textSec)),
                  ]),
                ),
                const SizedBox(width: 8),
                Text(
                  a.billing == 'consulta' || a.price <= 0
                      ? 'Sob consulta'
                      : '${_brl(a.price)} ${kImobAddonBillings[a.billing] ?? ''}',
                  style: imobText(12, weight: FontWeight.w700, color: accent),
                ),
              ]),
            ),
        ]),
      );
}


/// Mensalidade por PIX: gera o QR e o copia e cola da próxima cobrança.
class _PixCard extends ConsumerStatefulWidget {
  final ImobMyPlan plan;
  final Color accent;
  const _PixCard({required this.plan, required this.accent});

  @override
  ConsumerState<_PixCard> createState() => _PixCardState();
}

class _PixCardState extends ConsumerState<_PixCard> {
  bool _busy = false;
  ImobPixCharge? _charge;
  String? _error;

  Future<void> _generate() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final slug = ref.read(imobActingTenantSlugProvider);
      final c = await ref.read(imobGrowthRepositoryProvider).createMyPix(tenantSlug: slug);
      if (mounted) {
        setState(() => _charge = c);
        // Nada a pagar pode significar que a baixa acabou de acontecer: atualiza o status do plano.
        if (!c.payable) ref.invalidate(imobMyPlanProvider);
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent;
    final trial = DateTime.tryParse(widget.plan.trialEndsAt ?? '');
    final inTrial = trial != null && trial.isAfter(DateTime.now());
    final c = _charge;
    return _Card(
      title: 'Mensalidade',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (inTrial)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Meta(Icons.hourglass_top_rounded, 'Teste grátis até ${_dateBr(widget.plan.trialEndsAt)}'),
          ),
        if (c == null || !c.payable) ...[
          Text(
            c != null && !c.payable
                ? 'Sua próxima mensalidade vence em ${_dateBr(c.dueDate) ?? '—'}. O PIX é liberado 10 dias antes.'
                : 'Pague a mensalidade de ${_brl(widget.plan.monthlyFee)} por PIX. A baixa é automática.',
            style: imobText(12.5, color: context.imob.textSec),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: imobOn(accent)),
            onPressed: _busy ? null : _generate,
            icon: _busy
                ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: imobOn(accent)))
                : const Icon(Icons.qr_code_2_rounded),
            label: const Text('Pagar com PIX'),
          ),
        ] else ...[
          Text('${_brl(c.amount)} · vence ${_dateBr(c.dueDate) ?? '—'}', style: imobText(14, weight: FontWeight.w800)),
          const SizedBox(height: 12),
          if ((c.pixQrBase64 ?? '').isNotEmpty)
            Center(
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: Image.memory(base64Decode(c.pixQrBase64!), width: 200, height: 200, gaplessPlayback: true),
              ),
            ),
          const SizedBox(height: 12),
          if ((c.pixCode ?? '').isNotEmpty)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: context.imob.text, side: BorderSide(color: context.imob.border)),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: c.pixCode!));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Código PIX copiado')));
                }
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Copiar código PIX'),
            ),
          const SizedBox(height: 8),
          Text('Depois de pagar, seu plano é atualizado sozinho em instantes.', style: imobText(12, color: context.imob.textSec)),
          const SizedBox(height: 8),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: context.imob.text),
            onPressed: _busy ? null : _generate,
            icon: _busy
                ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: accent))
                : const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Já paguei'),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: imobText(12.5, color: Colors.redAccent)),
        ],
      ]),
    );
  }
}

const _kReferralStatus = {
  'contato': 'Entrou em contato',
  'teste': 'Testando',
  'pagando': 'Pagou: mês grátis em até 30 dias',
  'liberada': 'Mês grátis liberado',
  'premiada': 'Mês grátis recebido',
  'cancelada': 'Cancelou',
};

/// Indique e ganhe: link pessoal e situação de cada indicado. Some se a consulta falhar
/// (corretor sem permissão de gestor ou servidor ainda sem a funcionalidade).
class _ReferralCard extends ConsumerWidget {
  final Color accent;
  const _ReferralCard({required this.accent});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(imobMyReferralsProvider).valueOrNull;
    if (data == null) return const SizedBox.shrink();
    final link = ImobUrls.referral('${data['code']}');
    final items = [for (final i in (data['items'] as List? ?? const [])) i as Map];
    final message = 'Uso o ImobGrowth para mostrar meus imóveis. Deixa seu contato aqui que eles te mostram: $link';
    return _Card(
      title: 'Indique e ganhe',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          'Cada corretor que você indicar e virar cliente vale 1 mês grátis, liberado 30 dias depois do primeiro pagamento dele.',
          style: imobText(12.5, color: context.imob.textSec),
        ),
        const SizedBox(height: 10),
        SelectableText(link, style: imobText(12.5, weight: FontWeight.w700)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: accent),
            onPressed: () => launchUrl(
              Uri.parse('https://wa.me/?text=${Uri.encodeComponent(message)}'),
              mode: LaunchMode.externalApplication,
            ),
            icon: const Icon(Icons.send_rounded, size: 16),
            label: const Text('Mandar no WhatsApp'),
          ),
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: link));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Link copiado.')));
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copiar'),
          ),
        ]),
        for (final i in items)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _Meta(Icons.person_rounded, '${i['name']}: ${_kReferralStatus[i['status']] ?? i['status']}'),
          ),
      ]),
    );
  }
}
