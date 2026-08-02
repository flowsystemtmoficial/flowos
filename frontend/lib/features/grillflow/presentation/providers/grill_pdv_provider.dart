import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/convex_client.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../data/models/mesa_model.dart';

// ─── State ───────────────────────────────────────────────────────────────────

class GrillPdvState {
  final List<MesaModel> mesas;
  final int? mesaSelecionadaId; // Usamos o tableNumber como ID

  const GrillPdvState({
    required this.mesas,
    required this.mesaSelecionadaId,
  });

  MesaModel? get mesaSelecionada =>
      mesaSelecionadaId == null
          ? null
          : mesas.firstWhere(
              (m) => m.id == mesaSelecionadaId,
              orElse: () => mesas.first,
            );

  double get faturamentoDia {
    return mesas.fold(0.0, (sum, m) => sum + m.valorAtual);
  }

  int get mesasOcupadas => mesas.where((m) => m.status != StatusMesa.livre).length;
  int get mesasFechando => mesas.where((m) => m.status == StatusMesa.fechando).length;

  GrillPdvState copyWith({
    List<MesaModel>? mesas,
    int? mesaSelecionadaId,
    bool clearSelection = false,
  }) {
    return GrillPdvState(
      mesas: mesas ?? this.mesas,
      mesaSelecionadaId: clearSelection ? null : (mesaSelecionadaId ?? this.mesaSelecionadaId),
    );
  }
}

// ─── Notifier ────────────────────────────────────────────────────────────────

class GrillPdvNotifier extends AutoDisposeAsyncNotifier<GrillPdvState> {
  Timer? _pollingTimer;
  int? _mesaSelecionadaId;

