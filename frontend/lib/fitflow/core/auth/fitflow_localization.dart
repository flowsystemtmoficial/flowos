import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'auth_provider.dart' show authNotifierProvider;

class FitflowLocalization {
  final String businessType;
  FitflowLocalization(this.businessType);

  bool get isMartialArts => businessType == 'martial_arts';

  // Termos adaptados
  String get appName => isMartialArts ? 'FightFlow' : 'FitFlow';
  String get academyOrCt => isMartialArts ? 'Centro de Treinamento' : 'Academia';
  String get academyOrCtAbbr => isMartialArts ? 'CT' : 'Academia';
  String get modalitiesOrClasses => isMartialArts ? 'Modalidades' : 'Aulas';
  String get modalityOrClass => isMartialArts ? 'Modalidade' : 'Aula';
  String get studentsOrAthletes => isMartialArts ? 'Alunos / Atletas' : 'Alunos';
  String get studentOrAthlete => isMartialArts ? 'Aluno / Atleta' : 'Aluno';
  String get instructorOrMaster => isMartialArts ? 'Mestre / Professor' : 'Instrutor';
  String get instructorsOrMasters => isMartialArts ? 'Mestres / Professores' : 'Instrutores';
  String get registrationOrGraduation => isMartialArts ? 'Matrícula / Graduação' : 'Matrícula';
}

final fitflowLocalizationProvider = Provider<FitflowLocalization>((ref) {
  final authState = ref.watch(authNotifierProvider);
  final type = authState.currentUser?['ctBusinessType'] as String? ?? 'academia';
  return FitflowLocalization(type);
});
