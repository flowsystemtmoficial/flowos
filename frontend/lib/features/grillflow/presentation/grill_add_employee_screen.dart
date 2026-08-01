import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import 'providers/grill_employee_provider.dart';
import '../data/models/funcionario_model.dart';

import '../../../core/theme/flow_background.dart';

const _kBrasa = Color(0xFFFF4500);

class GrillAddEmployeeScreen extends ConsumerStatefulWidget {
  const GrillAddEmployeeScreen({super.key});

  @override
  ConsumerState<GrillAddEmployeeScreen> createState() => _GrillAddEmployeeScreenState();
}

class _GrillAddEmployeeScreenState extends ConsumerState<GrillAddEmployeeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nomeController = TextEditingController();
  
  String _selectedRole = 'Garçom';
  final List<String> _roles = ['Garçom', 'Churrasqueiro', 'Caixa', 'Gerente'];

  Color _getRoleColor(String role) {
    switch (role) {
      case 'Gerente':
        return Colors.purpleAccent;
      case 'Caixa':
        return Colors.blueAccent;
      case 'Churrasqueiro':
        return _kBrasa;
      case 'Garçom':
      default:
        return Colors.grey;
    }
  }

  void _saveEmployee() {
    if (_formKey.currentState!.validate()) {
      final novoFuncionario = Funcionario(
        id: const Uuid().v4(),
        nome: _nomeController.text,
        cargo: _selectedRole,
        ativo: true,
        avatarUrl: 'https://i.pravatar.cc/150?u=${DateTime.now().millisecondsSinceEpoch}',
        corCargo: _getRoleColor(_selectedRole),
      );

      ref.read(grillEmployeeProvider.notifier).adicionarFuncionario(novoFuncionario);
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${novoFuncionario.nome} cadastrado com sucesso!'), backgroundColor: Colors.green),
      );
      
      context.pop();
    }
  }

  @override
  void dispose() {
    _nomeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FlowBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Novo Funcionário', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF161B22).withOpacity(0.7),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withOpacity(0.1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.badge_outlined, size: 64, color: _kBrasa),
                    const SizedBox(height: 24),
                    _buildTextField('Nome Completo', 'Ex: João Silva', Icons.person_outline, controller: _nomeController),
                    const SizedBox(height: 20),
                    _buildDropdown(),
                    const SizedBox(height: 40),
                    _buildSaveButton(),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ));
  }

  Widget _buildTextField(String label, String hint, IconData icon, {required TextEditingController controller}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Colors.white24),
            prefixIcon: Icon(icon, color: Colors.white54),
            filled: true,
            fillColor: Colors.black26,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Por favor, insira o nome.';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Cargo', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _selectedRole,
          dropdownColor: const Color(0xFF1F2833),
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.work_outline, color: Colors.white54),
            filled: true,
            fillColor: Colors.black26,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
          items: _roles.map((role) {
            return DropdownMenuItem(
              value: role,
              child: Text(role),
            );
          }).toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() => _selectedRole = value);
            }
          },
        ),
      ],
    );
  }

  Widget _buildSaveButton() {
    return ElevatedButton(
      onPressed: _saveEmployee,
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.purpleAccent,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 8,
        shadowColor: Colors.purpleAccent.withOpacity(0.5),
      ),
      child: const Text('Cadastrar Funcionário', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
    );
  }
}
