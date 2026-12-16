import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/imobgrowth/data/imob_plan_catalog.dart';

import '../data/business.dart';
import '../data/imob_niche_io.dart';
import 'imob_ai_io_dialogs.dart';
import 'infra_workspace_config.dart' show InfraWorkspaceScope;
import 'alinhamento_theme.dart';
import 'triforce_imobgrowth_niche_common.dart'
    show imobBrl, imobFocusNiche, kImobAccent, watchImobGrowthInfra, watchImobGrowthMarket, watchImobInfraContext;

const _kGreen = Color(0xFF34D399);
const _kGold = Color(0xFFFBBF24);
const _kRed = Color(0xFFF87171);

const _kAddonIcons = <String, IconData>{
  'globe': Icons.public_rounded,
  'palette': Icons.palette_outlined,
  'rocket': Icons.rocket_launch_outlined,
  'sparkles': Icons.auto_awesome_outlined,
  'shield': Icons.shield_outlined,
  'chart': Icons.insights_rounded,
  'users': Icons.groups_outlined,
  'phone': Icons.smartphone_rounded,
};

/// Triforce › ImobGrowth › Precificação › Planos do site.
///
/// Monta os planos exibidos em /planos a partir dos módulos do Banco de Módulos:
/// cada linha da tabela de recursos (e cada adicional) pode apontar para um módulo.
/// O site só muda quando o rascunho é publicado.
class ImobSitePlansSection extends ConsumerStatefulWidget {
  const ImobSitePlansSection({super.key});

  @override
  ConsumerState<ImobSitePlansSection> createState() => _ImobSitePlansSectionState();
}

class _ImobSitePlansSectionState extends ConsumerState<ImobSitePlansSection> {
  ImobPlanCatalog? _draft;
  bool _busy = false;

