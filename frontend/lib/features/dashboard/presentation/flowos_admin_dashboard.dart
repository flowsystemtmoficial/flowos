import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/widgets/flow_header.dart';
import 'package:go_router/go_router.dart';

// --- CONSTANTS & COLORS ---
const Color scaffoldBgColor = Color(0xFF0B0C10);
const Color surfaceColor = Color(0xFF1F2833);
const Color accentColor = Color(0xFF007788); // Verde Neon/Cyber para FlowOS Admin
const Color textPrimary = Colors.white;
const Color textSecondary = Color(0xFFC5C6C7);

enum AppFilter { all, barber, grill, guardian, fitflow }

class FlowOSAdminDashboard extends ConsumerStatefulWidget {
  const FlowOSAdminDashboard({super.key});

  @override
  ConsumerState<FlowOSAdminDashboard> createState() => _FlowOSAdminDashboardState();
}

class _FlowOSAdminDashboardState extends ConsumerState<FlowOSAdminDashboard> {
  AppFilter _currentFilter = AppFilter.all;

  // Data
  List<dynamic> _organizations = []; // Usado para Barber e Grill (ou todos)
  List<dynamic> _fitOrganizations = []; // Usado para FitFlow
  List<dynamic> _gtClients = []; // Usado para Sentinela GPS
  
  bool _isLoading = true;
  String? _error;

  StreamSubscription? _orgSubscription;
  StreamSubscription? _fitSubscription;
  StreamSubscription? _gtSubscription;

  @override
  void initState() {
    super.initState();
    _setupStreams();
  }

  @override
  void dispose() {
    _orgSubscription?.cancel();
    _fitSubscription?.cancel();
    _gtSubscription?.cancel();
    super.dispose();
  }

  void _setupStreams() {
    final convex = ref.read(convexClientProvider);
    setState(() {
      _isLoading = true;
      _error = null;
    });

    _orgSubscription = convex.watchQuery('grill:listOrganizations', {}).listen(
      (result) {
        if (mounted) {
          setState(() {
            _organizations = result as List<dynamic>? ?? [];
            _checkLoadingComplete();
          });
        }
      },
      onError: (e) {
        if (mounted) {
          setState(() {
            _error = e.toString();
            _checkLoadingComplete();
          });
        }
      },
    );

    _fitSubscription = convex.watchQuery('organizations:list', {}).listen(
      (result) {
        if (mounted) {
          setState(() {
            _fitOrganizations = result as List<dynamic>? ?? [];
            _checkLoadingComplete();
          });
        }
      },
      onError: (e) {
        if (mounted) {
          setState(() {
            _error = e.toString();
            _checkLoadingComplete();
          });
        }
      },
    );

    _gtSubscription = convex.watchQuery('gt_clients:list', {}).listen(
      (result) {
        if (mounted) {
          setState(() {
            _gtClients = result as List<dynamic>;
            _checkLoadingComplete();
          });
        }
      },
      onError: (e) {
        if (mounted) {
          setState(() {
            _error = e.toString();
            _checkLoadingComplete();
          });
        }
      },
    );
  }

  void _checkLoadingComplete() {
    // Para simplificar, assumimos que quando qualquer um terminar, já podemos exibir algo.
    if (_organizations.isNotEmpty || _fitOrganizations.isNotEmpty || _gtClients.isNotEmpty || _error != null) {
      _isLoading = false;
    } else {
      // Se ambos vazios, aguarda um pouco. (Placeholder)
      Future.delayed(const Duration(seconds: 1), () {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      });
    }
  }

  void _setFilter(AppFilter filter) {
    setState(() {
      _currentFilter = filter;
    });
  }

