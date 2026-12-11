import 'package:flutter/material.dart';
import '../../data/dashboard_service.dart';
import 'package:flow_os/core/config/app_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class BarberRankingCard extends ConsumerWidget {
  final List<BarberRankingInfo> ranking;

  const BarberRankingCard({
    super.key,
    required this.ranking,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;

    if (ranking.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              "Melhores Barbeiros",
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            TextButton(
              onPressed: () {},
              child: Text(
                "Ver Todos >",
                style: TextStyle(
                  color: Colors.grey[400],
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 240, // Altura do card baseada na proporção da foto da imagem de referência
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: ranking.length,
            itemBuilder: (context, index) {
              final barber = ranking[index];
              return Container(
                width: 170, // Largura fixa do card para formato retrato
                margin: const EdgeInsets.only(right: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F2833).withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Imagem de fundo ou Placeholder Roxo
                      if (barber.imageUrl != null)
                        Image.network(
                          barber.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => _buildPlaceholder(barber.initials, primaryColor),
                        )
                      else
                        _buildPlaceholder(barber.initials, primaryColor),
                      
                      // Gradiente escuro para legibilidade do texto abaixo
                      Positioned(
                        bottom: 0, left: 0, right: 0,
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.8),
                                Colors.black.withValues(alpha: 0.0),
                              ]
                            )
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                barber.name,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    "R\$ ${barber.revenue.toStringAsFixed(0)}",
                                    style: TextStyle(
                                      color: index == 0 ? Colors.amber : Colors.white70,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      Icon(Icons.content_cut, size: 12, color: Colors.grey[400]),
                                      const SizedBox(width: 4),
                                      Text(
                                        "${barber.appointmentsCount}",
                                        style: TextStyle(
                                          color: Colors.grey[400],
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          )
                        )
                      ),
                      
                      // Badge de ranking para o primeiro lugar (opcional para estilo extra)
                      if (index == 0)
                        Positioned(
                          top: 12, left: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.amber.withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.star, size: 14, color: Colors.black87),
                                SizedBox(width: 4),
                                Text(
                                  "Top 1",
                                  style: TextStyle(
                                    color: Colors.black87,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          )
                        )
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPlaceholder(String initials, Color primaryColor) {
    return Container(
      color: const Color(0xFF8E7AB5), // Tom roxo que remete à imagem de referência
      child: Center(
        child: Text(
          initials,
          style: TextStyle(
            fontSize: 48,
            fontWeight: FontWeight.bold,
            color: Colors.white.withValues(alpha: 0.5),
          ),
        ),
      ),
    );
  }
}