  void _edit(void Function(ImobPlanCatalog c) change) => setState(() => change(_draft!));

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? Colors.redAccent : _kGreen.withValues(alpha: 0.9),
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<void> _run(Future<ImobPlanCatalogState> Function() action, String ok) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final state = await action();
      ref.invalidate(imobPlanCatalogProvider);
      if (mounted) setState(() => _draft = state.draft.copy());
      _snack(ok);
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _publish(ImobPlanCatalog draft) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Publicar no site?', style: alnText(17, weight: FontWeight.w800)),
        content: Text(
          'Os ${draft.plans.length} planos, ${draft.rows.length} recursos e ${draft.addons.length} adicionais '
          'passam a aparecer em /planos em até 1 minuto.',
          style: alnText(13.5, color: kAlnTextSec),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _kGreen, foregroundColor: Colors.black),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Publicar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => ref.read(imobPlanCatalogRepositoryProvider).publish(draft), 'Planos publicados no site.');
  }

  void _prompt(List<BizModule> modules) {
    final data = ref.read(businessProvider).valueOrNull;
    final infra = data == null ? null : watchImobGrowthInfra(ref, data);
    final market = watchImobGrowthMarket(ref);
    final focus = market == null ? null : imobFocusNiche(market);
    final ctx = watchImobInfraContext(ref, fallbackName: InfraWorkspaceScope.of(context).label);
    final c = infra?.commercial;
    showImobPrompt(
      context,
      title: 'Prompt dos planos do site',
      prompt: buildImobPlansPrompt(
        infraName: ctx.name,
        mechanism: ctx.mechanism,
        offer: ctx.offer,
        focusNiche: focus == null ? '' : '${focus.name}${focus.description.isEmpty ? '' : ' (${focus.description})'}',
        pricing: c == null || c.pricingModel.isEmpty
            ? ''
            : '${c.pricingModelLabel}: setup R\$ ${c.setup.round()}, mensal R\$ ${c.monthly.round()}, performance ${c.feePercent}%',
        modules: [for (final m in modules.where((m) => m.isActive)) (m.id, m.name)],
      ),
    );
  }

  Future<void> _import(ImobPlanCatalog draft, List<BizModule> modules) async {
    final ids = {for (final m in modules) m.id};
    final result = await showImobImport<ImobPlansImport>(
      context,
      title: 'Importar planos da IA',
      parse: (t) => ImobPlansImport.parse(t, moduleIds: ids),
      counts: (v) => v.counts,
      allowReplace: draft.plans.isNotEmpty || draft.rows.isNotEmpty,
    );
    if (result == null) return;
    final next = result.$1.applyTo(draft, replace: result.$2);
    if (next.sameAs(draft)) {
      _snack('Nada novo para importar. Use "Substituir" para trocar pelos da IA.', error: true);
      return;
    }
    setState(() => _draft = next);
    _snack('Planos importados no rascunho. Revise, salve e publique.');
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(imobPlanCatalogProvider);
    final modules = ref.watch(businessProvider).valueOrNull?.modules ?? const <BizModule>[];

    return async.when(
      loading: () => const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
      error: (e, _) => _Box(
        child: Row(children: [
          const Icon(Icons.error_outline_rounded, color: _kRed),
          const SizedBox(width: 10),
          Expanded(child: Text('Não foi possível carregar os planos: $e', style: alnText(13, color: _kRed))),
          TextButton(onPressed: () => ref.invalidate(imobPlanCatalogProvider), child: const Text('Tentar de novo')),
        ]),
      ),
      data: (state) {
        final draft = _draft ??= state.draft.copy();
        final unsaved = !draft.sameAs(state.draft);
        final unpublished = !draft.sameAs(state.published);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _StatusBar(
            state: state,
            unsaved: unsaved,
            unpublished: unpublished,
            busy: _busy,
            onDiscard: unsaved ? () => setState(() => _draft = state.draft.copy()) : null,
            onSave: unsaved
                ? () => _run(() => ref.read(imobPlanCatalogRepositoryProvider).save(draft), 'Rascunho salvo.')
                : null,
            onPublish: unpublished && draft.plans.isNotEmpty ? () => _publish(draft) : null,
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
              onPressed: () => _prompt(modules),
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: const Text('Gerar prompt IA'),
              style: OutlinedButton.styleFrom(foregroundColor: kImobAiColor, side: const BorderSide(color: kImobAiColor)),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _import(draft, modules),
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('Importar da IA'),
              style: OutlinedButton.styleFrom(foregroundColor: kImobAiColor, side: const BorderSide(color: kImobAiColor)),
            ),
          ]),
          const SizedBox(height: 22),
          _SectionTitle(
            icon: Icons.view_column_rounded,
            title: 'Planos',
            hint: 'Preço mensal e público de cada plano. No anual, o site aplica o desconto abaixo.',
            action: draft.plans.length < 6
                ? _AddButton(label: 'Novo plano', onTap: () => _editPlan(draft, null))
                : null,
          ),
          const SizedBox(height: 12),
          _DiscountRow(
            discount: draft.yearlyDiscount,
            onChanged: (v) => _edit((c) => c.yearlyDiscount = v),
          ),
          const SizedBox(height: 12),
          if (draft.plans.isEmpty)
            const _Empty('Nenhum plano ainda. Crie o primeiro para publicar no site.')
          else
            Wrap(spacing: 12, runSpacing: 12, children: [
              for (var i = 0; i < draft.plans.length; i++)
                _PlanCard(
                  plan: draft.plans[i],
                  discount: draft.yearlyDiscount,
                  included: draft.rows.where((r) => draft.plans[i].value(r.id) is! ImobPlanExcluded).length,
                  totalRows: draft.rows.length,
                  onEdit: () => _editPlan(draft, draft.plans[i]),
                  onLeft: i > 0 ? () => _edit((c) => c.plans.insert(i - 1, c.plans.removeAt(i))) : null,
                  onRight: i < draft.plans.length - 1 ? () => _edit((c) => c.plans.insert(i + 1, c.plans.removeAt(i))) : null,
                  onDelete: () => _confirmDelete('o plano ${draft.plans[i].name}', () => _edit((c) => c.plans.removeAt(i))),
                ),
            ]),
          const SizedBox(height: 28),
          _SectionTitle(
            icon: Icons.extension_rounded,
            title: 'Módulos em cada plano',
            hint: 'Cada linha é um módulo do Banco de Módulos com o nome que aparece no site. '
                'Toque na célula para marcar incluído, não incluído ou com observação.',
            action: draft.rows.length < 30
                ? _AddButton(label: 'Adicionar módulo', onTap: () => _editRow(draft, modules, null))
                : null,
          ),
          const SizedBox(height: 12),
          if (draft.rows.isEmpty)
            const _Empty('Nenhuma linha. Adicione os módulos que o cliente recebe.')
          else
            _Matrix(
              catalog: draft,
              modules: modules,
              onCell: (plan, row, value) => _edit((c) {
                c.plan(plan.id)!.items[row.id] = value;
              }),
              onEditRow: (row) => _editRow(draft, modules, row),
              onMoveRow: (i, delta) => _edit((c) => c.rows.insert(i + delta, c.rows.removeAt(i))),
              onDeleteRow: (i) => _confirmDelete('a linha ${draft.rows[i].label}', () => _edit((c) {
                    final id = c.rows.removeAt(i).id;
                    for (final p in c.plans) {
                      p.items.remove(id);
                    }
                  })),
            ),
          const SizedBox(height: 28),
          _SectionTitle(
            icon: Icons.add_circle_outline_rounded,
            title: 'Adicionais',
            hint: 'Módulos vendidos à parte, mostrados em "Potencialize seu plano com adicionais".',
            action: draft.addons.length < 12
                ? _AddButton(label: 'Novo adicional', onTap: () => _editAddon(draft, modules, null))
                : null,
          ),
          const SizedBox(height: 12),
          if (draft.addons.isEmpty)
            const _Empty('Nenhum adicional. A seção some do site quando está vazia.')
          else
            Wrap(spacing: 12, runSpacing: 12, children: [
              for (var i = 0; i < draft.addons.length; i++)
                _AddonCard(
                  addon: draft.addons[i],
                  module: _module(modules, draft.addons[i].moduleId),
                  onEdit: () => _editAddon(draft, modules, draft.addons[i]),
                  onDelete: () => _confirmDelete('o adicional ${draft.addons[i].label}', () => _edit((c) => c.addons.removeAt(i))),
                ),
            ]),
        ]);
      },
    );
  }

  Future<void> _confirmDelete(String what, VoidCallback onYes) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Remover $what?', style: alnText(16, weight: FontWeight.w800)),
        content: Text('Só sai do rascunho. O site muda quando você publicar.', style: alnText(13, color: kAlnTextSec)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _kRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (ok == true) onYes();
  }

  // ── Diálogos ──

  Future<void> _editPlan(ImobPlanCatalog draft, ImobSitePlan? plan) async {
    final name = TextEditingController(text: plan?.name ?? '');
    final audience = TextEditingController(text: plan?.audience ?? '');
    final monthly = TextEditingController(text: _num(plan?.monthlyPrice));
    final setup = TextEditingController(text: _num(plan?.setupPrice));
    final setupNote = TextEditingController(text: plan?.setupNote ?? 'Consulte valor de implantação');
    var popular = plan?.popular ?? false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => _FormDialog(
          title: plan == null ? 'Novo plano' : 'Editar plano',
          children: [
            _Field(name, 'Nome', hint: 'Ex.: Profissional'),
            _Field(audience, 'Para quem é', hint: 'Ex.: Corretor ou imobiliária em crescimento'),
            Row(children: [
              Expanded(child: _Field(monthly, 'Mensalidade (R\$)', money: true)),
              const SizedBox(width: 12),
              Expanded(child: _Field(setup, 'Implantação (R\$)', money: true)),
            ]),
            _Field(setupNote, 'Nota de implantação', hint: 'Ex.: Consulte valor de implantação'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: popular,
              activeThumbColor: _kGold,
              onChanged: (v) => setD(() => popular = v),
              title: Text('Destacar como "Mais popular"', style: alnText(13.5)),
            ),
          ],
          onSave: () {
            if (name.text.trim().isEmpty) return;
            Navigator.pop(ctx, true);
          },
        ),
      ),
    );
    if (saved != true) return;
    _edit((c) {
      final target = plan == null
          ? (ImobSitePlan(
              id: ImobPlanCatalog.uniqueId(name.text, c.plans.map((p) => p.id), fallback: 'plano'),
              name: '',
              items: {for (final r in c.rows) r.id: const ImobPlanIncluded()},
            )..let(c.plans.add))
          : c.plan(plan.id)!;
      target
        ..name = name.text.trim()
        ..audience = audience.text.trim()
        ..monthlyPrice = _parse(monthly.text)
        ..setupPrice = _parse(setup.text)
        ..setupNote = setupNote.text.trim()
        ..popular = popular;
      if (popular) {
        for (final p in c.plans) {
          if (p.id != target.id) p.popular = false;
        }
      }
    });
  }

  Future<void> _editRow(ImobPlanCatalog draft, List<BizModule> modules, ImobPlanRow? row) async {
    final label = TextEditingController(text: row?.label ?? '');
    String? moduleId = row?.moduleId;
    final used = {for (final r in draft.rows) if (r.id != row?.id && r.moduleId != null) r.moduleId};

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => _FormDialog(
          title: row == null ? 'Adicionar módulo ao site' : 'Editar linha',
          children: [
            _ModulePicker(
              modules: modules,
              value: moduleId,
              disabled: used.whereType<String>().toSet(),
              onChanged: (id) => setD(() {
                moduleId = id;
                final m = _module(modules, id);
                if (m != null && label.text.trim().isEmpty) label.text = m.name;
              }),
            ),
            _Field(label, 'Nome no site', hint: 'Ex.: Site com catálogo, busca e filtros'),
          ],
          onSave: () {
            if (label.text.trim().isEmpty) return;
            Navigator.pop(ctx, true);
          },
        ),
      ),
    );
    if (saved != true) return;
    _edit((c) {
      if (row == null) {
        final id = ImobPlanCatalog.uniqueId(label.text, c.rows.map((r) => r.id), fallback: 'recurso');
        c.rows.add(ImobPlanRow(id: id, moduleId: moduleId, label: label.text.trim()));
        for (final p in c.plans) {
          p.items[id] = const ImobPlanExcluded();
        }
      } else {
        final target = c.rows.firstWhere((r) => r.id == row.id);
        target
          ..label = label.text.trim()
          ..moduleId = moduleId;
      }
    });
  }

  Future<void> _editAddon(ImobPlanCatalog draft, List<BizModule> modules, ImobPlanAddon? addon) async {
    final label = TextEditingController(text: addon?.label ?? '');
    final description = TextEditingController(text: addon?.description ?? '');
    final price = TextEditingController(text: _num(addon?.price));
    final href = TextEditingController(text: addon?.href ?? '');
    String? moduleId = addon?.moduleId;
    var billing = addon?.billing ?? 'consulta';
    var icon = addon?.icon ?? 'sparkles';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => _FormDialog(
          title: addon == null ? 'Novo adicional' : 'Editar adicional',
          children: [
            _ModulePicker(
              modules: modules,
              value: moduleId,
              onChanged: (id) => setD(() {
                moduleId = id;
                final m = _module(modules, id);
                if (m != null && label.text.trim().isEmpty) label.text = m.name;
                if (m != null && description.text.trim().isEmpty) description.text = m.description;
              }),
            ),
            _Field(label, 'Nome no site', hint: 'Ex.: Domínio próprio'),
            _Field(description, 'Descrição', maxLines: 2),
            Row(children: [
              Expanded(
                child: _Dropdown<String>(
                  label: 'Cobrança',
                  value: billing,
                  items: {for (final e in kImobAddonBillings.entries) e.key: e.value},
                  onChanged: (v) => setD(() => billing = v),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: _Field(price, 'Preço (R\$)', money: true, enabled: billing != 'consulta')),
            ]),
            Row(children: [
              Expanded(
                child: _Dropdown<String>(
                  label: 'Ícone',
                  value: icon,
                  items: {for (final k in kImobAddonIcons) k: k},
                  itemIcon: (k) => _kAddonIcons[k],
                  onChanged: (v) => setD(() => icon = v),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: _Field(href, 'Link (opcional)', hint: '/produtos/sites')),
            ]),
          ],
          onSave: () {
            if (label.text.trim().isEmpty) return;
            Navigator.pop(ctx, true);
          },
        ),
      ),
    );
    if (saved != true) return;
    _edit((c) {
      final target = addon == null
          ? (ImobPlanAddon(id: ImobPlanCatalog.uniqueId(label.text, c.addons.map((a) => a.id), fallback: 'adicional'), label: '')
            ..let(c.addons.add))
          : c.addons.firstWhere((a) => a.id == addon.id);
      target
        ..moduleId = moduleId
        ..label = label.text.trim()
        ..description = description.text.trim()
        ..billing = billing
        ..price = billing == 'consulta' ? 0 : _parse(price.text)
        ..icon = icon
        ..href = href.text.trim().isEmpty ? null : href.text.trim();
    });
  }
}

