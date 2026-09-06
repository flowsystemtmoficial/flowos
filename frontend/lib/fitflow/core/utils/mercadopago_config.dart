/// True se o CT do membro tem Mercado Pago conectado (token na org).
bool isMercadoPagoConfiguredFromMember(Map? member) {
  final ct = member?['ct'];
  if (ct is Map) return ct['mercadopagoConfigured'] == true;
  return false;
}

/// Aceita resposta bruta de `members:getMe` ou o mapa `member`.
bool isMercadoPagoConfiguredFromGetMe(Map? getMeOrMember) {
  if (getMeOrMember == null) return false;
  if (getMeOrMember['ct'] is Map) {
    return isMercadoPagoConfiguredFromMember(getMeOrMember);
  }
  final member = getMeOrMember['member'];
  if (member is Map) return isMercadoPagoConfiguredFromMember(member);
  return false;
}
