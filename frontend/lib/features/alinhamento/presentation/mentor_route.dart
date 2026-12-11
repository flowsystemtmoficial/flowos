import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../data/mentor_launch.dart';
import 'mentor_screen.dart';

Widget buildMentorRoute(BuildContext context, GoRouterState state) {
  final launch = state.extra is MentorLaunch
      ? state.extra as MentorLaunch
      : null;
  return MentorScreen(
    specialist: launch?.specialist,
    initialQuestion: launch?.question,
    marketId: launch?.marketId,
    initialResearchTopic: launch?.researchTopic,
  );
}