extension<T> on T {
  T let(void Function(T) f) {
    f(this);
    return this;
  }
}

BizModule? _module(List<BizModule> modules, String? id) {
  if (id == null) return null;
  for (final m in modules) {
    if (m.id == id) return m;
  }
  return null;
}

String _num(double? v) => v == null || v == 0 ? '' : (v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2));
/// Aceita "1.234,56", "97,90" e "97.9".
double _parse(String s) {
  final t = s.trim();
  final normalized = t.contains(',') ? t.replaceAll('.', '').replaceAll(',', '.') : t;
  return double.tryParse(normalized) ?? 0;
}

String _fmtDate(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year} às ${two(d.hour)}:${two(d.minute)}';
}

// ───────────────────────────── Peças ─────────────────────────────

class _Box extends StatelessWidget {
  final Widget child;
  final Color? border;
  final EdgeInsets padding;
  const _Box({required this.child, this.border, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border ?? kAlnBorder),
        ),
        child: child,
      );
}

class _StatusBar extends StatelessWidget {
  final ImobPlanCatalogState state;
  final bool unsaved, unpublished, busy;
  final VoidCallback? onDiscard, onSave, onPublish;
  const _StatusBar({
    required this.state,
    required this.unsaved,
    required this.unpublished,
    required this.busy,
    required this.onDiscard,
    required this.onSave,
    required this.onPublish,
  });

