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
import '../../../core/config/app_config.dart';

class MembersListPage extends ConsumerStatefulWidget {
  final String roleFilter;
  const MembersListPage({super.key, required this.roleFilter});

  @override
  ConsumerState<MembersListPage> createState() => _MembersListPageState();
}

class _MembersListPageState extends ConsumerState<MembersListPage>
    with SingleTickerProviderStateMixin {
  final _searchController = TextEditingController();
  Timer? _debounce;
  bool _isLoading = true;
  List<dynamic> _members = [];
  String? _error;
  String _selectedSort = 'date_desc';
  bool _isGridView = true;
  String _roleSubFilter = 'all';

  final ScrollController _scrollController = ScrollController();
  String? _cursor;
  bool _isDone = false;
  bool _isLoadingMore = false;

  late AnimationController _listAnimationController;

  Color get _primary => ref.watch(appConfigProvider).primaryColor;

  @override
  void initState() {
    super.initState();
    _listAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _loadPreferences().then((_) => _fetchMembers());
    _searchController.addListener(_onSearchChanged);
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    _listAnimationController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 300) {
      if (!_isLoading && !_isLoadingMore && !_isDone) _fetchMoreMembers();
    }
  }

  void _onSearchChanged() {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _fetchMembers(searchQuery: _searchController.text.trim());
    });
  }

  Future<void> _loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) {
        setState(() {
          _selectedSort = prefs.getString('members_sort_preference') ?? 'date_desc';
          _isGridView = prefs.getBool('members_grid_view') ?? true;
        });
      }
    } catch (_) {}
  }

  Future<void> _updateSorting(String newSort) async {
    setState(() => _selectedSort = newSort);
    unawaited(_listAnimationController.forward(from: 0.0));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('members_sort_preference', newSort);
    } catch (_) {}
  }

  Future<void> _toggleView() async {
    setState(() => _isGridView = !_isGridView);
    unawaited(_listAnimationController.forward(from: 0.0));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('members_grid_view', _isGridView);
    } catch (_) {}
  }

  String? _effectiveRoleFilter() {
    if (widget.roleFilter == 'todos') {
      if (_roleSubFilter == 'student') return 'student';
      if (_roleSubFilter == 'instructor') return 'instructor';
      return null;
    }
    if (widget.roleFilter == 'aluno') return 'student';
    if (widget.roleFilter == 'instrutor') return 'instructor';
    if (widget.roleFilter == 'admin') return 'admin';
    return null;
  }

  Map<String, dynamic> _buildQueryArgs({String searchQuery = '', String? cursor}) {
    final args = <String, dynamic>{
      'paginationOpts': {'numItems': 20, 'cursor': cursor},
    };
    if (searchQuery.isNotEmpty) args['search'] = searchQuery;
    final role = _effectiveRoleFilter();
    if (role != null) args['roleFilter'] = role;
    return args;
  }

  void _setRoleSubFilter(String value) {
    if (_roleSubFilter == value) return;
    setState(() => _roleSubFilter = value);
    _fetchMembers(searchQuery: _searchController.text.trim());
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
      if (token == null) throw Exception('Token não encontrado.');
      final args = _buildQueryArgs(searchQuery: searchQuery);
      args['token'] = token;
      final result = await client.query('members:listByCTPaginated', args);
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
      if (mounted) setState(() { _error = e.toString().replaceAll('Exception: ', ''); _isLoading = false; });
    }
  }

  Future<void> _fetchMoreMembers() async {
    if (_isDone || _isLoadingMore || _cursor == null) return;
    setState(() => _isLoadingMore = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Token não encontrado.');
      final args = _buildQueryArgs(
        searchQuery: _searchController.text.trim(),
        cursor: _cursor,
      );
      args['token'] = token;
      final result = await client.query('members:listByCTPaginated', args);
      if (mounted) {
        setState(() {
          _members.addAll(result['page'] ?? []);
          _cursor = result['continueCursor'];
          _isDone = result['isDone'] ?? true;
          _isLoadingMore = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  void _navigateToMemberDetail(String memberId) async {
    await context.push('/admin/academia/membros/$memberId');
    await _fetchMembers(searchQuery: _searchController.text.trim());
  }

  List<dynamic> _getFilteredMembers(int modalityIndex) {
    final filtered = _members.where((m) {
      if (modalityIndex == 0) return true;
      final mods = (m['modalities'] as List?) ?? [];
      final hasMartial = mods.contains('Artes Marciais');
      final hasGym = mods.contains('Musculação');
      if (modalityIndex == 1) return hasMartial;
      if (modalityIndex == 2) return hasGym && !hasMartial;
      return true;
    }).toList();

    filtered.sort((a, b) {
      if (_selectedSort == 'status_late_first') {
        int p(String s) => s == 'late' ? 0 : s == 'pending' ? 1 : 2;
        final diff = p(a['paymentStatus'] ?? 'pending').compareTo(p(b['paymentStatus'] ?? 'pending'));
        if (diff != 0) return diff;
        return (a['name'] ?? '').toString().toLowerCase().compareTo((b['name'] ?? '').toString().toLowerCase());
      } else if (_selectedSort == 'date_asc') {
        return (a['createdAt'] ?? a['_creationTime'] ?? 0).compareTo(b['createdAt'] ?? b['_creationTime'] ?? 0);
      }
      return (b['createdAt'] ?? b['_creationTime'] ?? 0).compareTo(a['createdAt'] ?? a['_creationTime'] ?? 0);
    });
    return filtered;
  }

  Map<String, dynamic> _getMemberStatus(dynamic member) {
    final paymentStatus = member['paymentStatus'];
    final partnership = member['partnershipApprovalStatus'];
    if (partnership == 'approved') return {'text': 'PARCERIA', 'color': const Color(0xFFA78BFA)};
    if (partnership == 'pending') return {'text': 'PARCERIA PEND.', 'color': Colors.amber};
    if (paymentStatus == 'paid') return {'text': 'EM DIA', 'color': Colors.greenAccent};
    if (paymentStatus == 'late') return {'text': 'ATRASADO', 'color': Colors.redAccent};
    if (paymentStatus == 'cancelled_month') return {'text': 'CANCELOU/MÊS', 'color': Colors.blueGrey};
    if (paymentStatus == 'pending') return {'text': 'PENDENTE', 'color': Colors.amber};
    return {'text': 'ADMIN', 'color': _primary};
  }

  String _getMemberRole(dynamic member) {
    final rawRoles = (member['roles'] as List?)?.map((r) => r.toString().toUpperCase()).toList() ?? [];
    if (rawRoles.contains('ADMIN')) return 'ADMIN';
    if (rawRoles.any((r) => ['INSTRUCTOR', 'INSTRUTOR', 'PROFESSOR'].contains(r))) return 'INSTRUTOR';
    return 'ALUNO';
  }

  Widget _buildAnimatedItem({required int index, required Widget child}) {
    if (kIsWeb) return child;
    final animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _listAnimationController,
        curve: Interval(
          ((index * 50) / 1000).clamp(0.0, 0.9),
          (((index * 50) + 350) / 1000).clamp(0.0, 1.0),
          curve: Curves.easeOutCubic,
        ),
      ),
    );
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) => Opacity(
        opacity: animation.value,
        child: Transform.translate(
          offset: Offset(0, 20 * (1 - animation.value)),
          child: child,
        ),
      ),
      child: child,
    );
  }

  // ─── Grid Card ────────────────────────────────────────────────────────────
  Widget _buildGridCard(dynamic member, int index) {
    final name = member['name'] ?? 'Sem Nome';
    final role = _getMemberRole(member);
    final status = _getMemberStatus(member);
    final statusColor = status['color'] as Color;
    final statusText = status['text'] as String;
    final modalities = (member['modalities'] as List?)?.join(' · ') ?? '';

    return _buildAnimatedItem(
      index: index,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _navigateToMemberDetail(member['_id']),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF09090B),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFF1F2937)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 16),
                // Avatar
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: statusColor.withValues(alpha: 0.3),
                        blurRadius: 12,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: CircleAvatar(
                    radius: 32,
                    backgroundColor: statusColor.withValues(alpha: 0.15),
                    child: member['avatarUrl'] != null && member['avatarUrl'].toString().isNotEmpty
                        ? ClipOval(
                            child: Image.network(
                              member['avatarUrl'].toString(),
                              width: 64,
                              height: 64,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Icon(Icons.person, color: statusColor, size: 28),
                            ),
                          )
                        : Icon(Icons.person, color: statusColor, size: 28),
                  ),
                ),
                const SizedBox(height: 10),
                // Nome
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                // Role
                Text(
                  role,
                  style: const TextStyle(color: Colors.white38, fontSize: 10, letterSpacing: 0.5),
                ),
                if (modalities.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      modalities,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white24, fontSize: 9),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                // Status badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── List Card ────────────────────────────────────────────────────────────
  Widget _buildListCard(dynamic member, int index) {
    final name = member['name'] ?? 'Sem Nome';
    final role = _getMemberRole(member);
    final status = _getMemberStatus(member);
    final statusColor = status['color'] as Color;
    final statusText = status['text'] as String;

    return _buildAnimatedItem(
      index: index,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: const Color(0xFF09090B),
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _navigateToMemberDetail(member['_id']),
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
                    boxShadow: [BoxShadow(color: statusColor.withValues(alpha: 0.25), blurRadius: 8)],
                  ),
                  child: CircleAvatar(
                    backgroundColor: statusColor.withValues(alpha: 0.15),
                    child: member['avatarUrl'] != null && member['avatarUrl'].toString().isNotEmpty
                        ? ClipOval(
                            child: Image.network(
                              member['avatarUrl'].toString(),
                              width: double.infinity,
                              height: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Icon(Icons.person, color: statusColor),
                            ),
                          )
                        : Icon(Icons.person, color: statusColor),
                  ),
                ),
                title: Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(role, style: const TextStyle(color: Colors.white38, fontSize: 11, letterSpacing: 0.3)),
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
                    style: TextStyle(color: statusColor, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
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
                  bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                ),
              ),
            ),
          ),
        ),
        title: Text(
          widget.roleFilter == 'aluno' ? 'Alunos' :
          widget.roleFilter == 'instrutor' ? 'Instrutores' :
          widget.roleFilter == 'admin' ? 'Administradores' : 'Todos os Membros',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 0.2),
        ),
        actions: [
          // Toggle grid/lista
          IconButton(
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: Icon(
                _isGridView ? Icons.view_list_rounded : Icons.grid_view_rounded,
                key: ValueKey(_isGridView),
                color: Colors.white70,
                size: 22,
              ),
            ),
            onPressed: _toggleView,
            tooltip: _isGridView ? 'Ver como lista' : 'Ver como grade',
          ),
          // Adicionar membro
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: Colors.white, size: 24),
            onPressed: () async {
              final role = widget.roleFilter == 'instrutor' ? 'instructor' : (widget.roleFilter == 'admin' ? 'admin' : 'student');
              final result = await context.push('/admin/academia/membros/formulario?role=$role');
              if (result == true) _fetchMembers(searchQuery: _searchController.text.trim());
            },
          ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              children: [
                // Barra de busca + ordenar
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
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
                                  borderSide: BorderSide(color: _primary, width: 1.5),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (widget.roleFilter == 'todos') ...[
                      _buildRoleFilterButton(),
                      const SizedBox(width: 10),
                    ],
                    _buildSortButton(),
                  ],
                ),

                // Contador
                if (!_isLoading && _error == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${filteredList.length} membro${filteredList.length != 1 ? 's' : ''}${_isDone ? '' : '+'}',
                        style: const TextStyle(color: Colors.white24, fontSize: 12),
                      ),
                    ),
                  ),

                const SizedBox(height: 6),

                // Lista principal
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => _fetchMembers(searchQuery: _searchController.text.trim()),
                    color: _primary,
                    backgroundColor: const Color(0xFF09090B),
                    child: _isLoading
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 48, height: 48,
                                  child: CircularProgressIndicator(
                                    valueColor: AlwaysStoppedAnimation<Color>(_primary),
                                    strokeWidth: 3,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                const Text('Carregando membros...', style: TextStyle(color: Colors.white54, fontSize: 14)),
                              ],
                            ),
                          )
                        : _error != null
                            ? ListView(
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
                                          Text(_error!, style: const TextStyle(color: Colors.white70), textAlign: TextAlign.center),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : filteredList.isEmpty
                                ? ListView(
                                    physics: const AlwaysScrollableScrollPhysics(),
                                    children: [
                                      SizedBox(height: MediaQuery.of(context).size.height * 0.25),
                                      const Center(
                                        child: Column(
                                          children: [
                                            Icon(Icons.person_search_rounded, color: Colors.white12, size: 56),
                                            SizedBox(height: 12),
                                            Text('Nenhum membro encontrado', style: TextStyle(color: Colors.white38)),
                                          ],
                                        ),
                                      ),
                                    ],
                                  )
                                : _isGridView
                                    ? _buildGridView(filteredList)
                                    : _buildListView(filteredList),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGridView(List<dynamic> list) {
    return GridView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 0.78,
      ),
      itemCount: list.length + (_isLoadingMore ? 2 : 0),
      itemBuilder: (context, index) {
        if (index >= list.length) {
          return Container(
            decoration: BoxDecoration(
              color: const Color(0xFF09090B),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFF1F2937)),
            ),
            child: Center(
              child: SizedBox(
                width: 28, height: 28,
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(_primary),
                  strokeWidth: 2,
                ),
              ),
            ),
          );
        }
        return _buildGridCard(list[index], index);
      },
    );
  }

  Widget _buildListView(List<dynamic> list) {
    return ListView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: list.length + (_isLoadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == list.length) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(_primary),
              ),
            ),
          );
        }
        return _buildListCard(list[index], index);
      },
    );
  }

  Widget _buildRoleFilterButton() {
    final labels = {
      'all': 'Todos',
      'student': 'Alunos',
      'instructor': 'Instrutores',
    };
    final selected = _roleSubFilter;

    return PopupMenuButton<String>(
      tooltip: 'Filtrar por tipo',
      offset: const Offset(0, 48),
      color: const Color(0xFF161616),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      onSelected: _setRoleSubFilter,
      itemBuilder: (context) => [
        _buildRoleFilterItem('all', 'Todos', Icons.groups_rounded),
        _buildRoleFilterItem('student', 'Alunos', Icons.school_rounded),
        _buildRoleFilterItem('instructor', 'Instrutores', Icons.sports_martial_arts_rounded),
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
              color: selected == 'all' ? Colors.white70 : _primary,
              size: 18,
            ),
            if (selected != 'all') ...[
              const SizedBox(width: 4),
              Text(
                labels[selected] ?? '',
                style: TextStyle(
                  color: _primary,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _buildRoleFilterItem(String value, String label, IconData icon) {
    final isSelected = _roleSubFilter == value;
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(icon, color: isSelected ? _primary : Colors.white54, size: 18),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: isSelected ? _primary : Colors.white70,
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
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
        child: const Icon(Icons.swap_vert_rounded, color: Colors.white70, size: 20),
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
        _buildSortItem('status_late_first', 'Atrasados primeiro', Icons.warning_amber_rounded),
        _buildSortItem('date_desc', 'Mais novos', Icons.calendar_today_rounded),
        _buildSortItem('date_asc', 'Mais antigos', Icons.history_rounded),
      ],
    );
  }

  PopupMenuItem<String> _buildSortItem(String value, String label, IconData icon) {
    final isSelected = _selectedSort == value;
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(icon, color: isSelected ? _primary : Colors.white54, size: 18),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: isSelected ? _primary : Colors.white70,
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}
