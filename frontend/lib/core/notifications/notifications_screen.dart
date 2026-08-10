import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/widgets/flow_app_bar_title.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../theme/flow_theme.dart';
// Note: Adapting to flowOS auth/client handling if needed
// import '../auth/auth_provider.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  List<dynamic>? _notifications;
  String? _error;
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _fetchNotifications();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _fetchNotifications() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // For FlowOS, we mock notifications since backend might not have 'notifications:list'
      await Future.delayed(const Duration(seconds: 1));
      
      if (mounted) {
        setState(() {
          _notifications = [
            {
              'title': 'Bem-vindo ao BarberFlow!',
              'message': 'Seu aplicativo foi configurado com sucesso. Comece a agendar seus clientes.',
              '_creationTime': DateTime.now().subtract(const Duration(hours: 2)).millisecondsSinceEpoch,
              'status': 'unread'
            },
            {
              'title': 'Novo Agendamento',
              'message': 'João Silva agendou um Corte Degradê para amanhã às 14:00.',
              '_creationTime': DateTime.now().subtract(const Duration(days: 1)).millisecondsSinceEpoch,
              'status': 'read'
            }
          ];
          _isLoading = false;
        });
        unawaited(_animationController.forward());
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => context.pop(),
        ),
        title: const FlowAppBarTitle(title: 'Notificações', icon: Icons.notifications, gradientColors: [Colors.purpleAccent, Colors.deepPurple]),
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
      ),
      body: Stack(
        children: [
          _isLoading
              ? const Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(FlowTheme.accentCyan),
                  ),
                )
              : _error != null
                  ? _buildErrorState()
                  : (_notifications == null || _notifications!.isEmpty)
                      ? _buildEmptyState()
                      : _buildNotificationsList(),
        ],
      ),
    );
  }

  Widget _buildNotificationsList() {
    return RefreshIndicator(
      onRefresh: _fetchNotifications,
      color: FlowTheme.accentCyan,
      backgroundColor: const Color(0xFF231F1C),
      child: ListView.builder(
        padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + kToolbarHeight + 16, 16, 40),
        itemCount: _notifications!.length,
        itemBuilder: (context, index) {
          final notification = _notifications![index];
          return _buildNotificationItem(notification, index);
        },
      ),
    );
  }

  Widget _buildNotificationItem(dynamic notification, int index) {
    final title = notification['title'] ?? 'Sem título';
    final body = notification['message'] ?? '';
    final createdAt = notification['_creationTime'] != null 
        ? DateTime.fromMillisecondsSinceEpoch(notification['_creationTime'].toInt())
        : DateTime.now();
    final timeStr = DateFormat('dd/MM HH:mm').format(createdAt);
    final isRead = notification['status'] == 'read';

    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        final animationValue = CurvedAnimation(
          parent: _animationController,
          curve: Interval(
            (index * 0.05).clamp(0.0, 1.0),
            ((index * 0.05) + 0.4).clamp(0.0, 1.0),
            curve: Curves.easeOut,
          ),
        ).value;

        return Opacity(
          opacity: animationValue,
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - animationValue)),
            child: child,
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: isRead ? Colors.white.withValues(alpha: 0.03) : FlowTheme.accentCyan.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isRead ? Colors.white.withValues(alpha: 0.06) : FlowTheme.accentCyan.withValues(alpha: 0.2),
            width: 1,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              // Mark as read or open details
            },
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isRead ? Colors.white.withValues(alpha: 0.05) : FlowTheme.accentCyan.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isRead ? Icons.notifications_none_rounded : Icons.notifications_active_rounded,
                      color: isRead ? Colors.white54 : FlowTheme.accentCyan,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: isRead ? FontWeight.w500 : FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            Text(
                              timeStr,
                              style: TextStyle(
                                color: isRead ? Colors.white38 : FlowTheme.accentCyan.withValues(alpha: 0.8),
                                fontSize: 11,
                                fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          body,
                          style: TextStyle(
                            color: isRead ? Colors.white54 : Colors.white70,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.notifications_off_outlined,
              size: 48,
              color: Colors.white.withValues(alpha: 0.2),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Nenhuma notificação',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Você não tem novas atualizações.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 48, color: Colors.redAccent.withValues(alpha: 0.8)),
          const SizedBox(height: 16),
          const Text('Erro ao carregar', style: TextStyle(color: Colors.white, fontSize: 16)),
          const SizedBox(height: 8),
          Text(_error ?? 'Erro desconhecido', style: const TextStyle(color: Colors.white54, fontSize: 12), textAlign: TextAlign.center),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _fetchNotifications,
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Tentar Novamente'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.1),
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
