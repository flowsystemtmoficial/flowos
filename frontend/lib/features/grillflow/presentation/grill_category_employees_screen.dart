import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/flow_background.dart';
import 'providers/grill_employee_provider.dart';

class GrillCategoryEmployeesScreen extends ConsumerWidget {
  final String role;
  
  const GrillCategoryEmployeesScreen({
    super.key,
    required this.role,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todosFuncionariosAsync = ref.watch(grillEmployeeProvider);

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(
            role == 'Todos' ? 'Toda a Equipe' : role,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => context.pop(),
          ),
        ),
        body: todosFuncionariosAsync.when(
          loading: () => const Center(child: CircularProgressIndicator(color: Colors.purpleAccent)),
          error: (err, stack) => Center(child: Text('Erro: $err', style: const TextStyle(color: Colors.redAccent))),
          data: (todosFuncionarios) {
            final funcionarios = role == 'Todos' 
                ? todosFuncionarios 
                : todosFuncionarios.where((f) => f.cargo == role).toList();

            if (funcionarios.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.people_outline, size: 64, color: Colors.white24),
                    const SizedBox(height: 16),
                    Text(
                      'Nenhum funcionário encontrado${role == 'Todos' ? '.' : ' para esta função.'}',
                      style: const TextStyle(color: Colors.white54, fontSize: 16),
                    ),
                  ],
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              itemCount: funcionarios.length,
              itemBuilder: (context, index) {
                final func = funcionarios[index];
                return _buildEmployeeCard(
                  name: func.nome,
                  role: func.cargo,
                  isActive: func.ativo,
                  avatarUrl: func.avatarUrl,
                  color: func.corCargo,
                  onToggleStatus: () {
                    ref.read(grillEmployeeProvider.notifier).alternarStatus(func.id);
                  },
                  onEdit: () {
                    context.pushNamed('grill_editar_funcionario', extra: func);
                  },
                  onDelete: () {
                    ref.read(grillEmployeeProvider.notifier).removerFuncionario(func.id);
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildEmployeeCard({
    required String name,
    required String role,
    required bool isActive,
    required String avatarUrl,
    required Color color,
    required VoidCallback onToggleStatus,
    required VoidCallback onEdit,
    required VoidCallback onDelete,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF161B22).withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
            ),
            child: Row(
              children: [
                ClipOval(
                  child: Image.network(
                    avatarUrl,
                    width: 56,
                    height: 56,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      width: 56,
                      height: 56,
                      color: Colors.white10,
                      child: const Icon(Icons.person, color: Colors.white54),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: color.withValues(alpha: 0.3)),
                            ),
                            child: Text(
                              role,
                              style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: onToggleStatus,
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: isActive ? Colors.greenAccent : Colors.redAccent,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isActive ? 'Ativo' : 'Inativo',
                                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, color: Colors.white70),
                      onPressed: onEdit,
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.white38),
                      onPressed: onDelete,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
