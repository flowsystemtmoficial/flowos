import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:flow_os/core/screens/screen_access_sheet.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/config/app_config.dart';
import '../../../core/utils/url_helper.dart';
import '../data/models/funcionario_model.dart';
import 'providers/grill_employee_detail_provider.dart';
import 'providers/grill_employee_provider.dart';
import 'widgets/grill_page_scaffold.dart';

class GrillEmployeeDetailScreen extends ConsumerStatefulWidget {
  const GrillEmployeeDetailScreen({super.key, required this.funcionario});

  final Funcionario funcionario;

  @override
  ConsumerState<GrillEmployeeDetailScreen> createState() => _GrillEmployeeDetailScreenState();
}

class _GrillEmployeeDetailScreenState extends ConsumerState<GrillEmployeeDetailScreen> {
  final _currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  final _dateFormat = DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');

  Color get _primary => ref.watch(appConfigProvider).primaryColor;

  Funcionario get _funcionario {
    final employees = ref.watch(grillEmployeeProvider).valueOrNull;
    if (employees == null) return widget.funcionario;
    return employees.firstWhere(
      (f) => f.id == widget.funcionario.id,
      orElse: () => widget.funcionario,
    );
  }

  Future<void> _refresh() async {
    ref.invalidate(grillEmployeeDetailProvider(widget.funcionario.id));
    await ref.read(grillEmployeeProvider.notifier).recarregar();
  }

  Future<void> _edit() async {
    await context.pushNamed('grill_editar_funcionario', extra: _funcionario);
    await _refresh();
  }