  @override
  Widget build(BuildContext context) {
    final published = state.publishedAt;
    final color = unpublished ? _kGold : _kGreen;
    return _Box(
      border: color.withValues(alpha: 0.35),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(unpublished ? Icons.pending_rounded : Icons.verified_rounded, color: color, size: 20),
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(
                published == null
                    ? 'Ainda não publicado: o site mostra os planos padrão'
                    : unpublished
                        ? 'Há alterações que ainda não estão no site'
                        : 'O site está igual a este rascunho',
                style: alnText(13.5, weight: FontWeight.w700, color: color),
              ),
              if (published != null)
                Text('Publicado em ${_fmtDate(published)}${state.publishedBy != null ? ' por ${state.publishedBy}' : ''}',
                    style: alnText(11.5, color: kAlnTextSec)),
              if (unsaved) Text('Rascunho com alterações não salvas', style: alnText(11.5, color: _kGold)),
            ]),
          ]),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (onDiscard != null)
              TextButton(onPressed: busy ? null : onDiscard, child: const Text('Descartar')),
            OutlinedButton.icon(
              onPressed: busy ? null : onSave,
              icon: const Icon(Icons.save_outlined, size: 18),
              label: const Text('Salvar rascunho'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _kGreen, foregroundColor: Colors.black),
              onPressed: busy ? null : onPublish,
              icon: busy
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.public_rounded, size: 18),
              label: const Text('Publicar no site'),
            ),
          ]),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final String title, hint;
  final Widget? action;
  const _SectionTitle({required this.icon, required this.title, required this.hint, this.action});

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: kImobAccent, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: alnText(16, weight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(hint, style: alnText(12.5, color: kAlnTextSec)),
          ]),
        ),
        if (action != null) ...[const SizedBox(width: 12), action!],
      ]);
}

