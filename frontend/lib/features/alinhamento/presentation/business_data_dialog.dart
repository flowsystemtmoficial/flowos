import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/business.dart';
import 'business_data_contents.dart';
import 'business_data_memory.dart';
import 'business_widgets.dart' show confirmarBiz;

class BusinessDataDialog extends ConsumerStatefulWidget {
  final String infrastructureId, name;
  const BusinessDataDialog({
    super.key,
    required this.infrastructureId,
    required this.name,
  });
  @override
  ConsumerState<BusinessDataDialog> createState() => _BusinessDataDialogState();
}

class _BusinessDataDialogState extends ConsumerState<BusinessDataDialog> {
  Map<String, dynamic> data = {};
  List<dynamic> records = [];
  String? code, error, dataset, next;
  bool busy = false, loading = false;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && ModalRoute.of(context)?.isCurrent != false) load();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<dynamic> call(
    String path,
    Map<String, dynamic> args, {
    bool mutation = false,
  }) {
    final client = ref.read(businessRepositoryProvider).client;
    final payload = {'infrastructure_id': widget.infrastructureId, ...args};
    return mutation
        ? client.mutation('alinhamento:$path', payload)
        : client.query('alinhamento:$path', payload);
  }

  Future<void> load() async {
    if (loading) return;
    loading = true;
    try {
      final result = await call('getInfrastructureData', {});
      if (mounted) {
        final before = data['connection'] as Map?;
        final after = (result as Map)['connection'] as Map?;
        final changed = [
          'id',
          'authorized',
          'lastSyncAt',
          'syncing',
          'lastError',
        ].any((key) => before?[key] != after?[key]);
        setState(() {
          data = Map<String, dynamic>.from(result);
          if (data['connection'] == null ||
              (data['connection'] as Map)['authorized'] == false) {
            records = [];
            dataset = null;
            next = null;
          }
          error = null;
        });
        if (changed) ref.invalidate(businessProvider);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = '$e';
          data = {};
          records = [];
        });
      }
    } finally {
      loading = false;
    }
  }

  Future<void> run(Future<void> Function() action) async {
    setState(() => busy = true);
    try {
      await action();
      await load();
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> page({String? after}) async {
    final result = await call('listInfrastructureRecords', {
      'dataset': dataset,
      'after': after,
    });
    if (mounted) {
      setState(() {
        records = result['records'] as List;
        next = result['next'] as String?;
      });
    }
  }

  Future<void> disconnect() async {
    final confirmed = await confirmarBiz(
      context,
      'Desconectar e excluir a cópia dos dados desta infraestrutura? Os registros originais continuam no FitFlow.',
    );
    if (confirmed != true) return;
    await run(() async {
      await call('disconnectInfrastructureData', {}, mutation: true);
      if (mounted) {
        setState(() {
          records = [];
          dataset = null;
          code = null;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final connection = data['connection'] as Map?;
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              InfrastructureDataHeader(name: widget.name),
              const SizedBox(height: 12),
              if (error != null)
                Text(
                  error!,
                  style: const TextStyle(color: Colors.orangeAccent),
                ),
              if (connection == null) ...[
                const Text(
                  'Gere o código e autorize no FitFlow: Operação → Configurações → Dados e infraestrutura. Ele vale por 15 minutos.',
                ),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                          final result = await call(
                            'requestInfrastructureConnection',
                            {},
                            mutation: true,
                          );
                          if (mounted) {
                            setState(() => code = result['code'].toString());
                          }
                        }),
                  child: const Text('Conectar um CT do FitFlow'),
                ),
                if (code != null) SelectableText(code!),
              ] else ...[
                BusinessDataContents(
                  data: data,
                  records: records,
                  dataset: dataset,
                  busy: busy,
                  onSync: () => run(() async {
                    await call('syncInfrastructureData', {}, mutation: true);
                  }),
                  onDisconnect: disconnect,
                  onMemory: () => run(() async {
                    final fact = await editInfrastructureMemory(context);
                    if (fact != null) {
                      await call(
                        'saveInfrastructureMemory',
                        fact,
                        mutation: true,
                      );
                    }
                  }),
                  onNext: next == null || busy
                      ? null
                      : () => run(() => page(after: next)),
                  onDataset: (value) {
                    setState(() => dataset = value);
                    run(() => page());
                  },
                ),
              ],
              if (busy) const LinearProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }
}
