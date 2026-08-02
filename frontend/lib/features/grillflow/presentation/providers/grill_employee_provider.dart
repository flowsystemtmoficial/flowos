import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/models/funcionario_model.dart';

class GrillEmployeeNotifier extends AsyncNotifier<List<Funcionario>> {
  static const _prefsKey = 'grill_employees';

  @override
  Future<List<Funcionario>> build() async {
    final prefs = await SharedPreferences.getInstance();
    final String? data = prefs.getString(_prefsKey);
    
    if (data != null && data.isNotEmpty) {
      try {
        final List<dynamic> decoded = jsonDecode(data);
        return decoded.map((e) => Funcionario.fromJson(e as Map<String, dynamic>)).toList();
      } catch (e) {
        debugPrint('Erro ao ler funcionários: $e');
      }
    }

    // Retorna os dados mockados como default se não houver salvos
    return [
      Funcionario(
        id: '1',
        nome: 'João Silva',
        cargo: 'Gerente',
        ativo: true,
        avatarUrl: 'https://i.pravatar.cc/150?img=11',
        corCargo: Colors.purpleAccent,
      ),
      Funcionario(
        id: '2',
        nome: 'Maria Fernanda',
        cargo: 'Caixa',
        ativo: true,
        avatarUrl: 'https://i.pravatar.cc/150?img=5',
        corCargo: Colors.blueAccent,
      ),
      Funcionario(
        id: '3',
        nome: 'Carlos Mendes',
        cargo: 'Churrasqueiro',
        ativo: true,
        avatarUrl: 'https://i.pravatar.cc/150?img=13',
        corCargo: const Color(0xFFFF4500), // _kBrasa
      ),
      Funcionario(
        id: '4',
        nome: 'Ana Paula',
        cargo: 'Garçom',
        ativo: false,
        avatarUrl: 'https://i.pravatar.cc/150?img=9',
        corCargo: Colors.grey,
      ),
    ];
  }

  Future<void> _saveToPrefs(List<Funcionario> lista) async {
    final prefs = await SharedPreferences.getInstance();
    final String encoded = jsonEncode(lista.map((f) => f.toJson()).toList());
    await prefs.setString(_prefsKey, encoded);
  }

  Future<void> adicionarFuncionario(Funcionario funcionario) async {
    if (state is AsyncData) {
      final currentState = state.value!;
      final newState = [...currentState, funcionario];
      state = AsyncValue.data(newState);
      await _saveToPrefs(newState);
    }
  }

  Future<void> removerFuncionario(String id) async {
    if (state is AsyncData) {
      final currentState = state.value!;
      final newState = currentState.where((f) => f.id != id).toList();
      state = AsyncValue.data(newState);
      await _saveToPrefs(newState);
    }
  }

  Future<void> alternarStatus(String id) async {
    if (state is AsyncData) {
      final currentState = state.value!;
      final newState = currentState.map((f) {
        if (f.id == id) {
          return Funcionario(
            id: f.id,
            nome: f.nome,
            cargo: f.cargo,
            ativo: !f.ativo,
            avatarUrl: f.avatarUrl,
            corCargo: f.corCargo,
          );
        }
        return f;
      }).toList();
      state = AsyncValue.data(newState);
      await _saveToPrefs(newState);
    }
  }
}

final grillEmployeeProvider = AsyncNotifierProvider<GrillEmployeeNotifier, List<Funcionario>>(() {
  return GrillEmployeeNotifier();
});