class _AddButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _AddButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(foregroundColor: kImobAccent, side: BorderSide(color: kImobAccent.withValues(alpha: 0.5))),
        onPressed: onTap,
        icon: const Icon(Icons.add_rounded, size: 18),
        label: Text(label),
      );
}

class _Empty extends StatelessWidget {
  final String text;
  const _Empty(this.text);

  @override
  Widget build(BuildContext context) =>
      _Box(child: Text(text, style: alnText(13, color: kAlnTextSec), textAlign: TextAlign.center));
}

class _DiscountRow extends StatelessWidget {
  final double discount;
  final ValueChanged<double> onChanged;
  const _DiscountRow({required this.discount, required this.onChanged});

  @override
  Widget build(BuildContext context) => _Box(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(children: [
          Text('Desconto no anual', style: alnText(13, weight: FontWeight.w700)),
          Expanded(
            child: Slider(
              value: (discount * 100).clamp(0, 50).toDouble(),
              min: 0,
              max: 50,
              divisions: 50,
              activeColor: _kGreen,
              label: '${(discount * 100).round()}%',
              onChanged: (v) => onChanged((v.round()) / 100),
            ),
          ),
          SizedBox(
            width: 48,
            child: Text('${(discount * 100).round()}%',
                textAlign: TextAlign.end, style: alnText(14, weight: FontWeight.w800, color: _kGreen)),
          ),
        ]),
      );
}

