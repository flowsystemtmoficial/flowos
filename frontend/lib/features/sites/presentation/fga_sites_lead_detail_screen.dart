import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_header.dart';
import '../../leads/data/leads_constants.dart';

const Color _accent = Color(0xFF10B981);

const _statusOptions = <String, String>{
  'enviado': 'Enviado',
  'respondeu': 'Respondeu',
  'sem_resposta': 'Sem resposta',
  'convertido': 'Convertido',
  'recusado': 'Recusado',
};

/// Tela de detalhes de um lead que aparece no histórico de abordagens do FGA Sites.
class FgaSitesLeadDetailScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> entry;

  const FgaSitesLeadDetailScreen({super.key, required this.entry});

  @override
  ConsumerState<FgaSitesLeadDetailScreen> createState() => _FgaSitesLeadDetailScreenState();
}

class _FgaSitesLeadDetailScreenState extends ConsumerState<FgaSitesLeadDetailScreen> {
  late String _status;
  late DateTime _abordagemDate;
  bool _saving = false;

  Map<String, dynamic> get entry => widget.entry;

  @override
  void initState() {
    super.initState();
    final rawStatus = entry['status']?.toString().trim();
    _status = _statusOptions.containsKey(rawStatus) ? rawStatus! : 'enviado';
    _abordagemDate = _parseDate(entry['abordagemDate']) ?? _createdAt ?? DateTime.now();
  }

  DateTime? _parseDate(dynamic raw) {
    if (raw == null) return null;
    return DateTime.tryParse(raw.toString());
  }

  DateTime? get _createdAt => _parseDate(entry['createdAt'])?.toLocal();

  String? _field(String key) {
    final value = entry[key]?.toString().trim();
    return (value == null || value.isEmpty) ? null : value;
  }

  bool get _dirty {
    final originalStatus = entry['status']?.toString().trim();
    final originalDate = _parseDate(entry['abordagemDate']);
    final sameStatus = (_statusOptions.containsKey(originalStatus) ? originalStatus : 'enviado') == _status;
    final sameDate = originalDate != null &&
        originalDate.year == _abordagemDate.year &&
        originalDate.month == _abordagemDate.month &&
        originalDate.day == _abordagemDate.day;
    return !(sameStatus && sameDate);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _abordagemDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(colorScheme: const ColorScheme.dark(primary: _accent)),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _abordagemDate = picked);
  }

  Future<void> _save() async {
    final id = entry['_id']?.toString() ?? entry['id']?.toString();
    if (id == null || id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível identificar esta abordagem.'), backgroundColor: Colors.redAccent),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.mutation('gt_sites:updateAbordagem', {
        'id': id,
        'status': _status,
        'abordagemDate': DateFormat('yyyy-MM-dd').format(_abordagemDate),
      });
      if (result is Map) {
        entry
          ..['status'] = result['status']
          ..['abordagemDate'] = result['abordagemDate'];
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Abordagem atualizada'), backgroundColor: _accent),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Falha ao salvar: $e'), backgroundColor: Colors.redAccent),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _copyPhone(String phone) async {
    await Clipboard.setData(ClipboardData(text: phone));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Telefone copiado'), backgroundColor: _accent),
    );
  }

  Future<void> _openWhatsApp(String phone) async {
    final url = LeadsConstants.whatsAppUrl(phone);
    if (url.isEmpty) return;
    final uri = Uri.parse(url);
    final ok = await canLaunchUrl(uri);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir o WhatsApp.'), backgroundColor: Colors.redAccent),
      );
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Widget _infoRow(String label, String? value) {
    if (value == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(color: _accent, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5),
          ),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 15)),
        ],
      ),
    );
  }

  Widget _statusChip(String value, String label) {
    final selected = _status == value;
    return GestureDetector(
      onTap: () => setState(() => _status = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? _accent.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? _accent : Colors.white12),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? _accent : Colors.white70,
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final empresa = _field('empresa') ?? 'Sem nome';
    final nicho = _field('nicho');
    final cidade = _field('cidade');
    final objetivo = _field('objetivo');
    final phone = _field('phone');
    final createdAt = _createdAt;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: 'DETALHES DO LEAD',
          icon: Icons.person_search_outlined,
          automaticallyImplyLeading: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => context.pop(),
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF0B0C10),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _accent.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.storefront_outlined, color: _accent),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            empresa,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _infoRow('Nicho', nicho),
                    _infoRow('Cidade', cidade),
                    _infoRow('Telefone / WhatsApp', phone),
                    _infoRow('Objetivo', objetivo),
                    if (createdAt != null)
                      _infoRow('Abordagem gerada em', DateFormat('dd/MM/yyyy HH:mm').format(createdAt)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF0B0C10),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'STATUS DA ABORDAGEM',
                      style: TextStyle(color: _accent, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _statusOptions.entries
                          .map((opt) => _statusChip(opt.key, opt.value))
                          .toList(),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'DIA DA ABORDAGEM',
                      style: TextStyle(color: _accent, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                    ),
                    const SizedBox(height: 10),
                    InkWell(
                      onTap: _pickDate,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_today_outlined, color: Colors.white70, size: 18),
                            const SizedBox(width: 10),
                            Text(
                              DateFormat('dd/MM/yyyy').format(_abordagemDate),
                              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                            ),
                            const Spacer(),
                            const Text('Alterar', style: TextStyle(color: _accent, fontSize: 12.5)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _accent,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          disabledBackgroundColor: _accent.withValues(alpha: 0.4),
                        ),
                        onPressed: (_saving || !_dirty) ? null : _save,
                        icon: _saving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                              )
                            : const Icon(Icons.save_outlined),
                        label: const Text('Salvar', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ),
              if (phone != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _accent,
                          side: const BorderSide(color: _accent),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () => _copyPhone(phone),
                        icon: const Icon(Icons.content_copy),
                        label: const Text('Copiar'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _accent,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () => _openWhatsApp(phone),
                        icon: const Icon(Icons.forum_outlined),
                        label: const Text('WhatsApp'),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side: const BorderSide(color: Colors.white24),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () async {
                  await context.push(
                    '/admin/sites/abordagem',
                    extra: {
                      'name': entry['empresa'],
                      'niche': entry['nicho'],
                      'city': entry['cidade'],
                      'objective': entry['objetivo'],
                      'whatsapp': entry['phone'],
                    },
                  );
                },
                icon: const Icon(Icons.auto_awesome_outlined),
                label: const Text('Gerar nova abordagem'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
