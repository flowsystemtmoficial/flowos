import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/funcionario_model.dart';

class GrillEmployeeNotifier extends Notifier<List<Funcionario>> {
  @override
  List<Funcionario> build() {
    // Retornando os dados mockados que antes estavam na UI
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

  void adicionarFuncionario(Funcionario funcionario) {
    state = [...state, funcionario];
  }

  void removerFuncionario(String id) {
    state = state.where((f) => f.id != id).toList();
  }

  void alternarStatus(String id) {
    state = state.map((f) {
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
  }
}

final grillEmployeeProvider = NotifierProvider<GrillEmployeeNotifier, List<Funcionario>>(() {
  return GrillEmployeeNotifier();
});