class _PlanCard extends StatelessWidget {
  final ImobSitePlan plan;
  final double discount;
  final int included, totalRows;
  final VoidCallback onEdit, onDelete;
  final VoidCallback? onLeft, onRight;
  const _PlanCard({
    required this.plan,
    required this.discount,
    required this.included,
    required this.totalRows,
    required this.onEdit,
    required this.onDelete,
    required this.onLeft,
    required this.onRight,
  });

  @override
  Widget build(BuildContext context) {
    final color = plan.popular ? _kGold : kImobAccent;
    return SizedBox(
      width: 270,
      child: _Box(
        border: color.withValues(alpha: plan.popular ? 0.6 : 0.3),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(plan.name, style: alnText(18, weight: FontWeight.w900))),
            if (plan.popular) const Icon(Icons.star_rounded, color: _kGold, size: 18),
          ]),
          if (plan.audience.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(plan.audience, style: alnText(12, color: kAlnTextSec), maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
          const SizedBox(height: 12),
          Text('${imobBrl(plan.monthlyPrice)}/mês', style: alnText(22, weight: FontWeight.w900, color: color)),
          Text('Anual: ${imobBrl(plan.yearlyPerMonth(discount))}/mês · ${imobBrl(plan.yearlyPerMonth(discount) * 12)}/ano',
              style: alnText(11.5, color: kAlnTextSec)),
          if (plan.setupPrice > 0)
            Text('Implantação: ${imobBrl(plan.setupPrice)}', style: alnText(11.5, color: kAlnTextSec))
          else if (plan.setupNote.isNotEmpty)
            Text(plan.setupNote, style: alnText(11.5, color: kAlnTextSec).copyWith(fontStyle: FontStyle.italic)),
          const SizedBox(height: 10),
          Text('$included de $totalRows módulos', style: alnText(12, weight: FontWeight.w700, color: _kGreen)),
          const SizedBox(height: 6),
          Row(children: [
            IconButton(tooltip: 'Mover para a esquerda', onPressed: onLeft, icon: const Icon(Icons.chevron_left_rounded, size: 20)),
            IconButton(tooltip: 'Mover para a direita', onPressed: onRight, icon: const Icon(Icons.chevron_right_rounded, size: 20)),
            const Spacer(),
            IconButton(tooltip: 'Editar', onPressed: onEdit, icon: const Icon(Icons.edit_outlined, size: 18, color: kAlnTextSec)),
            IconButton(tooltip: 'Remover', onPressed: onDelete, icon: const Icon(Icons.delete_outline_rounded, size: 18, color: _kRed)),
          ]),
        ]),
      ),
    );
  }
}

class _ModuleBadge extends StatelessWidget {
  final String? moduleId;
  final BizModule? module;
  const _ModuleBadge({required this.moduleId, required this.module});

  @override
  Widget build(BuildContext context) {
    final (String text, Color color) = moduleId == null
        ? ('Sem módulo', kAlnTextSec)
        : module == null
            ? ('Módulo removido', _kRed)
            : !module!.isActive
                ? ('${module!.name} · inativo', _kGold)
                : (module!.name, _kGreen);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.extension_rounded, size: 12, color: color),
      const SizedBox(width: 4),
      Flexible(child: Text(text, style: alnText(11, color: color), overflow: TextOverflow.ellipsis)),
    ]);
  }
}

class _Matrix extends StatelessWidget {
  final ImobPlanCatalog catalog;
  final List<BizModule> modules;
  final void Function(ImobSitePlan plan, ImobPlanRow row, ImobPlanValue value) onCell;
  final void Function(ImobPlanRow row) onEditRow;
  final void Function(int index, int delta) onMoveRow;
  final void Function(int index) onDeleteRow;
  const _Matrix({
    required this.catalog,
    required this.modules,
    required this.onCell,
    required this.onEditRow,
    required this.onMoveRow,
    required this.onDeleteRow,
  });

