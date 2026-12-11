import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../core/config/client_config.dart';

class RankingCard extends StatelessWidget {
  const RankingCard({super.key});

  @override
  Widget build(BuildContext context) {
    // Mock ranking data
    final ranking = [
      {'name': 'Você', 'classes': 12, 'isMe': true, 'pos': 4},
      {'name': 'Ricardo M.', 'classes': 18, 'isMe': false, 'pos': 1},
      {'name': 'Ana Paula', 'classes': 16, 'isMe': false, 'pos': 2},
      {'name': 'Lucas G.', 'classes': 15, 'isMe': false, 'pos': 3},
    ];

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'RANKING DO MÊS',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.4),
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                  Icon(Icons.emoji_events_outlined, size: 16, color: ClientConfig.secondaryColor),
                ],
              ),
              const SizedBox(height: 16),
              ...ranking.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: (item['pos'] as int) <= 3 
                            ? ClientConfig.secondaryColor.withValues(alpha: 0.15) 
                            : Colors.white.withValues(alpha: 0.05),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          '${item['pos']}',
                          style: TextStyle(
                            color: (item['pos'] as int) <= 3 ? ClientConfig.secondaryColor : Colors.white54,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        item['name'] as String,
                        style: TextStyle(
                          color: item['isMe'] == true ? ClientConfig.primaryColor : Colors.white70,
                          fontWeight: item['isMe'] == true ? FontWeight.bold : FontWeight.normal,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    Text(
                      '${item['classes']} aulas',
                      style: const TextStyle(color: Colors.white38, fontSize: 12),
                    ),
                  ],
                ),
              )),
            ],
          ),
        ),
      ),
    );
  }
}
