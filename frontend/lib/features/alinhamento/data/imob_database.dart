import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';

/// Tabelas do "Banco de dados" do ImobGrowth (segmento da URL, nome, ícone), na ordem do menu.
/// As chaves são as de `servidor/src/imobgrowth/database.js`; colunas e permissões vêm de lá.
const kImobDbTables = <(String, String, IconData)>[
  ('clientes', 'Clientes', Icons.storefront_rounded),
  ('imoveis', 'Imóveis', Icons.home_work_rounded),
  ('leads', 'Leads dos sites', Icons.person_add_alt_rounded),
  ('chamados', 'Chamados', Icons.support_agent_rounded),
  ('faturas', 'Faturas', Icons.receipt_long_rounded),
  ('funil', 'Funil de vendas', Icons.filter_alt_rounded),
  ('suporte', 'Suporte', Icons.contact_support_rounded),
  ('planos', 'Planos do site', Icons.price_change_outlined),
  ('logins', 'Logins', Icons.key_rounded),
];

Map<String, dynamic> _map(Object? v) => Map<String, dynamic>.from(v as Map);
List<Map<String, dynamic>> _maps(Object? v) => [for (final e in (v as List? ?? const [])) _map(e)];

class ImobDbOption {
  final String value;
  final String label;

  /// Nas relações com imóvel, o cliente dono.
  final String? group;
  const ImobDbOption(this.value, this.label, [this.group]);
}

class ImobDbColumn {
  final String key;
  final String label;
  final String type;
  final bool editable;
  final bool creatable;
  final bool required;
  final List<ImobDbOption> options;

  ImobDbColumn.fromJson(Map<String, dynamic> j)
      : key = '${j['key']}',
        label = '${j['label']}',
        type = '${j['type']}',
        editable = j['editable'] == true,
        creatable = j['creatable'] == true,
        required = j['required'] == true,
        options = [
          for (final o in _maps(j['options']))
            ImobDbOption('${o['value']}', '${o['label'] ?? o['value']}', o['group'] == null ? null : '${o['group']}'),
        ];

  String optionLabel(Object? value) =>
      options.where((o) => o.value == '$value').firstOrNull?.label ?? '${value ?? ''}';
}

class ImobDbRow {
  final String id;
  final String title;

  /// Não pode ser alterada nem excluída (fatura paga).
  final bool locked;
  final List<Object?> cells;

  ImobDbRow.fromJson(Map<String, dynamic> j)
      : id = '${j['id']}',
        title = '${j['title']}',
        locked = j['locked'] == true,
        cells = List<Object?>.from(j['cells'] as List);
}

class ImobDbPage {
  final String label;
  final String? note;

  /// `row`: cria direto na tabela. `tenant`: cadastro de cliente. Nulo: não cria.
  final String? createMode;
  final bool canDelete;
  final int total;
  final int page;
  final int pageSize;
  final List<ImobDbColumn> columns;
  final List<ImobDbRow> rows;

  ImobDbPage.fromJson(Map<String, dynamic> j)
      : label = '${j['label']}',
        note = j['note'] as String?,
        createMode = j['createMode'] as String?,
        canDelete = j['canDelete'] == true,
        total = (j['total'] as num).toInt(),
        page = (j['page'] as num).toInt(),
        pageSize = (j['pageSize'] as num).toInt(),
        columns = [for (final c in _maps(j['columns'])) ImobDbColumn.fromJson(c)],
        rows = [for (final r in _maps(j['rows'])) ImobDbRow.fromJson(r)];
}

class ImobDbDeletePreview {
  final String title;
  final String? blocked;
  final String? warning;
  final String? requireText;
  final List<(String, int)> cascade;

  ImobDbDeletePreview.fromJson(Map<String, dynamic> j)
      : title = '${j['title'] ?? ''}',
        blocked = j['blocked'] as String?,
        warning = j['warning'] as String?,
        requireText = j['requireText'] as String?,
        cascade = [for (final c in _maps(j['cascade'])) ('${c['label']}', (c['count'] as num).toInt())];
}

class ImobDatabaseRepository {
  final ConvexClient _client;
  ImobDatabaseRepository(this._client);

  Future<Map<String, int>> counts() async {
    final res = await _client.query('imob:adminDbTables', {});
    return {for (final t in _maps(res)) '${t['key']}': (t['count'] as num).toInt()};
  }

  Future<ImobDbPage> rows(String table, {String search = '', String? sort, bool desc = false, int page = 0}) async {
    final res = await _client.query('imob:adminDbRows', {
      'table': table,
      'search': search,
      if (sort != null) 'sort': sort,
      'desc': desc,
      'page': page,
    });
    return ImobDbPage.fromJson(_map(res));
  }

  /// Sem [id], cria um registro.
  Future<void> save(String table, Map<String, Object?> values, {String? id}) =>
      _client.mutation('imob:adminDbSave', {'table': table, if (id != null) 'id': id, 'values': values});

  Future<ImobDbDeletePreview> deletePreview(String table, String id) async {
    final res = await _client.query('imob:adminDbDeletePreview', {'table': table, 'id': id});
    return ImobDbDeletePreview.fromJson(_map(res));
  }

  Future<void> delete(String table, String id, String confirm) =>
      _client.mutation('imob:adminDbDelete', {'table': table, 'id': id, 'confirm': confirm});
}

final imobDatabaseRepositoryProvider =
    Provider<ImobDatabaseRepository>((ref) => ImobDatabaseRepository(ref.watch(convexClientProvider)));
