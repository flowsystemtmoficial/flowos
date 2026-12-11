class BusinessDataSource {
  final String id, app, organization, state;
  final DateTime? lastSyncAt;
  final int records, availableSources, unavailableSources;
  BusinessDataSource.fromJson(Map<String, dynamic> json)
    : id = '${json['id'] ?? ''}',
      app = '${json['app'] ?? ''}',
      organization = '${json['organization_name'] ?? ''}',
      state = '${json['state'] ?? 'pending'}',
      lastSyncAt = DateTime.tryParse('${json['last_sync_at']}'),
      records = (json['record_count'] as num?)?.toInt() ?? 0,
      availableSources = (json['available_sources'] as num?)?.toInt() ?? 0,
      unavailableSources = (json['unavailable_sources'] as num?)?.toInt() ?? 0;
  String get label =>
      const {
        'ready': 'Sincronizado',
        'syncing': 'Sincronizando',
        'pending': 'Aguardando primeira importação',
        'revoked': 'Autorização revogada',
        'error': 'Falha na sincronização',
        'unavailable': 'Serviço indisponível',
        'stale': 'Sincronização atrasada',
      }[state] ??
      'Aguardando sincronização';
}
