import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/utils/url_helper.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../../../core/theme/flow_background.dart';
import 'widgets/fitflow_org_edit_sheet.dart';

class FlowOSFitflowCtDetailScreen extends ConsumerStatefulWidget {
  final String productId;
  final String organizationId;
  final Map<String, dynamic>? productData;

  const FlowOSFitflowCtDetailScreen({
    super.key,
    required this.productId,
    required this.organizationId,
    this.productData,
  });

  @override
  ConsumerState<FlowOSFitflowCtDetailScreen> createState() =>
      _FlowOSFitflowCtDetailScreenState();
}

class _FlowOSFitflowCtDetailScreenState
    extends ConsumerState<FlowOSFitflowCtDetailScreen> {
  Map<String, dynamic>? _data;
  Map<String, dynamic> _checklistState = {};
  List<dynamic> _checklistItems = [];
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  final _notesController = TextEditingController();
  final _monthlyController = TextEditingController();
  final _setupController = TextEditingController();
  final _billingDayController = TextEditingController(text: '10');

  Color get _themeColor =>
      widget.productData?['color'] as Color? ?? const Color(0xFF00F0FF);

  Color get _brandColor =>
      _parseHexColor(_data?['primaryColor']?.toString()) ?? _themeColor;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _notesController.dispose();
    _monthlyController.dispose();
    _setupController.dispose();
    _billingDayController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final data = await convex.query('organizations:getAdmin', {
        'organizationId': widget.organizationId,
      });
      if (!mounted) return;
      final map = Map<String, dynamic>.from(data as Map? ?? {});
      _notesController.text = map['lifecycleNotes']?.toString() ?? '';
      _monthlyController.text =
          (((map['contractedMonthlyCents'] as num?) ?? 0) / 100).toStringAsFixed(2);
      _setupController.text =
          (((map['setupFeeCents'] as num?) ?? 0) / 100).toStringAsFixed(2);
      _billingDayController.text = (map['billingDay'] ?? 10).toString();
      setState(() {
        _data = map;
        _isLoading = false;
      });
      await _loadChecklist();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _saveContract() async {
    setState(() => _isSaving = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('organizations:updateLifecycle', {
        'organizationId': widget.organizationId,
        'lifecycleNotes': _notesController.text.trim(),
        'contractedMonthlyCents':
            (double.tryParse(_monthlyController.text.replaceAll(',', '.')) ?? 0) * 100,
        'setupFeeCents':
            (double.tryParse(_setupController.text.replaceAll(',', '.')) ?? 0) * 100,
        'billingDay': int.tryParse(_billingDayController.text) ?? 10,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Contrato atualizado.')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _setLifecycle(String status, {bool confirm = false}) async {
    if (confirm) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF16161C),
          title: const Text('Confirmar ação', style: TextStyle(color: Colors.white)),
          content: Text(
            'Alterar ciclo de vida para "$status"?',
            style: const TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirmar')),
          ],
        ),
      );
      if (ok != true) return;
    }

    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('organizations:updateLifecycle', {
        'organizationId': widget.organizationId,
        'lifecycleStatus': status,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Status alterado para $status.')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro: $e')),
      );
    }
  }

  Future<void> _generateSetupInvoice() async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('fit_billing:generateSetupInvoice', {
        'organizationId': widget.organizationId,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fatura de adesão gerada.')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro: $e')),
      );
    }
  }

  Future<void> _markPaid(String invoiceId) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('platformSubscription:markAsPaid', {
        'subscriptionPaymentId': invoiceId,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fatura marcada como paga.')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro: $e')),
      );
    }
  }

  Future<void> _loadChecklist() async {
    try {
      final convex = ref.read(convexClientProvider);
      final data = await convex.query('organizations:getOnboardingChecklist', {
        'organizationId': widget.organizationId,
      });
      if (!mounted || data == null) return;
      final map = Map<String, dynamic>.from(data as Map);
      setState(() {
        _checklistItems = List<dynamic>.from(map['checklist'] ?? []);
        _checklistState = Map<String, dynamic>.from(map['checklistState'] ?? {});
      });
    } catch (_) {}
  }

  Future<void> _toggleChecklistItem(String itemId, bool value) async {
    setState(() => _checklistState[itemId] = value);
    try {
      final convex = ref.read(convexClientProvider);
      final res = await convex.mutation('organizations:updateOnboardingChecklist', {
        'organizationId': widget.organizationId,
        'itemId': itemId,
        'done': value,
      });
      if (!mounted) return;
      setState(() {
        _checklistState = Map<String, dynamic>.from(
          (res as Map?)?['checklistState'] as Map? ?? _checklistState,
        );
      });
    } catch (_) {}
  }

  Future<void> _setPayout(String invoiceId, String destination) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('fit_billing:updateInvoicePayout', {
        'invoiceId': invoiceId,
        'payoutDestination': destination,
      });
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro: $e')),
      );
    }
  }

  int get _checklistDoneCount => _checklistItems.where((raw) {
        final id = (raw as Map)['id']?.toString() ?? '';
        return _checklistState[id] == true;
      }).length;

  double get _checklistProgress =>
      _checklistItems.isEmpty ? 0 : _checklistDoneCount / _checklistItems.length;

  @override
  Widget build(BuildContext context) {
    final name = _data?['name']?.toString() ?? 'CT';

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: IconThemeData(color: _themeColor),
          title: FlowAppBarTitle(
            title: name,
            icon: Icons.apartment_outlined,
            gradientColors: [_themeColor, const Color(0xFF8B5CF6)],
          ),
          actions: [
            IconButton(
              onPressed: _data == null
                  ? null
                  : () async {
                      final saved = await showFitflowOrgEditSheet(
                        context,
                        ref,
                        org: _data!,
                        themeColor: _brandColor,
                      );
                      if (saved) _load();
                    },
              icon: const Icon(Icons.edit_rounded),
              tooltip: 'Editar organização',
            ),
            IconButton(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Atualizar',
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: _isLoading
            ? Center(child: CircularProgressIndicator(color: _themeColor))
            : _error != null
                ? Center(
                    child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                  )
                : RefreshIndicator(
                    color: _themeColor,
                    onRefresh: _load,
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      slivers: [
                        SliverToBoxAdapter(child: _buildHero()),
                        SliverToBoxAdapter(child: _buildLifecycleStrip()),
                        SliverToBoxAdapter(child: _buildContractSection()),
                        SliverToBoxAdapter(child: _buildInvoicesSection()),
                        SliverToBoxAdapter(child: _buildChecklistSection()),
                        SliverToBoxAdapter(child: _buildActionsGrid()),
                        const SliverToBoxAdapter(child: SizedBox(height: 32)),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _buildHero() {
    final name = _data?['name']?.toString() ?? 'CT';
    final slug = _data?['slug']?.toString() ?? '';
    final lifecycle = _data?['lifecycleStatus']?.toString() ?? 'active';
    final plan = _data?['platformPlan']?.toString() ?? 'basico';
    final overdue = _data?['isOverdue'] == true;
    final logoUrl = _data?['logoUrl']?.toString() ?? '';
    final lcColor = _lifecycleColor(lifecycle);
    final monthly = ((_data?['contractedMonthlyCents'] as num?) ?? 0) / 100;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  _brandColor.withValues(alpha: 0.18),
                  const Color(0xFF8B5CF6).withValues(alpha: 0.1),
                  Colors.black.withValues(alpha: 0.35),
                ],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLogoAvatar(logoUrl, name, lcColor),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'DOSSIÊ DO CT',
                            style: GoogleFonts.orbitron(
                              color: _brandColor,
                              fontSize: 9,
                              letterSpacing: 2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            name,
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(slug, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _chip(_lifecycleLabel(lifecycle), lcColor),
                              _chip(plan.toUpperCase(), _themeColor),
                              if (monthly > 0) _chip('R\$ ${monthly.toStringAsFixed(0)}/mês', Colors.tealAccent),
                              if (lifecycle == 'partnership') _chip('PARCERIA FGA', Colors.purpleAccent),
                              if (overdue) _chip('INADIMPLENTE', Colors.redAccent),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (_checklistItems.isNotEmpty)
                      _ChecklistRing(
                        progress: _checklistProgress,
                        done: _checklistDoneCount,
                        total: _checklistItems.length,
                        color: _brandColor,
                      ),
                  ],
                ),
                if (_data?['adhesionPaidAt'] != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.greenAccent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.greenAccent.withValues(alpha: 0.25)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.verified_rounded, color: Colors.greenAccent, size: 16),
                        SizedBox(width: 8),
                        Text(
                          'Adesão FGA confirmada',
                          style: TextStyle(color: Colors.greenAccent, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogoAvatar(String logoUrl, String name, Color ringColor) {
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: ringColor.withValues(alpha: 0.6), width: 2.5),
        boxShadow: [
          BoxShadow(color: ringColor.withValues(alpha: 0.25), blurRadius: 16, spreadRadius: 1),
        ],
      ),
      child: ClipOval(
        child: logoUrl.isNotEmpty
            ? Image.network(
                normalizeUrl(logoUrl),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _initialBox(initial, ringColor),
              )
            : _initialBox(initial, ringColor),
      ),
    );
  }

  Widget _initialBox(String initial, Color color) {
    return Container(
      color: color.withValues(alpha: 0.15),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(color: color, fontSize: 28, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildLifecycleStrip() {
    final current = _data?['lifecycleStatus']?.toString() ?? 'active';
    const steps = [
      ('pilot', 'Piloto', Icons.science_outlined),
      ('active', 'Ativo', Icons.check_circle_outline),
      ('partnership', 'Parceria', Icons.handshake_outlined),
      ('paused', 'Pausado', Icons.pause_circle_outline),
      ('closed', 'Encerrado', Icons.block),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel('CICLO DE VIDA', Icons.timeline_rounded),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: steps.map((step) {
                final (id, label, icon) = step;
                final selected = current == id;
                final color = selected ? _lifecycleColor(id) : Colors.white38;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    avatar: Icon(icon, size: 16, color: color),
                    label: Text(label),
                    onPressed: selected
                        ? null
                        : () => _setLifecycle(
                              id,
                              confirm: id == 'closed' || id == 'paused',
                            ),
                    backgroundColor: selected
                        ? color.withValues(alpha: 0.18)
                        : Colors.white.withValues(alpha: 0.04),
                    side: BorderSide(
                      color: selected ? color.withValues(alpha: 0.5) : Colors.white10,
                    ),
                    labelStyle: TextStyle(
                      color: selected ? color : Colors.white60,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 12,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContractSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      child: _glassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionLabel('CONTRATO FGA', Icons.description_outlined),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: _miniStat('Plano', _data?['platformPlan']?.toString() ?? '—')),
                const SizedBox(width: 8),
                Expanded(
                  child: _miniStat(
                    'Vencimento',
                    'Dia ${_billingDayController.text}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _textField('Mensalidade (R\$)', _monthlyController),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _textField('Adesão (R\$)', _setupController)),
                const SizedBox(width: 12),
                Expanded(
                  child: _textField(
                    'Dia venc.',
                    _billingDayController,
                    keyboard: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _textField('Notas do contrato', _notesController, maxLines: 3),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isSaving ? null : _saveContract,
                style: FilledButton.styleFrom(
                  backgroundColor: _brandColor,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: _isSaving
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black.withValues(alpha: 0.7)),
                      )
                    : const Icon(Icons.save_rounded, size: 18),
                label: const Text('Salvar contrato', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInvoicesSection() {
    final invoices = List<dynamic>.from(_data?['invoices'] ?? []);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      child: _glassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: _sectionLabel('LINHA DO TEMPO · FATURAS', Icons.receipt_long_rounded)),
                TextButton.icon(
                  onPressed: _generateSetupInvoice,
                  icon: Icon(Icons.add, size: 16, color: _brandColor),
                  label: Text('Adesão', style: TextStyle(color: _brandColor, fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (invoices.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.inbox_rounded, size: 40, color: Colors.white.withValues(alpha: 0.15)),
                      const SizedBox(height: 8),
                      const Text('Nenhuma fatura registrada.', style: TextStyle(color: Colors.white38)),
                    ],
                  ),
                ),
              )
            else
              ...invoices.asMap().entries.map((entry) {
                final index = entry.key;
                final inv = Map<String, dynamic>.from(entry.value as Map);
                final isLast = index == invoices.length - 1;
                return _InvoiceTimelineTile(
                  invoice: inv,
                  isLast: isLast,
                  themeColor: _brandColor,
                  onMarkPaid: () => _markPaid(
                    inv['_id']?.toString() ?? inv['id']?.toString() ?? '',
                  ),
                  onSetPayout: _setPayout,
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildChecklistSection() {
    if (_checklistItems.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
        child: _glassCard(
          child: Column(
            children: [
              _sectionLabel('CHECKLIST OPERACIONAL', Icons.checklist_rounded),
              const SizedBox(height: 16),
              const Text(
                'Nenhum checklist salvo para este CT.',
                style: TextStyle(color: Colors.white54),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => context.push(
                  '/admin/products/${widget.productId}/cts/new',
                  extra: widget.productData,
                ),
                child: const Text('Abrir wizard de novo CT'),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      child: _glassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: _sectionLabel('CHECKLIST OPERACIONAL', Icons.checklist_rounded)),
                Text(
                  '$_checklistDoneCount/${_checklistItems.length}',
                  style: TextStyle(color: _brandColor, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: _checklistProgress,
                minHeight: 6,
                backgroundColor: Colors.white.withValues(alpha: 0.06),
                color: _brandColor,
              ),
            ),
            const SizedBox(height: 16),
            ..._checklistItems.asMap().entries.map((entry) {
              final index = entry.key;
              final item = Map<String, dynamic>.from(entry.value as Map);
              final id = item['id']?.toString() ?? '';
              final label = item['label']?.toString() ?? id;
              final automated = item['automated'] == true;
              final done = _checklistState[id] == true;
              final isLast = index == _checklistItems.length - 1;

              return _ChecklistStepTile(
                label: label,
                done: done,
                automated: automated,
                isLast: isLast,
                color: done ? Colors.greenAccent : _brandColor,
                onToggle: automated ? null : (v) => _toggleChecklistItem(id, v),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildActionsGrid() {
    final actions = [
      _ActionCell('Gerar adesão', Icons.receipt_long, _generateSetupInvoice),
      _ActionCell(
        'Ativar',
        Icons.play_circle_outline,
        () => _setLifecycle('active'),
      ),
      _ActionCell(
        'Parceria',
        Icons.handshake_outlined,
        () => _setLifecycle('partnership'),
      ),
      _ActionCell(
        'Encerrar',
        Icons.power_settings_new_rounded,
        () => _setLifecycle('closed', confirm: true),
        danger: true,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel('AÇÕES RÁPIDAS', Icons.bolt_rounded),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.4,
            children: actions.map((a) => _actionButton(a)).toList(),
          ),
        ],
      ),
    );
  }

  Widget _actionButton(_ActionCell action) {
    final color = action.danger ? Colors.redAccent : _brandColor;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: action.onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: color.withValues(alpha: 0.08),
            border: Border.all(color: color.withValues(alpha: 0.22)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(action.icon, color: color, size: 18),
              const SizedBox(width: 8),
              Text(
                action.label,
                style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _glassCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF12121A).withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _sectionLabel(String text, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: _brandColor),
        const SizedBox(width: 8),
        Text(
          text,
          style: GoogleFonts.orbitron(
            color: _brandColor,
            fontSize: 10,
            letterSpacing: 1.6,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _miniStat(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white38, fontSize: 10)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _chip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _textField(
    String label,
    TextEditingController controller, {
    int maxLines = 1,
    TextInputType keyboard = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboard,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white54, fontSize: 12),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.04),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _brandColor.withValues(alpha: 0.5)),
        ),
      ),
    );
  }

  String _lifecycleLabel(String v) {
    switch (v) {
      case 'pilot':
        return 'PILOTO';
      case 'partnership':
        return 'PARCERIA';
      case 'paused':
        return 'PAUSADO';
      case 'closed':
        return 'ENCERRADO';
      default:
        return 'ATIVO';
    }
  }

  Color _lifecycleColor(String v) {
    switch (v) {
      case 'pilot':
        return Colors.amberAccent;
      case 'partnership':
        return Colors.purpleAccent;
      case 'paused':
        return Colors.orangeAccent;
      case 'closed':
        return Colors.white38;
      default:
        return Colors.greenAccent;
    }
  }

  Color? _parseHexColor(String? hex) {
    if (hex == null || hex.isEmpty) return null;
    try {
      final clean = hex.replaceAll('#', '').trim();
      if (clean.length == 6) return Color(int.parse('FF$clean', radix: 16));
      if (clean.length == 8) return Color(int.parse(clean, radix: 16));
    } catch (_) {}
    return null;
  }
}

class _ChecklistRing extends StatelessWidget {
  final double progress;
  final int done;
  final int total;
  final Color color;

  const _ChecklistRing({
    required this.progress,
    required this.done,
    required this.total,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 52,
      height: 52,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: progress,
            strokeWidth: 4,
            backgroundColor: Colors.white.withValues(alpha: 0.08),
            color: color,
          ),
          Text(
            '$done/$total',
            style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

class _InvoiceTimelineTile extends StatelessWidget {
  final Map<String, dynamic> invoice;
  final bool isLast;
  final Color themeColor;
  final VoidCallback onMarkPaid;
  final Future<void> Function(String invoiceId, String destination) onSetPayout;

  const _InvoiceTimelineTile({
    required this.invoice,
    required this.isLast,
    required this.themeColor,
    required this.onMarkPaid,
    required this.onSetPayout,
  });

  Color _statusColor(String status) {
    switch (status) {
      case 'paid':
        return Colors.greenAccent;
      case 'pending':
        return Colors.amberAccent;
      case 'overdue':
        return Colors.redAccent;
      default:
        return Colors.white38;
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = invoice['invoiceType']?.toString() ?? invoice['planName']?.toString() ?? 'fatura';
    final status = invoice['status']?.toString() ?? '';
    final amount = invoice['amount']?.toString() ?? '0';
    final id = invoice['_id']?.toString() ?? invoice['id']?.toString() ?? '';
    final payout = invoice['payoutDestination']?.toString();
    final color = _statusColor(status);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                    boxShadow: [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 8)],
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(width: 2, color: Colors.white.withValues(alpha: 0.08)),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: color.withValues(alpha: 0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          type.toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Text(
                        status.toUpperCase(),
                        style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'R\$ $amount',
                    style: TextStyle(color: themeColor, fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  if (invoice['referenceMonth'] != null)
                    Text(
                      'Ref: ${invoice['referenceMonth']}',
                      style: const TextStyle(color: Colors.white38, fontSize: 11),
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (status != 'paid')
                        TextButton(
                          onPressed: onMarkPaid,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.greenAccent,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Marcar pago', style: TextStyle(fontSize: 11)),
                        ),
                      _payoutChip('Pessoal', payout == 'personal', () => onSetPayout(id, 'personal')),
                      _payoutChip('Empresa', payout == 'company', () => onSetPayout(id, 'company')),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _payoutChip(String label, bool selected, VoidCallback onTap) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontSize: 10)),
      onPressed: onTap,
      backgroundColor: selected ? themeColor.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.04),
      side: BorderSide(color: selected ? themeColor.withValues(alpha: 0.5) : Colors.white10),
      labelStyle: TextStyle(color: selected ? themeColor : Colors.white54),
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
    );
  }
}

class _ChecklistStepTile extends StatelessWidget {
  final String label;
  final bool done;
  final bool automated;
  final bool isLast;
  final Color color;
  final ValueChanged<bool>? onToggle;

  const _ChecklistStepTile({
    required this.label,
    required this.done,
    required this.automated,
    required this.isLast,
    required this.color,
    this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done ? color.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.04),
                    border: Border.all(color: done ? color : Colors.white24, width: 2),
                  ),
                  child: done
                      ? Icon(Icons.check, size: 14, color: color)
                      : null,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: done ? color.withValues(alpha: 0.35) : Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 14, top: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: TextStyle(
                            color: done ? Colors.white54 : Colors.white,
                            fontSize: 13,
                            decoration: done ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        if (automated)
                          const Text(
                            'Automático',
                            style: TextStyle(color: Colors.greenAccent, fontSize: 10),
                          ),
                      ],
                    ),
                  ),
                  if (!automated && onToggle != null)
                    Switch(
                      value: done,
                      onChanged: onToggle,
                      activeColor: color,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionCell {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool danger;

  const _ActionCell(this.label, this.icon, this.onTap, {this.danger = false});
}
