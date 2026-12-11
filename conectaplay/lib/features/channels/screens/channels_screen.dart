import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/state_views.dart';
import '../../../data/models/playback_request.dart';
import '../../home/providers/catalog_providers.dart';

class ChannelsScreen extends ConsumerStatefulWidget {
  const ChannelsScreen({super.key});

  @override
  ConsumerState<ChannelsScreen> createState() => _ChannelsScreenState();
}

class _ChannelsScreenState extends ConsumerState<ChannelsScreen> {
  String _selectedCategory = 'Todos';

  @override
  Widget build(BuildContext context) {
    final channelsAsync = ref.watch(channelsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Canais')),
      body: channelsAsync.when(
        loading: () => const LoadingStateView(message: 'Carregando canais...'),
        error: (err, _) => ErrorStateView(
          message: err.toString(),
          onRetry: () => ref.invalidate(channelsProvider),
        ),
        data: (channels) {
          final categories = <String>{
            'Todos',
            ...channels.map((c) => c.category),
          }.toList();

          final filtered = _selectedCategory == 'Todos'
              ? channels
              : channels
                  .where((c) => c.category == _selectedCategory)
                  .toList();

          return Column(
            children: [
              Container(
                margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ConectaColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: ConectaColors.surfaceBorder),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: ConectaColors.accentCyan,
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Canais ilustrativos de demonstração usando vídeos públicos autorizados.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: ConectaColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 40,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final cat = categories[index];
                    return ChoiceChip(
                      label: Text(cat),
                      selected: cat == _selectedCategory,
                      onSelected: (_) => setState(() => _selectedCategory = cat),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: filtered.isEmpty
                    ? const EmptyStateView(
                        icon: Icons.live_tv_outlined,
                        title: 'Nenhum canal nesta categoria',
                        subtitle: 'Escolha outra categoria acima.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final channel = filtered[index];
                          return Card(
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              leading: Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: channel.accentColors,
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(
                                  channel.icon,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                              title: Text(
                                '${channel.number} • ${channel.name}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '${channel.category} — ${channel.currentProgram}',
                                  style: const TextStyle(
                                    color: ConectaColors.textSecondary,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                              trailing: const Icon(
                                Icons.play_circle_filled_rounded,
                                color: ConectaColors.accentCyan,
                                size: 34,
                              ),
                              onTap: () => context.push(
                                '/player',
                                extra: PlaybackRequest(
                                  contentId: channel.id,
                                  title: channel.name,
                                  subtitle:
                                      'Canal ${channel.number} • ${channel.currentProgram}',
                                  videoUrl: channel.streamUrl,
                                  isLive: true,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
