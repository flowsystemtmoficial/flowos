import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/funcionario_model.dart';
import '../../../../core/network/convex_client.dart';
import '../../../../core/utils/url_helper.dart';
import '../../core/offline/grill_connectivity_service.dart';
import '../../core/offline/grill_offline_providers.dart';
import '../../core/offline/grill_sync_engine.dart';
import 'grill_pdv_provider.dart';

class GrillEmployeeNotifier extends AsyncNotifier<List<Funcionario>> {
  @override
  Future<List<Funcionario>> build() async {
    ref.watch(grillOfflineOrgBootstrapProvider);
    return _fetchEmployees();
  }

  Future<List<Funcionario>> _fetchEmployees() async {
    try {
      final orgSlug = await ref.read(grillOrgSlugProvider.future);
      if (orgSlug == null) return [];

      final db = await ref.read(grillLocalDatabaseProvider.future);
      final isOnline = ref.read(grillIsOnlineProvider).maybeWhen(data: (v) => v, orElse: () => true);

      List<dynamic> raw;
      if (!isOnline) {
        raw = (await db.getCache(orgSlug, 'employees') as List<dynamic>?) ?? [];
      } else {
        try {
          final convex = ref.read(convexClientProvider);
          final result = await convex.query('grill:getEmployees', <String, dynamic>{});
          raw = result as List<dynamic>? ?? [];
          await db.setCache(orgSlug, 'employees', raw);
        } catch (_) {
          raw = (await db.getCache(orgSlug, 'employees') as List<dynamic>?) ?? [];
        }
      }

      return raw.map((e) {
        final map = e as Map<String, dynamic>;
        // Converte hex string '#FF4500' para Color
        Color corCargo = Colors.grey;
        final hexStr = map['corCargo'] as String?;
        if (hexStr != null && hexStr.startsWith('#')) {
          try {
            corCargo = Color(int.parse('FF${hexStr.substring(1)}', radix: 16));
          } catch (_) {}
        }
        return Funcionario(
          id: map['_id'] as String? ?? '',
          nome: map['nome'] as String? ?? '',
          cargo: map['cargo'] as String? ?? '',
          ativo: map['ativo'] as bool? ?? true,
          avatarUrl: normalizeUrl(map['avatarUrl'] as String? ?? 'https://i.pravatar.cc/150'),
          corCargo: corCargo,
        );
      }).toList();
    } catch (e) {
      return [];
    }
  }

  Future<void> recarregar() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _fetchEmployees());
  }

  Future<void> adicionarFuncionario(Funcionario funcionario) async {
    try {
      final convex = ref.read(convexClientProvider);
      // Converte Color para hex string '#RRGGBB'
      final corHex = '#${funcionario.corCargo.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
      await convex.mutation('grill:createEmployee', {
        'nome': funcionario.nome,
        'cargo': funcionario.cargo,
        'avatarUrl': funcionario.avatarUrl,
        'corCargo': corHex,
      });
      await recarregar();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> editarFuncionario(Funcionario funcionario) async {
    try {
      final convex = ref.read(convexClientProvider);
      final corHex = '#${funcionario.corCargo.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
      await convex.mutation('grill:editEmployee', {
        'id': funcionario.id,
        'nome': funcionario.nome,
        'cargo': funcionario.cargo,
        'avatarUrl': funcionario.avatarUrl,
        'corCargo': corHex,
      });
      await recarregar();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> removerFuncionario(String id) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('grill:removeEmployee', {'id': id});
      await recarregar();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> alternarStatus(String id) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('grill:toggleEmployeeStatus', {'id': id});
      await recarregar();
    } catch (e) {
      rethrow;
    }
  }
}

final grillEmployeeProvider = AsyncNotifierProvider<GrillEmployeeNotifier, List<Funcionario>>(() {
  return GrillEmployeeNotifier();
});
