import 'package:flutter/material.dart';

class FgaMonitorCarousel extends StatelessWidget {
  const FgaMonitorCarousel({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 140,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          _buildMonitorCard(
            context,
            icon: Icons.dns_outlined,
            title: 'Hetzner VPS',
            value: 'Online',
            subtitle: 'CPU: 12% | RAM: 4.2GB',
            color: Colors.greenAccent,
          ),
          const SizedBox(width: 16),
          _buildMonitorCard(
            context,
            icon: Icons.storage_outlined,
            title: 'Supabase DB',
            value: 'Healthy',
            subtitle: 'Latency: 45ms',
            color: Colors.blueAccent,
          ),
          const SizedBox(width: 16),
          _buildMonitorCard(
            context,
            icon: Icons.groups_outlined,
            title: 'Active Clients',
            value: '14',
            subtitle: '+2 this week',
            color: Colors.purpleAccent,
          ),
          const SizedBox(width: 16),
          _buildMonitorCard(
            context,
            icon: Icons.query_stats_outlined,
            title: 'System Load',
            value: 'Normal',
            subtitle: 'No errors reported',
            color: Colors.orangeAccent,
          ),
        ],
      ),
    );
  }

  Widget _buildMonitorCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
    required Color color,
  }) {
    final theme = Theme.of(context);
    final cardColor = const Color(0xFF16161C).withOpacity(0.85);

    return Container(
      width: 220,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withOpacity(0.06),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            value,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: Colors.white.withOpacity(0.5),
            ),
          ),
        ],
      ),
    );
  }
}