  List<Map<String, dynamic>> _getFilteredUsers() {
    List<Map<String, dynamic>> combined = [];

    // Adiciona GrillFlow Organizations
    for (var org in _organizations) {
      combined.add({
        'id': org['_id'],
        'name': org['name'],
        'email': org['email'] ?? 'Sem email',
        'appType': 'GrillFlow',
        'icon': Icons.local_fire_department,
        'color': Colors.orangeAccent,
        'raw': org,
      });
    }

    // Adiciona FitFlow Organizations
    for (var org in _fitOrganizations) {
      combined.add({
        'id': org['_id'],
        'name': org['name'],
        'email': org['email'] ?? 'Sem email',
        'appType': 'FitFlow',
        'icon': Icons.fitness_center,
        'color': const Color(0xFF00F0FF),
        'raw': org,
      });
    }

    // Adiciona Sentinela GPS Clients
    for (var client in _gtClients) {
      combined.add({
        'id': client['_id'],
        'name': client['name'] ?? 'Sem nome',
        'email': client['email'] ?? 'Sem email',
        'appType': 'Sentinela GPS',
        'icon': Icons.shield,
        'color': const Color(0xFF00E5FF),
        'raw': client,
      });
    }

    // Ordena alfabeticamente
    combined.sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));

    // Filtra
    if (_currentFilter == AppFilter.barber) {
      return combined.where((u) => (u['appType'] as String) == 'Agenda OS').toList();
    } else if (_currentFilter == AppFilter.grill) {
      return combined.where((u) => (u['appType'] as String) == 'GrillFlow').toList();
    } else if (_currentFilter == AppFilter.fitflow) {
      return combined.where((u) => (u['appType'] as String) == 'FitFlow').toList();
    } else if (_currentFilter == AppFilter.guardian) {
      return combined.where((u) => (u['appType'] as String) == 'Sentinela GPS').toList();
    }

    return combined;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: scaffoldBgColor,
      appBar: const FlowHeader(
        title: 'CLIENTES DO ECOSSISTEMA',
        icon: Icons.public,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildFilterRow(),
            Expanded(
              child: _buildUsersList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        children: [
          _buildFilterChip('Todos', AppFilter.all, Icons.apps, Colors.white),
          const SizedBox(width: 8),
          _buildFilterChip('Agenda OS', AppFilter.barber, Icons.content_cut, Colors.purpleAccent),
          const SizedBox(width: 8),
          _buildFilterChip('GrillFlow', AppFilter.grill, Icons.local_fire_department, Colors.orangeAccent),
          const SizedBox(width: 8),
          _buildFilterChip('FitFlow', AppFilter.fitflow, Icons.fitness_center, const Color(0xFF00F0FF)),
          const SizedBox(width: 8),
          _buildFilterChip('Sentinela GPS', AppFilter.guardian, Icons.shield, const Color(0xFF00E5FF)),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, AppFilter filter, IconData icon, Color baseColor) {
    final isSelected = _currentFilter == filter;
    
    return GestureDetector(
      onTap: () => _setFilter(filter),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? baseColor.withValues(alpha: 0.2) : surfaceColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? baseColor : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: isSelected ? baseColor : textSecondary),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? baseColor : textSecondary,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUsersList() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: accentColor));
    }
    if (_error != null) {
      return Center(child: Text('Erro: $_error', style: const TextStyle(color: Colors.redAccent)));
    }

    final filteredUsers = _getFilteredUsers();

    if (filteredUsers.isEmpty) {
      return const Center(
        child: Text('Nenhum usuário encontrado.', style: TextStyle(color: textSecondary)),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: filteredUsers.length,
      itemBuilder: (context, index) {
        final user = filteredUsers[index];
        return Card(
          color: surfaceColor,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: (user['color'] as Color).withValues(alpha: 0.2),
              child: Icon(user['icon'] as IconData, color: user['color'] as Color),
            ),
            title: Text(
              user['name'],
              style: const TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Text(user['email'], style: const TextStyle(color: textSecondary, fontSize: 13)),
                const SizedBox(height: 2),
                Text(
                  user['appType'],
                  style: TextStyle(color: user['color'] as Color, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            trailing: const Icon(Icons.chevron_right, color: Colors.white24),
            onTap: () {
              context.push('/admin/client_details', extra: user);
            },
          ),
        );
      },
    );
  }
}
