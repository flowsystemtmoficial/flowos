import 'package:flutter/material.dart';
import '../data/leads_constants.dart';

class LeadsListView extends StatelessWidget {
  final List<Map<String, dynamic>> leads;
  final bool isLoading;
  final String? errorMsg;
  final ValueChanged<Map<String, dynamic>> onTapLead;

  const LeadsListView({
    super.key,
    required this.leads,
    required this.isLoading,
    this.errorMsg,
    required this.onTapLead,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (errorMsg != null) {
      return Center(
        child: Text(errorMsg!, style: const TextStyle(color: Colors.redAccent)),
      );
    }

    if (leads.isEmpty) {
      return const Center(
        child: Text(
          'Nenhum lead encontrado.\nToque na lupa no topo para buscar empresas no Google Maps.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white54),
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: leads.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final lead = leads[index];
        final status = lead['status']?.toString() ?? 'novo';
        final statusColor = LeadsConstants.statusColors[status] ?? Colors.white54;

        return InkWell(
          onTap: () => onTapLead(lead),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF0e0f14).withOpacity(0.4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lead['name']?.toString() ?? 'Sem nome',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (lead['city'] != null || lead['address'] != null)
                        Text(
                          lead['city']?.toString() ?? lead['address']?.toString() ?? '',
                          style: const TextStyle(color: Colors.white54, fontSize: 12),
                        ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          _badge(
                            LeadsConstants.statusLabels[status] ?? status,
                            statusColor,
                          ),
                          _badge(
                            LeadsConstants.productName(lead['productId']?.toString()),
                            LeadsConstants.productColor(lead['productId']?.toString()),
                          ),
                          if (lead['phone'] != null)
                            _badge(lead['phone'].toString(), Colors.white38),
                        ],
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white38),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }
}
