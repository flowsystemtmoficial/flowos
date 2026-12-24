import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import "../../../core/widgets/flow_app_bar_title.dart";

import 'package:flow_os/core/config/app_config.dart';
import 'package:flow_os/core/screens/screen_access_sheet.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../data/member_service.dart';
import 'package:flow_os/core/utils/url_helper.dart';
import '../../dashboard/presentation/agenda_os_plans_provider.dart';
import 'package:flow_os/core/config/dynamic_config_service.dart';
import '../../../core/auth/business_localization.dart';

class MembersListScreen extends ConsumerStatefulWidget {
  final String role; // 'all', 'cliente', 'barbeiro', 'admin'

  const MembersListScreen({super.key, required this.role});

  @override
  ConsumerState<MembersListScreen> createState() => _MembersListScreenState();
}

class _MembersListScreenState extends ConsumerState<MembersListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _getTitle(BusinessLocalization loc) {
    switch (widget.role) {
      case 'cliente':
        return 'Clientes';
      case 'barbeiro':
        return loc.barbersText;
      case 'admin':
        return 'Administradores';
      case 'all':
      default:
        return 'Todos os Registros';
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = ref.watch(businessLocalizationProvider);
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;
    final membersAsync = ref.watch(membersProvider);
    final activePlan = ref.watch(agendaOsPlanProvider);
    final featuresMap = ref.watch(agendaOsFeaturesProvider);
    final basicPlanOnlyBarbers = featuresMap?['basicPlanOnlyBarbers'] as bool? ?? true;
    final isLocked = activePlan == AgendaOsPlan.appointmentsOnly &&
        basicPlanOnlyBarbers &&
        widget.role != 'barbeiro';

    if (isLocked) {
      return FlowBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => context.pop(),
            ),
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.lock, size: 64, color: Color(0xFF00F0FF)),
                  const SizedBox(height: 16),
                  const Text(
                    'Recurso Bloqueado',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'A visualização de outros membros está disponível apenas no plano Completo.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,

      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: FlowAppBarTitle(
          title: _getTitle(loc),
          icon: Icons.people_outline,
          gradientColors: const [Colors.purpleAccent, Colors.deepPurple],
        ),
        actions: [
          if (widget.role != 'cliente' && ref.watch(currentUserProvider)?.role == 'barber_admin')
            const ScreenAccessButton(app: 'barberflow', orgName: 'toda a equipe', color: Colors.white),
          if (widget.role == 'barbeiro')
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: () {
                  if (activePlan == AgendaOsPlan.appointmentsOnly) {
                    final barbersCount = membersAsync.value
                            ?.where((m) => m.role.toLowerCase() == 'barbeiro')
                            .length ??
                        0;
                    if (barbersCount >= 2) {
                      _showLimitDialog(context);
                      return;
                    }
                  }
                  context.push('/barbers/new');
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF00F0FF), Color(0xFF7B2FFF)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF00F0FF).withValues(alpha: 0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add, color: Colors.black, size: 16),
                      SizedBox(width: 4),
                      Text(
                        'Novo',
                        style: TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),

      body: SafeArea(
        child: Column(
          children: [
            // Barra de busca
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                        width: 1.0,
                      ),
                    ),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) => setState(() => _searchQuery = value.toLowerCase()),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: "Buscar por nome...",
                        hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
                        prefixIcon: Icon(Icons.search, color: Colors.white.withValues(alpha: 0.4)),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Lista de Membros
            Expanded(
              child: membersAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
                error: (error, _) => Center(
                  child: Text(
                    "Erro ao carregar lista:\n$error",
                    style: const TextStyle(color: Colors.red),
                    textAlign: TextAlign.center,
                  ),
                ),
                data: (members) {
                  final filteredMembers = members.where((m) {
                    final matchesRole = widget.role == 'all' || m.role.toLowerCase() == widget.role;
                    final matchesSearch = m.name.toLowerCase().contains(_searchQuery) ||
                        (m.email?.toLowerCase().contains(_searchQuery) ?? false) ||
                        (m.phone?.toLowerCase().contains(_searchQuery) ?? false);
                    return matchesRole && matchesSearch;
                  }).toList();

                  if (filteredMembers.isEmpty) {
                    return _buildEmptyState();
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    itemCount: filteredMembers.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final member = filteredMembers[index];
                      return _buildMemberCard(member, primaryColor);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ));
  }

  Color _roleColor(String role) {
    switch (role.toLowerCase()) {
      case 'admin': return const Color(0xFFFF6B6B);
      case 'manager': return const Color(0xFFFFB347);
      case 'barbeiro': return const Color(0xFF00F0FF);
      default: return const Color(0xFF7B2FFF);
    }
  }

  Widget _buildMemberCard(Member member, Color primaryColor) {
    final roleColor = _roleColor(member.role);
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 1.0,
            ),
          ),
          child: Row(
            children: [
              // Avatar com gradiente e borda neon
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [roleColor.withValues(alpha: 0.6), roleColor.withValues(alpha: 0.2)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(color: roleColor.withValues(alpha: 0.5), width: 1.5),
                ),
                child: ClipOval(
                  child: (member.photoUrl != null && member.photoUrl!.isNotEmpty && !member.photoUrl!.startsWith('data:image'))
                      ? Image.network(normalizeUrl(member.photoUrl!), fit: BoxFit.cover)
                      : member.photoUrl != null && member.photoUrl!.startsWith('data:image')
                          ? Image.memory(base64Decode(member.photoUrl!.split(',').last), fit: BoxFit.cover)
                          : Center(
                              child: Text(
                                member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
                                style: TextStyle(
                                  color: roleColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 20,
                                ),
                              ),
                            ),
                ),
              ),
              const SizedBox(width: 14),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      member.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        letterSpacing: 0.2,
                      ),
                    ),
                    if (member.phone != null || member.email != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        member.phone ?? member.email ?? '',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.4),
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    // Badge de role
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: roleColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: roleColor.withValues(alpha: 0.3), width: 0.8),
                      ),
                      child: Text(
                        member.role.toUpperCase(),
                        style: TextStyle(
                          color: roleColor,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Ações
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ActionIcon(
                    icon: Icons.edit_outlined,
                    color: Colors.white54,
                    onTap: () async {
                      final updated = await context.push('/members/edit/${member.id}', extra: member);
                      if (updated == true && mounted) ref.invalidate(membersProvider);
                    },
                  ),
                  if (_canSetScreens(member)) ...[
                    const SizedBox(height: 6),
                    _ActionIcon(
                      icon: Icons.tune_rounded,
                      color: Colors.white54,
                      onTap: () => showScreenAccessSheet(
                        context,
                        app: 'barberflow',
                        title: 'Telas de ${member.name}',
                        userEmail: member.email!,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  _ActionIcon(
                    icon: Icons.delete_outline,
                    color: Colors.redAccent.withValues(alpha: 0.8),
                    onTap: () => _confirmDeleteMember(member),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Gestor configura só a equipe: clientes e outros gestores ficam de fora.
  bool _canSetScreens(Member member) =>
      ref.read(currentUserProvider)?.role == 'barber_admin' &&
      (member.email ?? '').isNotEmpty &&
      !const {'admin', 'cliente'}.contains(member.role.toLowerCase());

  Future<void> _confirmDeleteMember(Member member) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF09090B),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF1F2937)),
          ),
          title: const Text("Excluir Registro", style: TextStyle(color: Colors.white)),
          content: Text("Tem certeza que deseja excluir ${member.name}?", style: const TextStyle(color: Colors.white70)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text("Cancelar", style: TextStyle(color: Colors.white38)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text("Excluir", style: TextStyle(color: Colors.redAccent)),
            ),
          ],
        );
      },
    );

    if (confirm == true) {
      try {
        final convex = ref.read(convexClientProvider);
        await convex.mutation('api:deleteMember', {'id': member.id});
        ref.invalidate(membersProvider);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Membro excluído com sucesso!"),
              backgroundColor: Colors.green,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("Erro ao excluir: $e"),
              backgroundColor: Colors.redAccent,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    }
  }

  void _showLimitDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF09090B).withValues(alpha: 0.95),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFF7B2FFF), width: 1.5),
          ),
          title: const Row(
            children: [
              Icon(Icons.lock_outline, color: Color(0xFF7B2FFF)),
              SizedBox(width: 8),
              Text(
                "Limite Atingido",
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: const Text(
            "O plano Básico do AgendaOS permite cadastrar no máximo 2 barbeiros.\n\nFaça upgrade para o plano Completo para cadastrar membros ilimitados e desbloquear todos os recursos!",
            style: TextStyle(color: Colors.white70, height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Depois", style: TextStyle(color: Colors.white38)),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                context.push('/plans');
              },
              child: const Text(
                "Ver Planos",
                style: TextStyle(color: Color(0xFF7B2FFF), fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }


  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF1F2833),
            ),
            child: const Icon(
              Icons.people_outline,
              size: 64,
              color: Color(0xFF424242),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            "Nenhum registro encontrado.",
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            "Você ainda não possui registros para esta categoria ou não há correspondências para a busca.",
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.grey,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Widget auxiliar de ícone de ação ─────────────────────────────────────────
class _ActionIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionIcon({required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.15), width: 0.8),
        ),
        child: Icon(icon, color: color, size: 16),
      ),
    );
  }
}
