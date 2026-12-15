import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/leads_constants.dart';

class LeadDetailSheet extends StatefulWidget {
  final Map<String, dynamic> lead;
  final Future<void> Function(Map<String, dynamic> updates) onSave;
  final Future<void> Function() onDelete;

  /// Quando informado, mostra "Converter em cliente" (ex.: ImobGrowth cria o cliente com teste grátis).
  final Future<void> Function()? onConvert;

  const LeadDetailSheet({
    super.key,
    required this.lead,
    required this.onSave,
    required this.onDelete,
    this.onConvert,
  });

  static Future<void> show(
    BuildContext context, {
    required Map<String, dynamic> lead,
    required Future<void> Function(Map<String, dynamic> updates) onSave,
    required Future<void> Function() onDelete,
    Future<void> Function()? onConvert,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1F2833),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => LeadDetailSheet(lead: lead, onSave: onSave, onDelete: onDelete, onConvert: onConvert),
    );
  }

  @override
  State<LeadDetailSheet> createState() => _LeadDetailSheetState();
}

class _LeadDetailSheetState extends State<LeadDetailSheet> {
  late String _status;
  late String _niche;
  late TextEditingController _notesController;
  late TextEditingController _nicheController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _status = widget.lead['status']?.toString() ?? 'novo';
    _niche = widget.lead['niche']?.toString() ?? '';
    _notesController = TextEditingController(text: widget.lead['notes']?.toString() ?? '');
    _nicheController = TextEditingController(text: _niche);
  }

  @override
  void dispose() {
    _notesController.dispose();
    _nicheController.dispose();
    super.dispose();
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      await widget.onSave({
        'status': _status,
        'niche': _nicheController.text.trim(),
        'notes': _notesController.text.trim(),
      });
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lead = widget.lead;
    final whatsapp = lead['whatsapp']?.toString();
    final mapsUrl = lead['googleMapsUrl']?.toString();
    final website = lead['website']?.toString();

    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              lead['name']?.toString() ?? 'Lead',
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (lead['address'] != null)
              Text(lead['address'].toString(), style: const TextStyle(color: Colors.white54)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (whatsapp != null && whatsapp.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () => _launchUrl(LeadsConstants.whatsAppUrl(whatsapp)),
                    icon: const Icon(Icons.chat, color: Color(0xFF25D366)),
                    label: const Text('WhatsApp'),
                  ),
                if (mapsUrl != null && mapsUrl.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () => _launchUrl(mapsUrl),
                    icon: const Icon(Icons.map),
                    label: const Text('Maps'),
                  ),
                if (website != null && website.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () => _launchUrl(website),
                    icon: const Icon(Icons.language),
                    label: const Text('Site'),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
              value: _status,
              dropdownColor: const Color(0xFF1F2833),
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Status',
                labelStyle: TextStyle(color: Colors.white54),
                enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
              ),
              items: LeadsConstants.leadStatuses
                  .map(
                    (s) => DropdownMenuItem(
                      value: s,
                      child: Text(LeadsConstants.statusLabels[s] ?? s),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _status = v);
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: LeadsConstants.niches.map((n) {
                final selected = _nicheController.text.trim().toLowerCase() == n.toLowerCase();
                return FilterChip(
                  label: Text(n),
                  selected: selected,
                  onSelected: (_) {
                    setState(() {
                      _niche = n;
                      _nicheController.text = n;
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nicheController,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Nicho',
                labelStyle: TextStyle(color: Colors.white54),
                enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              maxLines: 4,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Notas',
                labelStyle: TextStyle(color: Colors.white54),
                enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _isSaving ? null : _save,
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Salvar'),
            ),
            if (widget.onConvert != null && widget.lead['status'] != 'cliente')
              OutlinedButton.icon(
                onPressed: () async {
                  await widget.onConvert!();
                  if (context.mounted) Navigator.pop(context);
                },
                icon: const Icon(Icons.how_to_reg_rounded),
                label: const Text('Converter em cliente'),
              ),
            TextButton(
              onPressed: () async {
                await widget.onDelete();
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Excluir lead', style: TextStyle(color: Colors.redAccent)),
            ),
          ],
        ),
      ),
    );
  }
}
