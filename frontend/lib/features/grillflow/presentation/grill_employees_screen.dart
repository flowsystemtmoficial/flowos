import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flow_os/core/screens/screen_access_sheet.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/config/app_config.dart';
import '../data/models/funcionario_model.dart';
import 'grill_theme.dart';
import 'providers/grill_employee_provider.dart';
import 'widgets/grill_page_scaffold.dart';

class GrillEmployeesScreen extends ConsumerStatefulWidget {
  const GrillEmployeesScreen({super.key});

  @override
  ConsumerState<GrillEmployeesScreen> createState() => _GrillEmployeesScreenState();
}

class _GrillEmployeesScreenState extends ConsumerState<GrillEmployeesScreen> {
  final _searchController = TextEditingController();
  String _roleFilter = 'all';

  static const _roleLabels = {
    'all': 'Todos',
    'Garçom': 'Garçons',
    'Churrasqueiro': 'Churrasqueiros',
    'Caixa': 'Caixa',
    'Gerente': 'Gerentes',
  };

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Color get _primary => ref.watch(appConfigProvider).primaryColor;

  List<Funcionario> _filterEmployees(List<Funcionario> all) {
    final query = _searchController.text.trim().toLowerCase();
    return all.where((f) {
      final matchesRole = _roleFilter == 'all' || f.cargo == _roleFilter;
      final matchesSearch = query.isEmpty ||
          f.nome.toLowerCase().contains(query) ||
          f.cargo.toLowerCase().contains(query);
      return matchesRole && matchesSearch;
    }).toList()
      ..sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
  }

  Future<void> _refresh() async {
    await ref.read(grillEmployeeProvider.notifier).recarregar();
  }

  @override
  Widget build(BuildContext context) {
    final employeesAsync = ref.watch(grillEmployeeProvider);

    return GrillPageScaffold(
      withFlowBackground: false,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => grillPopOrHome(context),
        ),
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                ),
              ),
            ),
          ),
        ),
        title: Text(
          'Gerenciar Equipe',
          style: GoogleFonts.outfit(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          if (ref.watch(currentUserProvider)?.role == 'grill_admin')
            const ScreenAccessButton(app: 'grillflow', orgName: 'toda a equipe', color: Colors.white),
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: Colors.white, size: 24),
            tooltip: 'Novo funcionário',
            onPressed: () async {
              await context.push('/grillflow/equipe/novo');
              await _refresh();
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: _buildSearchField()),
                  const SizedBox(width: 10),
                  _buildRoleFilterButton(),
                ],
              ),
              employeesAsync.when(
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
                data: (employees) {
                  final filtered = _filterEmployees(employees);
                  return Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${filtered.length} funcionário${filtered.length != 1 ? 's' : ''}',
                        style: const TextStyle(color: Colors.white24, fontSize: 12),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 6),
              Expanded(
                child: employeesAsync.when(
                  loading: () => Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 48,
                          height: 48,
                          child: CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation<Color>(_primary),
                            strokeWidth: 3,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Carregando equipe...',
                          style: TextStyle(color: Colors.white54, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                  error: (err, _) => RefreshIndicator(
                    onRefresh: _refresh,
                    color: _primary,
                    backgroundColor: const Color(0xFF09090B),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(height: MediaQuery.of(context).size.height * 0.2),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.all(20),
                            margin: const EdgeInsets.symmetric(horizontal: 20),
                            decoration: BoxDecoration(
                              color: const Color(0xFF09090B),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: const Color(0xFF1F2937)),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
                                const SizedBox(height: 12),
                                Text(
                                  err.toString(),
                                  style: const TextStyle(color: Colors.white70),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  data: (employees) {
                    final filtered = _filterEmployees(employees);
                    return RefreshIndicator(
                      onRefresh: _refresh,
                      color: _primary,
                      backgroundColor: const Color(0xFF09090B),
                      child: filtered.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                SizedBox(height: MediaQuery.of(context).size.height * 0.25),
                                const Center(
                                  child: Column(
                                    children: [
                                      Icon(Icons.person_search_rounded, color: Colors.white12, size: 56),
                                      SizedBox(height: 12),
                                      Text(
                                        'Nenhum funcionário encontrado',
                                        style: TextStyle(color: Colors.white38),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          : ListView.builder(
                              physics: const AlwaysScrollableScrollPhysics(),
                              itemCount: filtered.length,
                              itemBuilder: (context, index) => _buildListCard(filtered[index]),
                            ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchField() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.02),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(color: Colors.white, fontSize: 15),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search, color: Colors.white54, size: 20),
              hintText: 'Buscar funcionários...',
              hintStyle: const TextStyle(color: Colors.white30),
              filled: true,
              fillColor: Colors.transparent,
              contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
              enabledBorder: InputBorder.none,
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: _primary, width: 1.5),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRoleFilterButton() {
    final selected = _roleFilter;
    final label = _roleLabels[selected] ?? 'Todos';

    return PopupMenuButton<String>(
      tooltip: 'Filtrar por função',
      offset: const Offset(0, 48),
      color: const Color(0xFF161616),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      onSelected: (value) => setState(() => _roleFilter = value),
      itemBuilder: (context) => [
        _roleFilterItem('all', 'Todos', Icons.groups_rounded),
        _roleFilterItem('Garçom', 'Garçons', Icons.room_service_outlined),
        _roleFilterItem('Churrasqueiro', 'Churrasqueiros', Icons.local_fire_department_outlined),
        _roleFilterItem('Caixa', 'Caixa', Icons.point_of_sale_outlined),
        _roleFilterItem('Gerente', 'Gerentes', Icons.admin_panel_settings_outlined),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected == 'all'
              ? Colors.white.withValues(alpha: 0.04)
              : _primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected == 'all'
                ? Colors.white.withValues(alpha: 0.08)
                : _primary.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.filter_list_rounded,
              color: selected == 'all' ? Colors.white54 : _primary,
              size: 18,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: selected == 'all' ? Colors.white54 : _primary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _roleFilterItem(String value, String label, IconData icon) {
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, color: Colors.white54, size: 18),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(color: Colors.white)),
        ],
      ),
    );
  }

  Widget _buildListCard(Funcionario employee) {
    final statusColor = employee.ativo ? Colors.greenAccent : Colors.redAccent;
    final statusText = employee.ativo ? 'ATIVO' : 'INATIVO';
    final roleColor = employee.corCargo.a > 0 ? employee.corCargo : _primary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: const Color(0xFF09090B),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () async {
            await context.pushNamed('grill_detalhe_funcionario', extra: employee);
            await _refresh();
          },
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFF1F2937)),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: roleColor.withValues(alpha: 0.25), blurRadius: 8),
                  ],
                ),
                child: CircleAvatar(
                  backgroundColor: roleColor.withValues(alpha: 0.15),
                  child: employee.avatarUrl.isNotEmpty
                      ? ClipOval(
                          child: Image.network(
                            employee.avatarUrl,
                            width: double.infinity,
                            height: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Icon(Icons.person, color: roleColor),
                          ),
                        )
                      : Icon(Icons.person, color: roleColor),
                ),
              ),
              title: Text(
                employee.nome,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  employee.cargo.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white38,
                    fontSize: 11,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