  @override
  Widget build(BuildContext context) {
    const labelWidth = 320.0;
    const cellWidth = 150.0;
    const actionsWidth = 120.0;
    final plans = catalog.plans;
    final rows = catalog.rows;

    Widget headerCell(String text, {double width = cellWidth, TextAlign align = TextAlign.center}) => SizedBox(
          width: width,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Text(text, textAlign: align, style: alnText(12, weight: FontWeight.w800, color: kAlnTextSec, spacing: 0.4)),
          ),
        );

    return _Box(
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            headerCell('MÓDULO NO SITE', width: labelWidth, align: TextAlign.start),
            for (final p in plans) headerCell(p.name.toUpperCase()),
            headerCell('', width: actionsWidth),
          ]),
          for (var i = 0; i < rows.length; i++)
            Container(
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: kAlnBorder))),
              child: Row(children: [
                SizedBox(
                  width: labelWidth,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(rows[i].label, style: alnText(13, weight: FontWeight.w600)),
                      const SizedBox(height: 3),
                      _ModuleBadge(moduleId: rows[i].moduleId, module: _module(modules, rows[i].moduleId)),
                    ]),
                  ),
                ),
                for (final p in plans)
                  SizedBox(
                    width: cellWidth,
                    child: Center(child: _Cell(value: p.value(rows[i].id), onChanged: (v) => onCell(p, rows[i], v))),
                  ),
                SizedBox(
                  width: actionsWidth,
                  child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                    _MiniIcon(Icons.arrow_upward_rounded, 'Subir', i > 0 ? () => onMoveRow(i, -1) : null),
                    _MiniIcon(Icons.arrow_downward_rounded, 'Descer', i < rows.length - 1 ? () => onMoveRow(i, 1) : null),
                    _MiniIcon(Icons.edit_outlined, 'Editar', () => onEditRow(rows[i])),
                    _MiniIcon(Icons.close_rounded, 'Remover', () => onDeleteRow(i), color: _kRed),
                  ]),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _MiniIcon extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final Color color;
  const _MiniIcon(this.icon, this.tooltip, this.onTap, {this.color = kAlnTextSec});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
        onPressed: onTap,
        icon: Icon(icon, size: 16, color: onTap == null ? kAlnBorder : color),
      );
}

class _Cell extends StatelessWidget {
  final ImobPlanValue value;
  final ValueChanged<ImobPlanValue> onChanged;
  const _Cell({required this.value, required this.onChanged});

  Future<void> _note(BuildContext context) async {
    final ctrl = TextEditingController(text: value is ImobPlanNote ? (value as ImobPlanNote).note : '');
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => _FormDialog(
        title: 'Observação',
        children: [_Field(ctrl, 'Texto curto', hint: 'Ex.: Pago à parte · Incluída no plano', maxLength: 60)],
        onSave: () => Navigator.pop(ctx, ctrl.text.trim()),
      ),
    );
    if (note == null) return;
    onChanged(note.isEmpty ? const ImobPlanIncluded() : ImobPlanNote(note));
  }

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color color, String? text) = switch (value) {
      ImobPlanIncluded() => (Icons.check_circle_rounded, _kGreen, null),
      ImobPlanExcluded() => (Icons.remove_circle_outline_rounded, kAlnTextSec, null),
      ImobPlanNote(:final note) => (Icons.info_rounded, kImobAccent, note),
    };
    return PopupMenuButton<int>(
      tooltip: 'Alterar',
      color: kAlnSurfaceAlt,
      onSelected: (i) {
        if (i == 0) onChanged(const ImobPlanIncluded());
        if (i == 1) onChanged(const ImobPlanExcluded());
        if (i == 2) _note(context);
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 0, child: Text('✓ Incluído')),
        PopupMenuItem(value: 1, child: Text('✗ Não incluído')),
        PopupMenuItem(value: 2, child: Text('ⓘ Incluído com observação…')),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: color, size: 22),
          if (text != null)
            Text(text, style: alnText(10.5, color: color), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis),
        ]),
      ),
    );
  }
}

