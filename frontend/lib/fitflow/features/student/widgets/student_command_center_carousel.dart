import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'weekly_goal_card.dart';
import 'graduation_progress.dart';

class StudentCommandCenterCarousel extends ConsumerWidget {
  final double padding;

  const StudentCommandCenterCarousel({
    super.key,
    required this.padding,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      height: 220,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: padding),
        children: [
          // CARD 1: Meta da Semana
          Container(
            width: 320,
            margin: const EdgeInsets.only(right: 16),
            child: const WeeklyGoalCard(),
          ),

          // CARD 2: Graduação
          Container(
            width: 320,
            margin: const EdgeInsets.only(right: 16),
            child: const GraduationProgress(),
          ),
        ],
      ),
    );
  }
}
