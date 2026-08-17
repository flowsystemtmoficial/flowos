import 'dart:async';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import 'package:go_router/go_router.dart';
import '../../core/providers/providers.dart';
class MembersListPage extends ConsumerStatefulWidget {
  final String roleFilter;
  const MembersListPage({super.key, required this.roleFilter});

  @override
  ConsumerState<MembersListPage> createState() => _MembersListPageState();
}

class _MembersListPageState extends ConsumerState<MembersListPage> with SingleTickerProviderStateMixin {
  final _searchController = TextEditingController();
  Timer? _debounce;
  bool _isLoading = true;
  List<dynamic> _members = [];
  String? _error;
  String _selectedSort = 'date_desc'; // 'status_late_first', 'date_desc', 'date_asc'
  
  final ScrollController _scrollController = ScrollController();
  String? _cursor;
  bool _isDone = false;
  bool _isLoadingMore = false;


  late AnimationController _listAnimationController;

  @override
  void initState() {
    super.initState();
    _listAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _loadSortingPreference().then((_) {
      _fetchMembers();
    });
    _searchController.addListener(_onSearchChanged);
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      if (!_isLoading && !_isLoadingMore && !_isDone) {
        _fetchMoreMembers();
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    _listAnimationController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _fetchMembers(searchQuery: _searchController.text.trim());
    });
  }

  Future<void> _loadSortingPreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedSort = prefs.getString('members_sort_preference');
      if (savedSort != null && mounted) {
        setState(() {
          _selectedSort = savedSort;
        });
      }
    } catch (e) {
      debugPrint('Erro ao carregar preferência de ordenação: $e');
    }
  }

  Future<void> _updateSorting(String newSort) async {
    setState(() {
      _selectedSort = newSort;
    });
    unawaited(_listAnimationController.forward(from: 0.0));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('members_sort_preference', newSort);
    } catch (e) {
      debugPrint('Erro ao salvar preferência de ordenação: $e');
    }
  }

  Future<void> _fetchMembers({String searchQuery = ''}) async {
    setState(() {
      _isLoading = true;
      _error = null;
      _cursor = null;
      _isDone = false;
      _members = [];
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) {
        throw Exception('Token não encontrado.');
      }

      final Map<String, dynamic> queryArgs = {
        'token': token,
        'paginationOpts': {
          'numItems': 20,
          'cursor': null,
        },
      };
      if (searchQuery.isNotEmpty) {
        queryArgs['search'] = searchQuery;
      }
      if (widget.roleFilter == 'aluno') {
        queryArgs['roleFilter'] = 'student';
      } else if (widget.roleFilter == 'instrutor') {
        queryArgs['roleFilter'] = 'instructor';
      } else if (widget.roleFilter == 'admin') {
        queryArgs['roleFilter'] = 'admin';
      }

      final result = await client.query('members:listByCTPaginated', queryArgs);

      if (mounted) {
        setState(() {
          _members = result['page'] ?? [];
          _cursor = result['continueCursor'];
          _isDone = result['isDone'] ?? true;
          _isLoading = false;
        });
        unawaited(_listAnimationController.forward(from: 0.0));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _fetchMoreMembers() async {
    if (_isDone || _isLoadingMore || _cursor == null) return;

    setState(() {
      _isLoadingMore = true;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      final Map<String, dynamic> queryArgs = {
        'token': token,
        'paginationOpts': {
          'numItems': 20,
          'cursor': _cursor,
        },
      };
      if (_searchController.text.trim().isNotEmpty) {
        queryArgs['search'] = _searchController.text.trim();
      }
      if (widget.roleFilter == 'aluno') {
        queryArgs['roleFilter'] = 'student';
      } else if (widget.roleFilter == 'instrutor') {
        queryArgs['roleFilter'] = 'instructor';
      } else if (widget.roleFilter == 'admin') {
        queryArgs['roleFilter'] = 'admin';
      }

      final result = await client.query('members:listByCTPaginated', queryArgs);

      if (mounted) {
        setState(() {
          final newMembers = result['page'] ?? [];
          _members.addAll(newMembers);
          _cursor = result['continueCursor'];
          _isDone = result['isDone'] ?? true;
          _isLoadingMore = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingMore = false;
        });
        debugPrint('Error fetching more members: $e');
      }
    }
  }


  void _navigateToMemberDetail(String memberId) async {
    await context.push('/admin/academia/membros/$memberId');
    await _fetchMembers(searchQuery: _searchController.text.trim());
  }

  Future<void> _repairStatuses() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Text(
          'Sincronizar Status',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: const Text(
          'Isso vai re-calcular o status financeiro de todos os '
          'membros com base nas faturas atuais.\n\n'
          'Use quando um status estiver desatualizado (ex: aluno '
          'aparecendo como atrasado após fatura ser cancelada).',
          style: TextStyle(color: Colors.white70, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Colors.white54),
            ),
          ),
          ElevatedButton(
            onPressed: () => context.pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00F0FF),
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Sincronizar',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isLoading = true);

    try {
      final authProvider =
          ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final result = await client.mutation(
        'payments:repairStudentPaymentStatuses',
        {'token': token},
      );

      if (!mounted) return;

      final repaired = result?['repaired'] ?? 0;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Status sincronizado para $repaired membros!',
          ),
          backgroundColor: Colors.green,
        ),
      );
      await _fetchMembers(
        searchQuery: _searchController.text.trim(),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Erro: ${e.toString().replaceAll('Exception: ', '')}',
          ),
          backgroundColor: Colors.red,
        ),
      );
      setState(() => _isLoading = false);
    }
  }

  Widget _buildAnimatedItem({required int index, required Widget child}) {
    // Na web, 150 AnimatedBuilders simultâneos causam lentidão.
    // Retornamos o item diretamente sem animação de entrada.
    if (kIsWeb) return child;

    final animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _listAnimationController,
        curve: Interval(
          (index * 50) / 1000 > 0.9 ? 0.9 : (index * 50) / 1000,
          ((index * 50) + 350) / 1000 > 1.0 ? 1.0 : ((index * 50) + 350) / 1000,
          curve: Curves.easeOutCubic,
        ),
      ),
    );

    return AnimatedBuilder(
      animation: animation,
      builder: (context, widget) {
        return Opacity(
          opacity: animation.value,
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - animation.value)),
            child: widget,
          ),
        );
      },
      child: child,
    );
  }

  List<dynamic> _getFilteredMembers(int modalityIndex) {
    // 0: Geral (Todos)
    // 1: Artes Marciais (Apenas Artes Marciais + Ambos)
    // 2: Musculação (Apenas Musculação) - não misturar os de artes marciais conforme pedido
    final filteredByModality = _members.where((m) {
      if (modalityIndex == 0) return true;
      
      final List<dynamic> memberModalities = m['modalities'] ?? [];
      final hasMartialArts = memberModalities.contains('Artes Marciais');
      final hasBodybuilding = memberModalities.contains('Musculação');
      
      if (modalityIndex == 1) {
        // Artes marciais: alunos que têm artes marciais (podem ter musculação também)
        return hasMartialArts;
      } else if (modalityIndex == 2) {
        // Musculação: APENAS alunos de musculação, não misturar com os que fazem artes marciais
        return hasBodybuilding && !hasMartialArts;
      }
      return true;
    }).toList();

    final List<dynamic> list = List.from(filteredByModality);

    list.sort((a, b) {
      if (_selectedSort == 'status_late_first') {
        final statusA = a['paymentStatus'] ?? 'pending';
        final statusB = b['paymentStatus'] ?? 'pending';
        
        int getPriority(String status) {
          if (status == 'late') return 0;
          if (status == 'pending') return 1;
          return 2;
        }
        
        final priorityA = getPriority(statusA);
        final priorityB = getPriority(statusB);
        if (priorityA != priorityB) {
          return priorityA.compareTo(priorityB);
        }
        final nameA = (a['name'] ?? '').toString().toLowerCase();
        final nameB = (b['name'] ?? '').toString().toLowerCase();
        return nameA.compareTo(nameB);
      } else if (_selectedSort == 'date_desc') {
        final dateA = a['createdAt'] ?? a['_creationTime'] ?? 0;
        final dateB = b['createdAt'] ?? b['_creationTime'] ?? 0;
        return dateB.compareTo(dateA);
      } else if (_selectedSort == 'date_asc') {
        final dateA = a['createdAt'] ?? a['_creationTime'] ?? 0;
        final dateB = b['createdAt'] ?? b['_creationTime'] ?? 0;
        return dateA.compareTo(dateB);
      }
      return 0;
    });

    return list;
  }

  @override
  Widget build(BuildContext context) {
    final modalityIndex = ref.watch(modalityIndexProvider);
    final filteredList = _getFilteredMembers(modalityIndex);

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: Text(
          widget.roleFilter == 'aluno' ? 'Alunos' :
          widget.roleFilter == 'instrutor' ? 'Instrutores' :
          widget.roleFilter == 'admin' ? 'Administradores' :
          'Todos os Membros',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 0.2),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Colors.white70),
            color: const Color(0xFF1A1A1A),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
            onSelected: (value) {
              if (value == 'refresh') {
                _fetchMembers(
                  searchQuery: _searchController.text.trim(),
                );
              } else if (value == 'repair') {
                _repairStatuses();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'refresh',
                child: Row(
                  children: [
                    Icon(
                      Icons.refresh,
                      color: Colors.white70,
                      size: 18,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Atualizar lista',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'repair',
                child: Row(
                  children: [
                    Icon(
                      Icons.sync_problem_rounded,
                      color: Color(0xFF00F0FF),
                      size: 18,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Sincronizar Status',
                      style: TextStyle(
                        color: Color(0xFF00F0FF),
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 0.0), // Removed the extra kToolbarHeight vertical spacing!
              child: Column(
                children: [
                  // Search field (Glassmorphic style) and Sorting Button
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 8.0, sigmaY: 8.0),
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.02),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                              ),
                              child: TextField(
                                controller: _searchController,
                                style: const TextStyle(color: Colors.white, fontSize: 15),
                                decoration: InputDecoration(
                                  prefixIcon: const Icon(Icons.search, color: Colors.white54, size: 20),
                                  hintText: 'Buscar membros...',
                                  hintStyle: const TextStyle(color: Colors.white30),
                                  filled: true,
                                  fillColor: Colors.transparent,
                                  contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    borderSide: const BorderSide(color: Color(0xFF00F0FF), width: 1.5),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      _buildSortButton(),
                    ],
                  ),
                  const SizedBox(height: 16),
                  
                  // List of members
                  Expanded(
                    child: _isLoading
                        ? const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: CircularProgressIndicator(
                                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
                                    strokeWidth: 3,
                                  ),
                                ),
                                SizedBox(height: 16),
                                Text(
                                  'Carregando membros...',
                                  style: TextStyle(color: Colors.white54, fontSize: 14),
                                ),
                              ],
                            ),
                          )
                        : _error != null
                            ? Center(
                                child: Container(
                                  padding: const EdgeInsets.all(20),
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
                                        _error!,
                                        style: const TextStyle(color: Colors.white70),
                                        textAlign: TextAlign.center,
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : filteredList.isEmpty
                                ? const Center(
                                    child: Text(
                                      'Nenhum membro encontrado',
                                      style: TextStyle(color: Colors.white54),
                                    ),
                                  )
                                : RefreshIndicator(
                                    onRefresh: () => _fetchMembers(searchQuery: _searchController.text.trim()),
                                    color: const Color(0xFF00F0FF),
                                    backgroundColor: const Color(0xFF09090B),
                                    child: ListView.builder(
                                      controller: _scrollController,
                                      physics: const AlwaysScrollableScrollPhysics(),
                                      itemCount: filteredList.length + (_isLoadingMore ? 1 : 0),
                                      itemBuilder: (context, index) {
                                        if (index == filteredList.length) {
                                          return const Padding(
                                            padding: EdgeInsets.symmetric(vertical: 20),
                                            child: Center(
                                              child: CircularProgressIndicator(
                                                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
                                              ),
                                            ),
                                          );
                                        }
                                        final member = filteredList[index];
                                        final name = member['name'] ?? 'Membro Sem Nome';
                                        
                                        // Display role
                                        final rawRoles = (member['roles'] as List?)?.map((r) => r.toString().toUpperCase()).toList() ?? [];
                                        String role = 'ALUNO';
                                        if (rawRoles.contains('ADMIN')) {
                                          role = 'ADMIN';
                                        } else if (rawRoles.contains('INSTRUCTOR') || rawRoles.contains('INSTRUTOR') || rawRoles.contains('PROFESSOR')) {
                                          role = 'INSTRUTOR';
                                        } else if (rawRoles.contains('STUDENT') || rawRoles.contains('ALUNO') || rawRoles.contains('MEMBER')) {
                                          role = 'ALUNO';
                                        } else if (rawRoles.isNotEmpty) {
                                          role = rawRoles.first;
                                        }
                                            
                                        final paymentStatus = member['paymentStatus'];
                                        final partnershipApprovalStatus = member['partnershipApprovalStatus'];
                                        final isPartnershipApproved = partnershipApprovalStatus == 'approved';
                                        final isPartnershipPending = partnershipApprovalStatus == 'pending';
                                        final isLate = paymentStatus == 'late';
                                        final isPaid = paymentStatus == 'paid';
                                        final isCancelledMonth = paymentStatus == 'cancelled_month';
                                        final isPending = paymentStatus == 'pending';
                                        
                                        final String statusText;
                                        final Color statusColor;
                                        if (isPartnershipApproved) {
                                          statusText = 'PARCERIA';
                                          statusColor = const Color(0xFFA78BFA);
                                        } else if (isPartnershipPending) {
                                          statusText = 'PARCERIA PENDENTE';
                                          statusColor = Colors.amber;
                                        } else if (isPaid) {
                                          statusText = 'EM DIA';
                                          statusColor = Colors.greenAccent;
                                        } else if (isLate) {
                                          statusText = 'ATRASADO';
                                          statusColor = Colors.redAccent;
                                        } else if (isCancelledMonth) {
                                          statusText = 'CANCELOU/MÊS';
                                          statusColor = Colors.blueGrey;
                                        } else if (isPending) {
                                          statusText = 'PENDENTE';
                                          statusColor = Colors.amber;
                                        } else {
                                          statusText = 'ADMIN';
                                          statusColor = const Color(0xFF00F0FF);
                                        }
                                        
                                        return _buildAnimatedItem(
                                        index: index,
                                        child: Padding(
                                          padding: const EdgeInsets.only(bottom: 12),
                                          child: Material(
                                            color: const Color(0xFF09090B),
                                            borderRadius: BorderRadius.circular(24),
                                            child: InkWell(
                                              borderRadius: BorderRadius.circular(24),
                                              onTap: () => _navigateToMemberDetail(member['_id']),
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  borderRadius: BorderRadius.circular(24),
                                                  border: Border.all(
                                                    color: const Color(0xFF1F2937),
                                                    width: 1.0,
                                                  ),
                                                ),
                                                child: Material(color: Colors.transparent, child: ListTile(
                                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                                  leading: Container(
                                                    decoration: BoxDecoration(
                                                      shape: BoxShape.circle,
                                                      boxShadow: [
                                                        BoxShadow(
                                                          color: const Color(0xFF00F0FF).withValues(alpha: 0.2),
                                                          blurRadius: 8,
                                                          offset: const Offset(0, 2),
                                                        ),
                                                      ],
                                                    ),
                                                    child: CircleAvatar(
                                                      backgroundColor: const Color(0xFF00F0FF).withValues(alpha: 0.15),
                                                      child: member['avatarUrl'] != null && member['avatarUrl'].toString().isNotEmpty
                                                          ? ClipOval(
                                                              child: Image.network(
                                                                member['avatarUrl'].toString(),
                                                                width: double.infinity,
                                                                height: double.infinity,
                                                                fit: BoxFit.cover,
                                                                errorBuilder: (context, error, stackTrace) => const Icon(
                                                                  Icons.person,
                                                                  color: Color(0xFF00F0FF),
                                                                ),
                                                              ),
                                                            )
                                                          : const Icon(Icons.person, color: Color(0xFF00F0FF)),
                                                    ),
                                                  ),
                                                  title: Text(
                                                    name,
                                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                                                  ),
                                                  subtitle: Padding(
                                                    padding: const EdgeInsets.only(top: 4),
                                                    child: Text(
                                                      role,
                                                      style: const TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w500, letterSpacing: 0.3),
                                                    ),
                                                  ),
                                                  trailing: Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                                    decoration: BoxDecoration(
                                                      color: statusColor.withValues(alpha: 0.12),
                                                      borderRadius: BorderRadius.circular(20),
                                                      border: Border.all(
                                                        color: statusColor.withValues(alpha: 0.3),
                                                        width: 1.0,
                                                      ),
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
                                                )),
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                      },
                                    ),
                                  ),
                  ),
                ],
              ),
            ),
        ),
      ),
    );
  }

  Widget _buildSortButton() {
    return PopupMenuButton<String>(
      icon: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: const Icon(
          Icons.swap_vert_rounded,
          color: Colors.white70,
          size: 20,
        ),
      ),
      tooltip: 'Ordenar',
      offset: const Offset(0, 48),
      color: const Color(0xFF161616),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      onSelected: _updateSorting,
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          value: 'status_late_first',
          child: Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: _selectedSort == 'status_late_first' ? const Color(0xFF00F0FF) : Colors.white54,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'Status (Atrasados primeiro)',
                style: TextStyle(
                  color: _selectedSort == 'status_late_first' ? const Color(0xFF00F0FF) : Colors.white70,
                  fontSize: 13,
                  fontWeight: _selectedSort == 'status_late_first' ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'date_desc',
          child: Row(
            children: [
              Icon(
                Icons.calendar_today_rounded,
                color: _selectedSort == 'date_desc' ? const Color(0xFF00F0FF) : Colors.white54,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'Mais novos',
                style: TextStyle(
                  color: _selectedSort == 'date_desc' ? const Color(0xFF00F0FF) : Colors.white70,
                  fontSize: 13,
                  fontWeight: _selectedSort == 'date_desc' ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'date_asc',
          child: Row(
            children: [
              Icon(
                Icons.history_rounded,
                color: _selectedSort == 'date_asc' ? const Color(0xFF00F0FF) : Colors.white54,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'Mais antigos',
                style: TextStyle(
                  color: _selectedSort == 'date_asc' ? const Color(0xFF00F0FF) : Colors.white70,
                  fontSize: 13,
                  fontWeight: _selectedSort == 'date_asc' ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