  Future<void> _delete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF161B22),
        title: const Text('Excluir funcionário', style: TextStyle(color: Colors.white)),
        content: Text(
          'Deseja excluir "${_funcionario.nome}"? Esta ação não pode ser desfeita.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    try {
      await ref.read(grillEmployeeProvider.notifier).removerFuncionario(_funcionario.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Funcionário excluído.'), backgroundColor: Colors.green),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao excluir: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _toggleStatus() async {
    try {
      await ref.read(grillEmployeeProvider.notifier).alternarStatus(_funcionario.id);
      await _refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _copy(String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copiado'), duration: const Duration(seconds: 1)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(grillEmployeeDetailProvider(widget.funcionario.id));
    final employee = _funcionario;
    final roleColor = employee.corCargo.a > 0 ? employee.corCargo : _primary;
    final account = detailAsync.valueOrNull?['authAccount'] as Map?;
    final accountEmail = '${account?['email'] ?? ''}';
    final canSetScreens = ref.watch(currentUserProvider)?.role == 'grill_admin' &&
        accountEmail.isNotEmpty &&
        account?['role'] != 'grill_admin';

    return GrillPageScaffold(
      withFlowBackground: false,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
              ),
            ),
          ),
        ),
        title: Text(
          'Detalhes',
          style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          if (canSetScreens)
            ScreenAccessButton(app: 'grillflow', userEmail: accountEmail, userName: employee.nome, color: Colors.white),
          IconButton(
            tooltip: 'Editar',
            icon: const Icon(Icons.edit_outlined, color: Colors.white),
            onPressed: _edit,
          ),
          IconButton(
            tooltip: 'Excluir',
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
            onPressed: _delete,
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
        onRefresh: _refresh,
        color: _primary,
        backgroundColor: const Color(0xFF09090B),
        child: detailAsync.when(
          loading: () => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
            children: [
              SizedBox(height: MediaQuery.of(context).size.height * 0.25),
              Center(child: CircularProgressIndicator(color: _primary)),
            ],
          ),
          error: (err, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              _buildProfileHeader(employee, roleColor),
              const SizedBox(height: 24),
              _glassCard(
                child: Text('Erro ao carregar detalhes: $err', style: const TextStyle(color: Colors.redAccent)),
              ),
            ],
          ),
          data: (detail) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              _buildProfileHeader(employee, roleColor),
              const SizedBox(height: 20),
              _buildInfoSection(employee, detail),
              if (detail['authAccount'] != null) ...[
                const SizedBox(height: 16),
                _buildAccessSection(Map<String, dynamic>.from(detail['authAccount'] as Map)),
              ],
              if (_isGarcom(employee.cargo) && detail['roleStats']?['garcom'] != null) ...[
                const SizedBox(height: 16),
                _buildGarcomSection(Map<String, dynamic>.from(detail['roleStats']['garcom'] as Map)),
              ],
              if (_isCaixa(employee.cargo) && detail['roleStats']?['caixa'] != null) ...[
                const SizedBox(height: 16),
                _buildCaixaSection(Map<String, dynamic>.from(detail['roleStats']['caixa'] as Map)),
              ],
              const SizedBox(height: 16),
              _buildActionsSection(employee),
            ],
          ),
        ),
      ),
    ),
    );
  }

  Widget _buildProfileHeader(Funcionario employee, Color roleColor) {
    final statusColor = employee.ativo ? Colors.greenAccent : Colors.redAccent;

    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: roleColor.withValues(alpha: 0.35), blurRadius: 24)],
          ),
          child: CircleAvatar(
            radius: 52,
            backgroundColor: roleColor.withValues(alpha: 0.15),
            child: employee.avatarUrl.isNotEmpty
                ? ClipOval(
                    child: Image.network(
                      normalizeUrl(employee.avatarUrl),
                      width: 104,
                      height: 104,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Icon(Icons.person, size: 48, color: roleColor),
                    ),
                  )
                : Icon(Icons.person, size: 48, color: roleColor),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          employee.nome,
          textAlign: TextAlign.center,
          style: GoogleFonts.outfit(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            _badge(employee.cargo.toUpperCase(), roleColor),
            _badge(employee.ativo ? 'ATIVO' : 'INATIVO', statusColor),
          ],
        ),
      ],
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.4),
      ),
    );
  }

  Widget _buildInfoSection(Funcionario employee, Map<String, dynamic> detail) {
    final raw = detail['employee'] as Map<String, dynamic>? ?? {};
    final createdAt = raw['createdAt'] ?? raw['created_at'];
    final updatedAt = raw['updatedAt'] ?? raw['updated_at'];

    return _section(
      title: 'Informações',
      icon: Icons.info_outline,
      child: Column(
        children: [
          _infoRow('Nome', employee.nome),
          _infoRow('Cargo', employee.cargo),
          _infoRow('Status', employee.ativo ? 'Ativo' : 'Inativo'),
          if (createdAt != null)
            _infoRow('Cadastrado em', _formatTimestamp(createdAt)),
          if (updatedAt != null)
            _infoRow('Atualizado em', _formatTimestamp(updatedAt)),
        ],
      ),
    );
  }

  Widget _buildAccessSection(Map<String, dynamic> auth) {
    final roleLabel = _authRoleLabel(auth['role'] as String?);

    return _section(
      title: 'Acesso ao app',
      icon: Icons.vpn_key_outlined,
      child: Column(
        children: [
          _infoRow('Usuário', auth['username']?.toString() ?? '—', copyValue: auth['username']?.toString()),
          _infoRow('E-mail', auth['email']?.toString() ?? '—', copyValue: auth['email']?.toString()),
          _infoRow('Permissão', roleLabel),
          _infoRow('Conta', auth['active'] == true ? 'Ativa' : 'Inativa'),
          if (auth['needsPasswordChange'] == true)
            _infoRow('Senha', 'Troca obrigatória no 1º login'),
        ],
      ),
    );
  }

  Widget _buildGarcomSection(Map<String, dynamic> stats) {
    final mesas = (stats['mesas'] as List<dynamic>? ?? []).cast<Map>();
    final pedidos = (stats['pedidos'] as List<dynamic>? ?? []).cast<Map>();

    return Column(
      children: [
        _section(
          title: 'Operação — Garçom',
          icon: Icons.room_service_outlined,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: _kpiTile('Mesas ativas', '${stats['mesasAtivas'] ?? 0}')),
                  const SizedBox(width: 10),
                  Expanded(child: _kpiTile('Pedidos pendentes', '${stats['pedidosPendentes'] ?? 0}')),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _kpiTile('Total em aberto', _currency.format(stats['totalEmAberto'] ?? 0)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _kpiTile('Taxa estimada', _currency.format(stats['taxaServicoEstimada'] ?? 0)),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (mesas.isNotEmpty) ...[
          const SizedBox(height: 16),
          _section(
            title: 'Mesas atendidas agora',
            icon: Icons.table_restaurant_outlined,
            child: Column(
              children: mesas.map((m) => _mesaTile(m)).toList(),
            ),
          ),
        ],
        if (pedidos.isNotEmpty) ...[
          const SizedBox(height: 16),
          _section(
            title: 'Pedidos em andamento',
            icon: Icons.receipt_long_outlined,
            child: Column(
              children: pedidos.map((p) => _pedidoTile(p)).toList(),
            ),
          ),
        ],
        if (mesas.isEmpty && pedidos.isEmpty) ...[
          const SizedBox(height: 16),
          _glassCard(
            child: const Text(
              'Nenhuma mesa ou pedido ativo no momento.',
              style: TextStyle(color: Colors.white54),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCaixaSection(Map<String, dynamic> stats) {
    return _section(
      title: 'Operação — Caixa (30 dias)',
      icon: Icons.point_of_sale_outlined,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: _kpiTile('Vendas', '${stats['salesCount'] ?? 0}')),
              const SizedBox(width: 10),
              Expanded(child: _kpiTile('Faturamento', _currency.format(stats['total'] ?? 0))),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _kpiTile('Taxas', _currency.format(stats['serviceFees'] ?? 0))),
              const SizedBox(width: 10),
              Expanded(child: _kpiTile('Caixas fechados', '${stats['caixaSessions'] ?? 0}')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionsSection(Funcionario employee) {
    return _section(
      title: 'Ações',
      icon: Icons.tune_outlined,
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _toggleStatus,
          icon: Icon(employee.ativo ? Icons.pause_circle_outline : Icons.play_circle_outline),
          label: Text(employee.ativo ? 'Desativar funcionário' : 'Reativar funcionário'),
          style: OutlinedButton.styleFrom(
            foregroundColor: employee.ativo ? Colors.orangeAccent : Colors.greenAccent,
            side: BorderSide(
              color: employee.ativo ? Colors.orangeAccent.withValues(alpha: 0.5) : Colors.greenAccent.withValues(alpha: 0.5),
            ),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ),
    );
  }

  Widget _section({required String title, required IconData icon, required Widget child}) {
    return _glassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: _primary, size: 18),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _glassCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF09090B).withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF1F2937)),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _kpiTile(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(color: _primary, fontWeight: FontWeight.w800, fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value, {String? copyValue}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(color: Colors.white54, fontSize: 13)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ),
          if (copyValue != null && copyValue.isNotEmpty)
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              icon: const Icon(Icons.copy, color: Colors.white38, size: 16),
              onPressed: () => _copy(label, copyValue),
            ),
        ],
      ),
    );
  }

  Widget _mesaTile(Map mesa) {
    final status = mesa['status']?.toString() ?? '';
    final statusColor = _mesaStatusColor(status);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                '${mesa['tableNumber']}',
                style: TextStyle(color: statusColor, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Mesa ${mesa['tableNumber']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                Text(_mesaStatusLabel(status), style: TextStyle(color: statusColor, fontSize: 12)),
              ],
            ),
          ),
          Text(
            _currency.format(mesa['currentTotal'] ?? 0),
            style: TextStyle(color: _primary, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _pedidoTile(Map pedido) {
    final items = pedido['items'];
    final itemCount = pedido['itemCount'] ?? (items is List ? items.length : 0);
    final createdAt = pedido['createdAt'];

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Mesa ${pedido['tableNumber']}',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              _badge(
                pedido['status']?.toString().toUpperCase() ?? '—',
                pedido['status'] == 'preparando' ? Colors.orangeAccent : Colors.blueAccent,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text('$itemCount item(ns)', style: const TextStyle(color: Colors.white54, fontSize: 12)),
          if (createdAt != null)
            Text(_formatTimestamp(createdAt), style: const TextStyle(color: Colors.white38, fontSize: 11)),
          if (items is List && items.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...items.take(4).map((item) {
              final map = item is Map ? item : {};
              return Text(
                '• ${map['qtd'] ?? 1}x ${map['nome'] ?? 'Item'}',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              );
            }),
            if (items.length > 4)
              Text('+ ${items.length - 4} item(ns)', style: const TextStyle(color: Colors.white38, fontSize: 11)),
          ],
        ],
      ),
    );
  }

  bool _isGarcom(String cargo) {
    final n = cargo.toLowerCase();
    return n.contains('garçom') || n.contains('garcom');
  }

  bool _isCaixa(String cargo) => cargo.toLowerCase().contains('caixa');

  String _authRoleLabel(String? role) {
    switch (role) {
      case 'grill_admin':
        return 'Gerente';
      case 'grill_caixa':
        return 'Caixa';
      case 'grill_cozinheiro':
        return 'Cozinha';
      case 'grill_garcom':
        return 'Garçom';
      default:
        return role ?? '—';
    }
  }

  String _formatTimestamp(dynamic value) {
    if (value == null) return '—';
    if (value is int) return _dateFormat.format(DateTime.fromMillisecondsSinceEpoch(value));
    if (value is String) {
      final parsed = DateTime.tryParse(value);
      if (parsed != null) return _dateFormat.format(parsed);
    }
    return value.toString();
  }

  Color _mesaStatusColor(String status) {
    switch (status) {
      case 'ocupada':
        return const Color(0xFFFFB300);
      case 'fechando':
        return _primary;
      default:
        return Colors.greenAccent;
    }
  }

  String _mesaStatusLabel(String status) {
    switch (status) {
      case 'ocupada':
        return 'Ocupada';
      case 'fechando':
        return 'Pediu conta';
      default:
        return status.isEmpty ? '—' : status;
    }
  }
}
