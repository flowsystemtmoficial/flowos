import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/business.dart';
import '../data/business_leads.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import 'alinhamento_theme.dart';
import 'business_widgets.dart';

Future<void> showLeadEditorDialog(
  BuildContext context, {
  LeadRow? lead,
  List<CompanyRow> markets = const [],
  VoidCallback? onSaved,
}) =>
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => LeadEditorDialog(lead: lead, markets: markets, onSaved: onSaved),
    );

class LeadEditorDialog extends ConsumerStatefulWidget {
  final LeadRow? lead;
  final List<CompanyRow> markets;
  final VoidCallback? onSaved;
  const LeadEditorDialog({super.key, this.lead, this.markets = const [], this.onSaved});

  @override
  ConsumerState<LeadEditorDialog> createState() => _LeadEditorDialogState();
}

class _LeadEditorDialogState extends ConsumerState<LeadEditorDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _contactNameCtrl;
  late final TextEditingController _contactPhoneCtrl;
  late final TextEditingController _contactEmailCtrl;
  late final TextEditingController _monthlyContactsCtrl;
  late final TextEditingController _conversionRateCtrl;
  late final TextEditingController _averageTicketCtrl;
  late final TextEditingController _notesCtrl;

  // Novos campos: Conexões Estratégicas e Próximo Passo
  late final TextEditingController _nicheCtrl;
  late final TextEditingController _indicatedPlanCtrl;
  late final TextEditingController _nextStepCtrl;
  String? _selectedInfraId;
  String? _selectedOfferId;
  DateTime? _nextStepDate;

  String? _selectedMarketId;
  String _selectedStatus = 'novo';
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final l = widget.lead ?? {};
    _nameCtrl = TextEditingController(text: '${l['name'] ?? ''}');
    _contactNameCtrl = TextEditingController(text: '${l['contact_name'] ?? ''}');
    _contactPhoneCtrl = TextEditingController(text: '${l['contact_phone'] ?? ''}');
    _contactEmailCtrl = TextEditingController(text: '${l['contact_email'] ?? ''}');
    _monthlyContactsCtrl = TextEditingController(text: '${l['monthly_contacts'] ?? '0'}');
    _conversionRateCtrl = TextEditingController(text: '${l['conversion_rate'] ?? '0'}');
    _averageTicketCtrl = TextEditingController(text: '${l['average_ticket'] ?? '0'}');
    _notesCtrl = TextEditingController(text: '${l['notes'] ?? ''}');

    _nicheCtrl = TextEditingController(text: '${l['niche'] ?? ''}');
    _indicatedPlanCtrl = TextEditingController(text: '${l['indicated_plan'] ?? ''}');
    _nextStepCtrl = TextEditingController(text: '${l['next_step'] ?? ''}');
    _selectedInfraId = l['infrastructure_id']?.toString();
    _selectedOfferId = l['offer_id']?.toString();

    if (l['next_step_date'] != null && '${l['next_step_date']}'.isNotEmpty) {
      final raw = '${l['next_step_date']}';
      _nextStepDate = DateTime.tryParse(raw.split('T').first);
    }

    _selectedMarketId = l['market_id']?.toString();
    _selectedStatus = l['status']?.toString() ?? 'novo';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _contactNameCtrl.dispose();
    _contactPhoneCtrl.dispose();
    _contactEmailCtrl.dispose();
    _monthlyContactsCtrl.dispose();
    _conversionRateCtrl.dispose();
    _averageTicketCtrl.dispose();
    _notesCtrl.dispose();
    _nicheCtrl.dispose();
    _indicatedPlanCtrl.dispose();
    _nextStepCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final dateStr = _nextStepDate != null
          ? '${_nextStepDate!.year.toString().padLeft(4, '0')}-${_nextStepDate!.month.toString().padLeft(2, '0')}-${_nextStepDate!.day.toString().padLeft(2, '0')}'
          : null;

      final payload = {
        if (widget.lead?['id'] != null) 'id': widget.lead!['id'],
        if (widget.lead?['revision'] != null) 'revision': widget.lead!['revision'],
        'name': _nameCtrl.text.trim(),
        'contact_name': _contactNameCtrl.text.trim(),
        'contact_phone': _contactPhoneCtrl.text.trim(),
        'contact_email': _contactEmailCtrl.text.trim(),
        if (_selectedMarketId != null && _selectedMarketId!.isNotEmpty)
          'market_id': _selectedMarketId,
        'status': _selectedStatus,
        'monthly_contacts': int.tryParse(_monthlyContactsCtrl.text.trim()) ?? 0,
        'conversion_rate': double.tryParse(_conversionRateCtrl.text.trim().replaceAll(',', '.')) ?? 0.0,
        'average_ticket': double.tryParse(_averageTicketCtrl.text.trim().replaceAll(',', '.')) ?? 0.0,
        'notes': _notesCtrl.text.trim(),
        'niche': _nicheCtrl.text.trim(),
        if (_selectedInfraId != null && _selectedInfraId!.isNotEmpty)
          'infrastructure_id': _selectedInfraId,
        if (_selectedOfferId != null && _selectedOfferId!.isNotEmpty)
          'offer_id': _selectedOfferId,
        'indicated_plan': _indicatedPlanCtrl.text.trim(),
        'next_step': _nextStepCtrl.text.trim(),
        if (dateStr != null) 'next_step_date': dateStr,
        if (widget.lead?['diagnosis'] != null) 'diagnosis': widget.lead!['diagnosis'],
        if (widget.lead?['simulation'] != null) 'simulation': widget.lead!['simulation'],
      };

      await ref.read(businessLeadRepositoryProvider).save(payload);
      if (mounted) {
        widget.onSaved?.call();
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.toString().replaceAll('Exception:', '').trim();
        });
      }
    }
  }

  Future<void> _pickNextStepDate() async {
    final now = DateTime.now();
    final initial = _nextStepDate ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 3)),
      builder: (ctx, child) => Theme(
        data: ThemeData.dark().copyWith(
          colorScheme: const ColorScheme.dark(
            primary: kBizCyan,
            onPrimary: Colors.black,
            surface: Color(0xFF13151D),
            onSurface: Colors.white,
          ),
          dialogBackgroundColor: const Color(0xFF13151D),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() => _nextStepDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.lead != null;
    final bizData = ref.watch(businessProvider).asData?.value;
    final infrastructures = bizData?.infrastructures ?? [];
    final offers = bizData?.offers ?? [];

    // Extrair nichos dos mercados mapeados
    final availableNiches = <String>{};
    for (final m in widget.markets) {
      if (_selectedMarketId != null && _selectedMarketId!.isNotEmpty && '${m['id']}' != _selectedMarketId) {
        continue;
      }
      final details = m['details'] is Map ? (m['details'] as Map) : {};
      final struct = MarketStructuredData.fromDetails(details);
      for (final n in struct.niches) {
        if (n.name.trim().isNotEmpty) {
          availableNiches.add(n.name.trim());
        }
      }
    }
    // Se a busca filtrada estiver vazia, carrega todos os nichos de todos os mercados
    if (availableNiches.isEmpty) {
      for (final m in widget.markets) {
        final details = m['details'] is Map ? (m['details'] as Map) : {};
        final struct = MarketStructuredData.fromDetails(details);
        for (final n in struct.niches) {
          if (n.name.trim().isNotEmpty) {
            availableNiches.add(n.name.trim());
          }
        }
      }
    }

    // Oferta selecionada e seus planos
    final selectedOffer = offers.cast<BizOffer?>().firstWhere(
      (o) => o?.id == _selectedOfferId,
      orElse: () => null,
    );
    final offerPlans = selectedOffer?.plans ?? [];

    return Dialog(
      backgroundColor: const Color(0xFF13151D),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Colors.white12),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: kBizCyan.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.person_pin_circle_rounded, color: kBizCyan, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEdit ? 'Editar Lead' : 'Novo Lead do Negócio',
                            style: alnText(17, weight: FontWeight.w800),
                          ),
                          Text(
                            'Cadastre a empresa para diagnóstico de processos, conexões e plano indicado',
                            style: alnText(12, color: kAlnTextSec),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white60),
                      onPressed: _busy ? null : () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.35)),
                    ),
                    child: Text(_error!, style: alnText(12, color: const Color(0xFFFCA5A5))),
                  ),
                  const SizedBox(height: 16),
                ],

                // ── 1. DADOS DE CONTATO E STATUS ──
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nome da Empresa / Lead *',
                    hintText: 'Ex.: Centro de Treinamento Iron Fight',
                    prefixIcon: Icon(Icons.business_rounded, size: 18),
                  ),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Informe o nome da empresa' : null,
                ),
                const SizedBox(height: 14),

                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _contactNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Nome do Decisor / Contato',
                          hintText: 'Ex.: Rodrigo Santos',
                          prefixIcon: Icon(Icons.person_outline, size: 18),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _contactPhoneCtrl,
                        decoration: const InputDecoration(
                          labelText: 'WhatsApp / Telefone',
                          hintText: 'Ex.: (11) 98765-4321',
                          prefixIcon: Icon(Icons.phone_outlined, size: 18),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _selectedStatus,
                        decoration: const InputDecoration(
                          labelText: 'Etapa / Status',
                          prefixIcon: Icon(Icons.flag_outlined, size: 18),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'novo', child: Text('01 · Novo Contato', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem(value: 'diagnostico', child: Text('02 · Em Diagnóstico', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem(value: 'proposta', child: Text('03 · Proposta Enviada', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem(value: 'ganho', child: Text('04 · Contrato Ganho', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem(value: 'perdido', child: Text('05 · Perdido / Frio', overflow: TextOverflow.ellipsis)),
                        ],
                        onChanged: (v) => setState(() => _selectedStatus = v ?? 'novo'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        isExpanded: true,
                        initialValue: _selectedMarketId,
                        decoration: const InputDecoration(
                          labelText: 'Mercado de Atuação',
                          prefixIcon: Icon(Icons.public, size: 18),
                        ),
                        items: [
                          const DropdownMenuItem(value: null, child: Text('Sem mercado específico')),
                          for (final m in widget.markets)
                            DropdownMenuItem(
                              value: '${m['id']}',
                              child: Text('${m['name']}', overflow: TextOverflow.ellipsis),
                            ),
                        ],
                        onChanged: (v) => setState(() => _selectedMarketId = v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // ── 2. CONEXÕES ESTRATÉGICAS (NICHO, INFRA, OFERTA E PLANO) ──
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F1117),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF818CF8).withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.hub_rounded, color: Color(0xFF818CF8), size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'CONEXÕES ESTRATÉGICAS DO LEAD',
                            style: alnText(12, weight: FontWeight.w800, color: const Color(0xFF818CF8)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Conecte o nicho mapeado, a infraestrutura alvo, a oferta e o plano comercial indicado',
                        style: alnText(11, color: kAlnTextSec),
                      ),
                      const SizedBox(height: 14),

                      // Nicho Específico com Sugestões Mapeadas
                      TextFormField(
                        controller: _nicheCtrl,
                        decoration: InputDecoration(
                          labelText: 'Nicho Específico Mapeado',
                          hintText: 'Ex.: Consultórios Odontológicos Especializados',
                          prefixIcon: const Icon(Icons.track_changes_rounded, size: 18, color: Color(0xFF818CF8)),
                          suffixIcon: _nicheCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 16),
                                  onPressed: () => setState(() => _nicheCtrl.clear()),
                                )
                              : null,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      if (availableNiches.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Nichos mapeados nos mercados (clique para preencher):',
                          style: alnText(10.5, color: kAlnTextSec),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final n in availableNiches)
                              ActionChip(
                                label: Text(n, style: alnText(10.5, weight: FontWeight.w600)),
                                backgroundColor: _nicheCtrl.text == n
                                    ? const Color(0xFF818CF8).withValues(alpha: 0.25)
                                    : Colors.white.withValues(alpha: 0.05),
                                side: BorderSide(
                                  color: _nicheCtrl.text == n
                                      ? const Color(0xFF818CF8)
                                      : Colors.white12,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _nicheCtrl.text = n;
                                  });
                                },
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),

                      // Infraestrutura Alvo
                      DropdownButtonFormField<String?>(
                        isExpanded: true,
                        initialValue: _selectedInfraId,
                        decoration: const InputDecoration(
                          labelText: 'Infraestrutura Alvo',
                          prefixIcon: Icon(Icons.dns_rounded, size: 18, color: kBizCyan),
                        ),
                        items: [
                          const DropdownMenuItem(value: null, child: Text('Nenhuma infraestrutura conectada', overflow: TextOverflow.ellipsis)),
                          for (final infra in infrastructures)
                            DropdownMenuItem(
                              value: infra.id,
                              child: Text(
                                '${infra.name} (${infra.status.toUpperCase()})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) => setState(() => _selectedInfraId = v),
                      ),
                      const SizedBox(height: 14),

                      // Oferta e Plano Indicado
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String?>(
                              isExpanded: true,
                              initialValue: _selectedOfferId,
                              decoration: const InputDecoration(
                                labelText: 'Oferta Conectada',
                                prefixIcon: Icon(Icons.local_offer_outlined, size: 18, color: Color(0xFFFBBF24)),
                              ),
                              items: [
                                const DropdownMenuItem(value: null, child: Text('Sem oferta conectada', overflow: TextOverflow.ellipsis)),
                                for (final off in offers)
                                  DropdownMenuItem(
                                    value: off.id,
                                    child: Text(off.name, overflow: TextOverflow.ellipsis),
                                  ),
                              ],
                              onChanged: (v) {
                                setState(() {
                                  _selectedOfferId = v;
                                  // Se trocou de oferta e a nova tiver planos, podemos sugerir o primeiro
                                  final newOffer = offers.cast<BizOffer?>().firstWhere(
                                    (o) => o?.id == v,
                                    orElse: () => null,
                                  );
                                  if (newOffer != null && newOffer.plans.isNotEmpty && _indicatedPlanCtrl.text.isEmpty) {
                                    _indicatedPlanCtrl.text = '${newOffer.plans.first['name'] ?? ''}';
                                  }
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _indicatedPlanCtrl,
                              decoration: InputDecoration(
                                labelText: 'Plano Indicado',
                                hintText: 'Ex.: Plano Pro / Enterprise',
                                prefixIcon: const Icon(Icons.sell_outlined, size: 18, color: Color(0xFFFBBF24)),
                                suffixIcon: offerPlans.isNotEmpty
                                    ? PopupMenuButton<String>(
                                        icon: const Icon(Icons.arrow_drop_down, size: 20),
                                        tooltip: 'Planos da oferta',
                                        onSelected: (p) => setState(() => _indicatedPlanCtrl.text = p),
                                        itemBuilder: (_) => [
                                          for (final p in offerPlans)
                                            PopupMenuItem(
                                              value: '${p['name'] ?? ''}',
                                              child: Text('${p['name'] ?? ''} - R\$ ${p['price'] ?? 0}'),
                                            ),
                                        ],
                                      )
                                    : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // ── 3. PRÓXIMO PASSO + DATA ──
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F1117),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.next_plan_rounded, color: Color(0xFF38BDF8), size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'PRÓXIMO PASSO & DATA',
                            style: alnText(12, weight: FontWeight.w800, color: const Color(0xFF38BDF8)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Qual é a próxima ação prática acordada com este lead e até quando deve acontecer?',
                        style: alnText(11, color: kAlnTextSec),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextFormField(
                              controller: _nextStepCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Próximo Passo / Ação Imediata',
                                hintText: 'Ex.: Apresentar diagnóstico e simulação de ROI para o sócio',
                                prefixIcon: Icon(Icons.task_alt_rounded, size: 18),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: InkWell(
                              onTap: _pickNextStepDate,
                              borderRadius: BorderRadius.circular(10),
                              child: InputDecorator(
                                decoration: InputDecoration(
                                  labelText: 'Data Prevista',
                                  prefixIcon: const Icon(Icons.calendar_month_rounded, size: 18, color: Color(0xFF38BDF8)),
                                  suffixIcon: _nextStepDate != null
                                      ? IconButton(
                                          icon: const Icon(Icons.close, size: 16),
                                          onPressed: () => setState(() => _nextStepDate = null),
                                        )
                                      : null,
                                ),
                                child: Text(
                                  _nextStepDate != null
                                      ? '${_nextStepDate!.day.toString().padLeft(2, '0')}/${_nextStepDate!.month.toString().padLeft(2, '0')}/${_nextStepDate!.year}'
                                      : 'Selecionar data...',
                                  style: alnText(
                                    13,
                                    color: _nextStepDate != null ? Colors.white : Colors.white38,
                                    weight: _nextStepDate != null ? FontWeight.w700 : FontWeight.normal,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // ── 4. Os 3 Pilares Principais (Métricas Quantitativas) ──
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F1117),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: kBizCyan.withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.calculate_outlined, color: kBizCyan, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'OS 3 PILARES DO NEGÓCIO (QUANTITATIVO)',
                            style: alnText(12, weight: FontWeight.w800, color: kBizCyan),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Base para o diagnóstico e para a simulação de ganho com infraestrutura de IA',
                        style: alnText(11, color: kAlnTextSec),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _monthlyContactsCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: '1. Contatos / mês',
                                hintText: 'Ex.: 150',
                                prefixIcon: Icon(Icons.contact_mail_outlined, size: 16),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _conversionRateCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(
                                labelText: '2. Conversão (%)',
                                hintText: 'Ex.: 10',
                                suffixText: '%',
                                prefixIcon: Icon(Icons.percent, size: 16),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _averageTicketCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(
                                labelText: r'3. Ticket Médio (R$)',
                                hintText: 'Ex.: 180',
                                prefixText: r'R$ ',
                                prefixIcon: const Icon(Icons.payments_outlined, size: 16),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                TextFormField(
                  controller: _notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Notas e observações do lead',
                    hintText: 'Detalhes adicionais, dores mencionadas na conversa...',
                  ),
                ),
                const SizedBox(height: 24),

                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _busy ? null : () => Navigator.pop(context),
                      child: const Text('Cancelar'),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: _busy ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: kBizCyan,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      ),
                      icon: _busy
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                          : const Icon(Icons.check, size: 18),
                      label: Text(
                        isEdit ? 'Salvar Alterações' : 'Criar Lead',
                        style: alnText(13, weight: FontWeight.w800, color: Colors.black),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
