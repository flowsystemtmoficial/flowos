import 'package:flutter/material.dart';

class Funcionario {
  final String id;
  final String nome;
  final String cargo;
  final bool ativo;
  final String avatarUrl;
  final Color corCargo;

  Funcionario({
    required this.id,
    required this.nome,
    required this.cargo,
    this.ativo = true,
    required this.avatarUrl,
    required this.corCargo,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nome': nome,
      'cargo': cargo,
      'ativo': ativo,
      'avatarUrl': avatarUrl,
      'corCargo': corCargo.toARGB32(),
    };
  }

  factory Funcionario.fromJson(Map<String, dynamic> json) {
    return Funcionario(
      id: json['id'] as String,
      nome: json['nome'] as String,
      cargo: json['cargo'] as String,
      ativo: json['ativo'] as bool? ?? true,
      avatarUrl: json['avatarUrl'] as String? ?? 'https://i.pravatar.cc/150',
      corCargo: Color(json['corCargo'] as int? ?? Colors.grey.value),
    );
  }
}
