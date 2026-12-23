import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_crm_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Gestor passa vários atendimentos em aberto para outro corretor de uma vez.
class ImobTransferScreen extends ConsumerStatefulWidget {
  const ImobTransferScreen({super.key});

  @override
  ConsumerState<ImobTransferScreen> createState() => _ImobTransferScreenState();
}

class _ImobTransferScreenState extends ConsumerState<ImobTransferScreen> {
  final _selected = <String>{};
  String _from = 'none'; // none | all | userId
  String? _to;
  bool _saving = false;

  Future<void> _transfer(List<String> ids) async {
    setState(() => _saving = true);
    final ok = await imobCrmRun(context, ref, (repo, slug) async {
      for (final id in ids) {
        await repo.assignLead(id, _to, tenantSlug: slug);
      }
    });
    if (!mounted) return;
    // Numa falha no meio do caminho, parte já foi transferida: recarrega de qualquer forma.
    ref.invalidate(imobLeadsProvider);
    setState(() {
      _saving = false;
      _selected.clear();
    });
    if (ok) imobSnack(context, '${ids.length} atendimento${ids.length == 1 ? ' transferido' : 's transferidos'}.');
  }

  @override
  Widget build(BuildContext context) {
    final accent = imobAccent(ref);
    final tenant = ref.watch(imobMyTenantProvider).valueOrNull;
    if (tenant != null && !tenant.isManager) {
      return Center(child: Text('Só o gestor da imobiliária transfere leads.', style: imobText(14)));
    }
    final leadsAsync = ref.watch(imobLeadsProvider);
    final members = (ref.watch(imobTeamProvider).valueOrNull?.members ?? const <ImobMember>[]).where((m) => m.active).toList();

    final open = (leadsAsync.valueOrNull ?? const <ImobLead>[])
        .where((l) => !l.isClick && l.status != 'fechado' && l.status != 'perdido')
        .toList();
    final visible = open.where((l) => _from == 'all' || (_from == 'none' ? l.assignedTo == null : l.assignedTo == _from)).toList();
    final chosen = [for (final l in visible) if (_selected.contains(l.id)) l.id];
    final allChosen = visible.isNotEmpty && chosen.length == visible.length;

    DropdownButtonFormField<String> dropdown(String label, String? value, Map<String, String> options, ValueChanged<String?> onChanged) =>
        DropdownButtonFormField<String>(
          initialValue: options.containsKey(value) ? value : null,
          isExpanded: true,
          dropdownColor: context.imob.surfaceAlt,
          style: imobText(14, color: context.imob.text),
          decoration: imobInput(context, label),
          items: [for (final e in options.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: onChanged,
        );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: leadsAsync.isLoading && open.isEmpty
          ? Center(child: CircularProgressIndicator(color: accent))
          : ImobCentered(
              child: Column(children: [
                ImobHeader(eyebrow: '${visible.length} em aberto', title: 'Transferir leads'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: dropdown(
                    'Mostrar',
                    _from,
                    {'none': 'Aguardando transferência (sem corretor)', 'all': 'Todos', for (final m in members) m.userId: 'De ${m.name}'},
                    (v) => setState(() {
                      _from = v ?? 'none';
                      _selected.clear();
                    }),
                  ),
                ),
                CheckboxListTile(
                  controlAffinity: ListTileControlAffinity.leading,
                  value: allChosen,
                  onChanged: visible.isEmpty
                      ? null
                      : (_) => setState(() => allChosen ? _selected.clear() : _selected.addAll(visible.map((l) => l.id))),
                  title: Text('Selecionar todos', style: imobText(13, weight: FontWeight.w700)),
                ),
                Expanded(
                  child: visible.isEmpty
                      ? Center(child: Text('Nada para transferir.', style: imobText(14, color: context.imob.textSec)))
                      : ListView.builder(
                          itemCount: visible.length,
                          itemBuilder: (context, i) {
                            final l = visible[i];
                            return CheckboxListTile(
                              controlAffinity: ListTileControlAffinity.leading,
                              value: _selected.contains(l.id),
                              onChanged: (v) => setState(() => v == true ? _selected.add(l.id) : _selected.remove(l.id)),
                              title: Text(l.name ?? l.phone ?? 'Sem nome', style: imobText(14, weight: FontWeight.w700)),
                              subtitle: Text(
                                '${l.propertyTitle ?? 'Sem imóvel'} · ${l.assignedName ?? 'Sem corretor'} · ${imobDateTime(l.createdAt)}',
                                style: imobText(12, color: context.imob.textSec),
                              ),
                            );
                          },
                        ),
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  color: context.imob.surface,
                  child: Row(children: [
                    Expanded(
                      child: dropdown('Passar para', _to, {for (final m in members) m.userId: m.name},
                          (v) => setState(() => _to = v)),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: _saving || chosen.isEmpty || _to == null ? null : () => _transfer(chosen),
                      child: Text(_saving ? 'Transferindo…' : 'Transferir (${chosen.length})'),
                    ),
                  ]),
                ),
              ]),
            ),
    );
  }
}
