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
}
