import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'auth_provider.dart' show userContextProvider;

/// Classe utilitária para mapear termos visuais e strings da interface
/// de acordo com o tipo de negócio (barber vs. tattoo).
class BusinessLocalization {
  final String businessType;

  BusinessLocalization(this.businessType);

  bool get isTattoo => businessType == 'tattoo';

  // Termos de profissionais
  String get barberText => isTattoo ? 'Tatuador' : 'Barbeiro';
  String get barbersText => isTattoo ? 'Tatuadores' : 'Barbeiros';
  String get newBarberText => isTattoo ? 'Novo Tatuador' : 'Novo Barbeiro';
  String get registerBarberText => isTattoo ? 'Cadastrar Tatuador' : 'Cadastrar Barbeiro';
  String get teamSubtitle => isTattoo ? 'Tatuadores e profissionais' : 'Escalas, serviços e comissões';
  String get teamDescription => isTattoo ? 'Gerenciamento de tatuadores e membros da equipe' : 'Gerenciamento de barbeiros e membros da equipe';

  // Termos de serviços
  String get haircutText => isTattoo ? 'Tatuagem' : 'Corte';
  String get haircutsText => isTattoo ? 'Tatuagens' : 'Cortes';
  String get beardText => isTattoo ? 'Flash/Piercing' : 'Barba';
  String get newServiceText => isTattoo ? 'Nova Tatuagem/Sessão' : 'Novo Serviço';
  String get serviceHubSubtitle => isTattoo ? 'Gerencie tatuagens, flashes e piercings' : 'Gerencie cortes, barbas e tratamentos';
  String get serviceScreenDescription => isTattoo 
      ? 'Adicione suas tatuagens, flashes e piercings para que os clientes possam agendar.'
      : 'Adicione seus cortes, barbas e tratamentos para que os clientes possam agendar.';

  // Termos de agendamentos e sessões
  String get haircutCompleted => isTattoo ? 'Sessão Concluída' : 'Corte Realizado';
  String get haircutCompletedDescription => isTattoo ? 'Registrar uma sessão retroativa' : 'Registrar um atendimento retroativo';
  String get newAppointmentText => isTattoo ? 'Nova Tatuagem' : 'Novo Agendamento';
  String get calendarSubtitle => isTattoo ? 'Calendário de sessões' : 'Calendário de horários';

  // Títulos e Bibliotecas
  String get libraryOfHaircuts => isTattoo ? 'Biblioteca de Flashes' : 'Biblioteca de Cortes';
  String get catalogSubtitle => isTattoo ? 'Catálogo de designs e preços' : 'Catálogo de cortes e preços';
  String get studioOrBarberShop => isTattoo ? 'Estúdio de Tatuagem' : 'Barbearia';
}

/// Provider global que lê a organização atual e expõe o BusinessLocalization correspondente.
final businessLocalizationProvider = Provider<BusinessLocalization>((ref) {
  final userContext = ref.watch(userContextProvider).value;
  final org = userContext?['organization'] as Map<String, dynamic>?;
  final type = org?['businessType'] as String? ?? 'barber';
  return BusinessLocalization(type);
});