  @override
  Future<GrillPdvState> build() async {
    // Limpa o timer anterior se existir
    _pollingTimer?.cancel();

    // Começa o polling
    _pollingTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      _fetchData();
    });

    ref.onDispose(() {
      _pollingTimer?.cancel();
    });

    return await _fetchDataFromConvex();
  }

  Future<void> _fetchData() async {
    try {
      final newState = await _fetchDataFromConvex();
      // Apenas atualiza se ainda estiver montado
      state = AsyncValue.data(newState);
    } catch (e, st) {
      print('Erro ao fazer polling do Convex: $e');
      // Opcional: state = AsyncValue.error(e, st); 
      // Mas para PDV, talvez seja melhor não quebrar a tela inteira por uma falha de rede
    }
  }

  Future<GrillPdvState> _fetchDataFromConvex() async {
    final convex = ref.read(convexClientProvider);
    // TODO: Num app multi-tenant de verdade, o slug viria da organização logada
    const orgSlug = 'brasa-viva';

    final tablesResult = await convex.query('grill:getTables', {'organizationSlug': orgSlug});
    final ordersResult = await convex.query('grill:getActiveOrders', {'organizationSlug': orgSlug});

    final List<dynamic> tablesRaw = tablesResult as List<dynamic>? ?? [];
    final List<dynamic> ordersRaw = ordersResult as List<dynamic>? ?? [];

    // Agrupa os itens ativos por mesa (usando tableNumber)
    final Map<int, List<ItemComanda>> itensPorMesa = {};
    final Map<int, DateTime> horaAberturaPorMesa = {};

    for (var order in ordersRaw) {
      final tableNum = (order['tableNumber'] as num?)?.toInt();
      if (tableNum == null) continue;

      if (!itensPorMesa.containsKey(tableNum)) {
        itensPorMesa[tableNum] = [];
      }

      // Converte itens
      final itemsArray = order['items'] as List<dynamic>? ?? [];
      for (var item in itemsArray) {
        itensPorMesa[tableNum]!.add(ItemComanda(
          descricao: item['nome'],
          quantidade: (item['qtd'] as num).toInt(),
          valorUnitario: (item['preco'] as num).toDouble(),
          imageUrl: item['imageUrl'] as String?,
        ));
      }

      // Pega o createdAt do pedido mais antigo para ser a hora de abertura da mesa
      final createdAt = DateTime.fromMillisecondsSinceEpoch((order['createdAt'] as num).toInt());
      if (!horaAberturaPorMesa.containsKey(tableNum) || createdAt.isBefore(horaAberturaPorMesa[tableNum]!)) {
        horaAberturaPorMesa[tableNum] = createdAt;
      }
    }

    final List<MesaModel> mesasParsed = tablesRaw.map((t) {
      final tNum = (t['tableNumber'] as num).toInt();
      final statusStr = t['status'] as String;
      
      StatusMesa parsedStatus = StatusMesa.livre;
      if (statusStr == 'ocupada') parsedStatus = StatusMesa.ocupada;
      if (statusStr == 'fechando') parsedStatus = StatusMesa.fechando;

      return MesaModel(
        id: tNum,
        numero: tNum,
        status: parsedStatus,
        valorAtual: (t['currentTotal'] as num).toDouble(),
        itens: itensPorMesa[tNum] ?? [],
        horaAbertura: horaAberturaPorMesa[tNum],
        nomeCliente: 'Mesa $tNum', // Default simplificado
        garcom: t['waiterName'] as String?,
      );
    }).toList();

    final settings = await ref.read(settingsProvider.future);
    final tableCount = settings.tableCount;

    final Map<int, MesaModel> mesasMap = {
      for (var m in mesasParsed) m.numero: m
    };

    final List<MesaModel> mesasFinais = List.generate(tableCount, (i) {
      final numero = i + 1;
      if (mesasMap.containsKey(numero)) {
        return mesasMap[numero]!;
      }
      return MesaModel(
        id: numero,
        numero: numero,
        status: StatusMesa.livre,
        valorAtual: 0,
      );
    });

    return GrillPdvState(
      mesas: mesasFinais,
      mesaSelecionadaId: _mesaSelecionadaId,
    );
  }

  void selecionarMesa(int id) {
    if (state is AsyncData) {
      final currentState = state.value!;
      state = AsyncValue.data(currentState.copyWith(mesaSelecionadaId: id));
    }
  }

  void deselecionarMesa() {
    if (state is AsyncData) {
      final currentState = state.value!;
      state = AsyncValue.data(currentState.copyWith(clearSelection: true));
    }
  }

  Future<void> abrirMesa(int tableNumber, {String? nomeGarcom}) async {
    try {
      final convex = ref.read(convexClientProvider);
      // TODO: Usar organizationSlug real
      const orgSlug = 'brasa-viva';
      
      final args = <String, dynamic>{
        'organizationSlug': orgSlug,
        'tableNumber': tableNumber,
      };
      if (nomeGarcom != null && nomeGarcom.isNotEmpty) {
        args['waiterName'] = nomeGarcom;
      }

      await convex.mutation('grill:openTable', args);

      // Atualiza os dados imediatamente após abrir
      await _fetchData();
    } catch (e) {
      print('Erro ao abrir mesa: $e');
      rethrow;
    }
  }

  Future<void> adicionarItensMesa(int tableNumber, List<Map<String, dynamic>> items) async {
    try {
      final convex = ref.read(convexClientProvider);
      const orgSlug = 'brasa-viva';
      
      await convex.mutation('grill:placeOrder', {
        'organizationSlug': orgSlug,
        'tableId': tableNumber,
        'items': items,
      });

      await _fetchData();
    } catch (e) {
      print('Erro ao adicionar itens à mesa: $e');
      rethrow;
    }
  }

  Future<void> fecharMesa(int tableNumber) async {
    try {
      final convex = ref.read(convexClientProvider);
      const orgSlug = 'brasa-viva';
      
      await convex.mutation('grill:closeTable', {
        'organizationSlug': orgSlug,
        'tableNumber': tableNumber,
      });

      deselecionarMesa();
      await _fetchData();
    } catch (e) {
      print('Erro ao fechar mesa: $e');
      rethrow;
    }
  }
}

// ─── Providers ───────────────────────────────────────────────────────────────

final grillPdvProvider =
    AutoDisposeAsyncNotifierProvider<GrillPdvNotifier, GrillPdvState>(
  () => GrillPdvNotifier(),
);
