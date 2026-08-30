import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/widgets/flow_app_bar_title.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../config/app_config.dart';
import '../router/flow_navigation.dart';
import 'notifications_provider.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> with SingleTickerProviderStateMixin {
  bool _isLoading = true;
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
      await ref.read(notificationsProvider.notifier).fetchNotifications();
      await Future.delayed(const Duration(milliseconds: 300));

      if (mounted) {
        setState(() {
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

  Color _secondaryAccent(Color primary) {
    final secondary = Theme.of(context).colorScheme.secondary;
    if (secondary.a > 0 && secondary != primary) return secondary;
    return Color.lerp(primary, Colors.white, 0.25) ?? primary;
  }

  @override
  Widget build(BuildContext context) {
    final notifications = ref.watch(notificationsProvider);
    final primary = ref.watch(appConfigProvider).primaryColor;
    final accent = _secondaryAccent(primary);

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => flowPopOrHome(
            context,
            homeRoute: ref.read(appConfigProvider).initialRoute,
          ),
        ),
        title: FlowAppBarTitle(
          title: 'Notificações',
          icon: Icons.notifications,
          gradientColors: [primary, accent],
        ),
        actions: [
          if (notifications.any((n) => n.status != 'read'))
            IconButton(
              icon: Icon(Icons.done_all_rounded, color: primary, size: 24),
              tooltip: 'Marcar todas como lidas',
              onPressed: () async {
                await ref.read(notificationsProvider.notifier).markAllAsRead();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text(
                        'Todas as notificações marcadas como lidas',
                        style: TextStyle(color: Colors.white),
                      ),
                      backgroundColor: const Color(0xFF1E1E24),
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                }
              },
            ),
        ],
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: primary.withValues(alpha: 0.15),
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
              ? Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(primary),
                  ),
                )
              : _error != null
                  ? _buildErrorState(primary)
                  : notifications.isEmpty
                      ? _buildEmptyState(primary)
                      : _buildNotificationsList(notifications, primary),
        ],
      ),
    );
  }

  Widget _buildNotificationsList(List<AppNotification> notifications, Color primary) {
    return RefreshIndicator(
      onRefresh: _fetchNotifications,
      color: primary,
      backgroundColor: const Color(0xFF231F1C),
      child: ListView.builder(
        padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + kToolbarHeight + 16, 16, 40),
        itemCount: notifications.length,
        itemBuilder: (context, index) {
          final notification = notifications[index];
          return _buildNotificationItem(notification, index, primary);
        },
      ),
    );
  }

  Widget _buildNotificationItem(AppNotification notification, int index, Color primary) {
    final title = notification.title;
    final body = notification.message;
    final createdAt = DateTime.fromMillisecondsSinceEpoch(notification.creationTime);
    final timeStr = DateFormat('dd/MM HH:mm').format(createdAt);
    final isRead = notification.status == 'read';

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
          color: isRead ? Colors.white.withValues(alpha: 0.03) : primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isRead ? Colors.white.withValues(alpha: 0.06) : primary.withValues(alpha: 0.2),
            width: 1,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              ref.read(notificationsProvider.notifier).markAsRead(index);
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
                      color: isRead ? Colors.white.withValues(alpha: 0.05) : primary.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isRead ? Icons.notifications_none_rounded : Icons.notifications_active_rounded,
                      color: isRead ? Colors.white54 : primary,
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
                                color: isRead ? Colors.white38 : primary.withValues(alpha: 0.8),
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

  Widget _buildEmptyState(Color primary) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.06),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.notifications_off_outlined,
              size: 48,
              color: primary.withValues(alpha: 0.35),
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

  Widget _buildErrorState(Color primary) {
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
              backgroundColor: primary.withValues(alpha: 0.15),
              foregroundColor: primary,
            ),
          ),
        ],
      ),
    );
  }
}
