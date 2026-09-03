import 'dart:convert';
import 'dart:typed_data';

bool isRegistrationFieldEmpty(dynamic value) {
  if (value == null) return true;
  return value.toString().trim().isEmpty;
}

List<String> getRegistrationMissingFields(dynamic reg, {String? eventType}) {
  final missing = <String>[];
  final student = reg['student'] as Map<String, dynamic>?;

  final phone = student?['phone']?.toString() ?? '';
  final whatsapp = student?['whatsapp']?.toString() ?? '';
  if (phone.trim().isEmpty && whatsapp.trim().isEmpty) {
    missing.add('Telefone / WhatsApp');
  }

  if (isRegistrationFieldEmpty(reg['weight'])) missing.add('Peso');
  if (isRegistrationFieldEmpty(reg['belt'])) missing.add('Faixa');
  if (isRegistrationFieldEmpty(reg['modality'])) missing.add('Modalidade');
  if (isRegistrationFieldEmpty(reg['academy'])) missing.add('Academia / Equipe');

  final avatarUrl = student?['avatarUrl']?.toString() ?? '';
  if (avatarUrl.trim().isEmpty) missing.add('Foto de perfil');

  if (eventType == 'tournament' && isRegistrationFieldEmpty(student?['birthDate'])) {
    missing.add('Data de nascimento');
  }

  return missing;
}

String formatRegistrationStatusLabel(String? status) {
  switch (status) {
    case 'paid':
      return 'Pago';
    case 'confirmed':
      return 'Confirmado';
    case 'cancelled':
      return 'Cancelado';
    case 'waitlist':
      return 'Lista de espera';
    case 'checked_in':
      return 'Check-in feito';
    case 'pending':
    default:
      return 'Aguardando';
  }
}

String formatPaymentMethodLabel(String? method) {
  switch (method) {
    case 'pix':
      return 'PIX';
    case 'cash':
      return 'Dinheiro';
    case 'card':
      return 'Cartão';
    case 'transfer':
      return 'Transferência';
    default:
      return method?.trim().isNotEmpty == true ? method!.trim() : '';
  }
}

String _formatCents(num cents) {
  final value = cents / 100;
  return 'R\$ ${value.toStringAsFixed(2).replaceAll('.', ',')}';
}

String _csvCell(String? value) {
  final normalized = (value ?? '').replaceAll('\r\n', ' ').replaceAll('\n', ' ').trim();
  if (normalized.contains(';') || normalized.contains('"')) {
    return '"${normalized.replaceAll('"', '""')}"';
  }
  return normalized;
}

String _formatBirthDate(String? raw) {
  if (raw == null || raw.trim().isEmpty) return '';
  final value = raw.trim();
  if (value.length >= 10 && value[4] == '-' && value[7] == '-') {
    return '${value.substring(8, 10)}/${value.substring(5, 7)}/${value.substring(0, 4)}';
  }
  return value;
}

String _sanitizeFileName(String input) {
  final sanitized = input
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'_+'), '_')
      .replaceAll(RegExp(r'^_|_$'), '');
  return sanitized.isEmpty ? 'evento' : sanitized;
}

Uint8List buildEventRegistrationsCsvBytes({
  required List<dynamic> registrations,
  String? eventType,
}) {
  const bom = [0xEF, 0xBB, 0xBF];
  final buffer = StringBuffer();

  buffer.writeln([
    'Nome',
    'E-mail',
    'Telefone',
    'WhatsApp',
    'Data de nascimento',
    'Academia / Equipe',
    'Faixa',
    'Peso (kg)',
    'Modalidade',
    'Observações',
    'Lote',
    'Valor',
    'Status inscrição',
    'Pagamento',
    'Método de pagamento',
    'Pendências',
    'Tem foto',
  ].map(_csvCell).join(';'));

  for (final reg in registrations) {
    final student = reg['student'] as Map<String, dynamic>?;
    final priceLot = reg['priceLot'] as Map<String, dynamic>?;
    final payment = reg['payment'] as Map<String, dynamic>?;
    final isPaid = reg['isPaid'] == true;
    final missing = getRegistrationMissingFields(reg, eventType: eventType);
    final avatarUrl = student?['avatarUrl']?.toString() ?? '';

    final lotPriceCents = (priceLot?['priceCents'] as num?) ??
        (payment?['expectedAmount'] as num?) ??
        (reg['pricePaidCents'] as num?) ??
        0;

    buffer.writeln([
      student?['name'],
      student?['email'],
      student?['phone'],
      student?['whatsapp'],
      _formatBirthDate(student?['birthDate']?.toString()),
      reg['academy'],
      reg['belt'],
      reg['weight'],
      reg['modality'],
      reg['notes'],
      priceLot?['name'],
      lotPriceCents > 0 ? _formatCents(lotPriceCents) : '',
      formatRegistrationStatusLabel(reg['status']?.toString()),
      isPaid ? 'Pago' : 'Pendente',
      isPaid ? formatPaymentMethodLabel(payment?['paymentMethod']?.toString()) : '',
      missing.join(' | '),
      avatarUrl.trim().isNotEmpty ? 'Sim' : 'Não',
    ].map((value) => _csvCell(value?.toString())).join(';'));
  }

  return Uint8List.fromList([...bom, ...utf8.encode(buffer.toString())]);
}

String buildEventRegistrationsFileName(String eventTitle, {String? scopeLabel}) {
  final now = DateTime.now();
  final stamp =
      '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
  final scope = scopeLabel != null && scopeLabel.trim().isNotEmpty
      ? '_${_sanitizeFileName(scopeLabel)}'
      : '';
  return 'inscritos_${_sanitizeFileName(eventTitle)}${scope}_$stamp.csv';
}