class _AddonCard extends StatelessWidget {
  final ImobPlanAddon addon;
  final BizModule? module;
  final VoidCallback onEdit, onDelete;
  const _AddonCard({required this.addon, required this.module, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final price = addon.billing == 'consulta'
        ? 'Sob consulta'
        : '${imobBrl(addon.price)} ${kImobAddonBillings[addon.billing]}';
    return SizedBox(
      width: 300,
      child: _Box(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(color: kImobAccent.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
              child: Icon(_kAddonIcons[addon.icon] ?? Icons.auto_awesome_outlined, size: 16, color: kImobAccent),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(addon.label, style: alnText(14, weight: FontWeight.w800))),
            _MiniIcon(Icons.edit_outlined, 'Editar', onEdit),
            _MiniIcon(Icons.delete_outline_rounded, 'Remover', onDelete, color: _kRed),
          ]),
          if (addon.description.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(addon.description, style: alnText(12, color: kAlnTextSec), maxLines: 3, overflow: TextOverflow.ellipsis),
            ),
          const SizedBox(height: 8),
          Text(price, style: alnText(12.5, weight: FontWeight.w700, color: _kGreen)),
          const SizedBox(height: 4),
          _ModuleBadge(moduleId: addon.moduleId, module: module),
        ]),
      ),
    );
  }
}

// ───────────────────────────── Formulários ─────────────────────────────

class _FormDialog extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final VoidCallback onSave;
  const _FormDialog({required this.title, required this.children, required this.onSave});

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text(title, style: alnText(17, weight: FontWeight.w800)),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final c in children) Padding(padding: const EdgeInsets.only(bottom: 12), child: c),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kImobAccent),
            onPressed: onSave,
            child: const Text('OK'),
          ),
        ],
      );
}

InputDecoration _decoration(String label, {String? hint}) => InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: alnText(13, color: kAlnTextSec),
      hintStyle: alnText(12.5, color: kAlnTextSec.withValues(alpha: 0.6)),
      filled: true,
      fillColor: kAlnSurfaceAlt,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kAlnBorder)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kAlnBorder)),
    );

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool money, enabled;
  final int maxLines;
  final int? maxLength;
  const _Field(
    this.controller,
    this.label, {
    this.hint,
    this.money = false,
    this.enabled = true,
    this.maxLines = 1,
    this.maxLength,
  });

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        enabled: enabled,
        maxLines: maxLines,
        maxLength: maxLength,
        style: alnText(14),
        keyboardType: money ? const TextInputType.numberWithOptions(decimal: true) : null,
        inputFormatters: money ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))] : null,
        decoration: _decoration(label, hint: hint),
      );
}

class _Dropdown<T> extends StatelessWidget {
  final String label;
  final T value;
  final Map<T, String> items;
  final IconData? Function(T)? itemIcon;
  final ValueChanged<T> onChanged;
  const _Dropdown({required this.label, required this.value, required this.items, required this.onChanged, this.itemIcon});

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<T>(
        initialValue: value,
        dropdownColor: kAlnSurfaceAlt,
        style: alnText(14),
        decoration: _decoration(label),
        items: [
          for (final e in items.entries)
            DropdownMenuItem(
              value: e.key,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (itemIcon?.call(e.key) != null) ...[Icon(itemIcon!(e.key), size: 16, color: kImobAccent), const SizedBox(width: 8)],
                Text(e.value),
              ]),
            ),
        ],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      );
}

/// Escolhe um módulo do Banco de Módulos (ou nenhum).
class _ModulePicker extends StatelessWidget {
  final List<BizModule> modules;
  final String? value;
  final Set<String> disabled;
  final ValueChanged<String?> onChanged;
  const _ModulePicker({required this.modules, required this.value, required this.onChanged, this.disabled = const {}});

  @override
  Widget build(BuildContext context) {
    final options = [
      for (final m in modules)
        if (m.isActive || m.id == value) m,
    ];
    final known = value == null || options.any((m) => m.id == value);
    return DropdownButtonFormField<String?>(
      initialValue: known ? value : null,
      isExpanded: true,
      dropdownColor: kAlnSurfaceAlt,
      style: alnText(14),
      decoration: _decoration('Módulo do Banco de Módulos'),
      items: [
        DropdownMenuItem<String?>(value: null, child: Text('Nenhum (linha livre)', style: alnText(14, color: kAlnTextSec))),
        for (final m in options)
          DropdownMenuItem<String?>(
            value: m.id,
            enabled: !disabled.contains(m.id),
            child: Text(
              '${m.name}${m.isActive ? '' : ' (inativo)'}${disabled.contains(m.id) ? ' · já no site' : ''}',
              overflow: TextOverflow.ellipsis,
              style: alnText(14, color: disabled.contains(m.id) ? kAlnTextSec : Colors.white),
            ),
          ),
      ],
      onChanged: onChanged,
    );
  }
}
