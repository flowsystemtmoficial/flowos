import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import 'alinhamento_theme.dart';
import 'market_editor.dart';

Future<void> linkMarketsDialog(BuildContext context, String id, String name) =>
    showDialog(
      context: context,
      builder: (_) => MarketLinksDialog(infrastructureId: id, name: name),
    );

class MarketLinksDialog extends ConsumerStatefulWidget {
  final String infrastructureId, name;
  const MarketLinksDialog({
    super.key,
    required this.infrastructureId,
    required this.name,
  });
  @override
  ConsumerState<MarketLinksDialog> createState() => _MarketLinksDialogState();
}

class _MarketLinksDialogState extends ConsumerState<MarketLinksDialog> {
  bool busy = false;
  String? error;
  Future<void> change(String id, bool linked) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref
          .read(marketRepositoryProvider)
          .link(id, widget.infrastructureId, linked);
      ref.invalidate(businessMarketsProvider);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
    backgroundColor: kAlnBackground,
    child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const FlowAppBarTitle(
          title: 'Vincular mercados',
          icon: Icons.public,
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(18),
            child: Text(
              widget.name,
              style: alnText(16, weight: FontWeight.w700),
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                error!,
                style: alnText(12, color: Colors.orangeAccent),
              ),
            ),
          Expanded(
            child: ref
                .watch(businessMarketsProvider)
                .when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(
                    child: TextButton(
                      onPressed: () => ref.invalidate(businessMarketsProvider),
                      child: const Text('Tentar novamente'),
                    ),
                  ),
                  data: (data) {
                    final linked = companyRows(data['links'])
                        .where(
                          (row) =>
                              row['infrastructure_id'] ==
                              widget.infrastructureId,
                        )
                        .map((row) => row['market_id'])
                        .toSet();
                    final markets = companyRows(data['markets'])
                        .where(
                          (row) =>
                              row['status'] == 'ativo' ||
                              linked.contains(row['id']),
                        )
                        .toList();
                    return ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      children: [
                        if (markets.isEmpty)
                          Text(
                            'Cadastre um mercado para vinculá-lo a esta infraestrutura.',
                            style: alnText(13, color: kAlnTextSec),
                          ),
                        for (final market in markets)
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: linked.contains(market['id']),
                            title: Text('${market['name']}'),
                            subtitle: Text(
                              market['status'] == 'arquivado'
                                  ? 'Arquivado · vínculo preservado'
                                  : 'Ativo',
                            ),
                            onChanged: busy
                                ? null
                                : (value) => change('${market['id']}', value!),
                          ),
                      ],
                    );
                  },
                ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: OutlinedButton.icon(
                onPressed: () => editBusinessMarket(context),
                icon: const Icon(Icons.smart_toy_outlined),
                label: const Text('Novo mercado com o Tri'),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
