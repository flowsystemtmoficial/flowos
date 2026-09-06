import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

/// In-memory stand-in for sqflite on web (Chrome has no dart:io / SQLite).
class GrillMemoryStore {
  final Map<String, List<Map<String, Object?>>> _tables = {
    'local_tables': [],
    'local_orders': [],
    'local_comandas': [],
    'local_caixa': [],
    'local_cache': [],
    'outbox_mutations': [],
    'sync_state': [],
    'sync_conflicts': [],
  };
  int _conflictId = 1;

  GrillMemoryStore get raw => this;

  Future<void> close() async {}

  Future<T> transaction<T>(
    Future<T> Function(GrillMemoryStore txn) action, {
    bool? exclusive,
  }) {
    return action(this);
  }

  GrillMemoryBatch batch() => GrillMemoryBatch(this);

  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    final row = Map<String, Object?>.from(values);
    if (table == 'sync_conflicts' && row['id'] == null) {
      row['id'] = _conflictId++;
    }
    final list = _tables[table] ??= [];
    if (conflictAlgorithm == ConflictAlgorithm.replace) {
      list.removeWhere((existing) => _samePrimaryKey(table, existing, row));
    } else if (conflictAlgorithm == ConflictAlgorithm.ignore) {
      if (list.any((existing) => _samePrimaryKey(table, existing, row))) {
        return 0;
      }
    }
    list.add(row);
    return 1;
  }

  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    final list = _tables[table] ??= [];
    final before = list.length;
    list.removeWhere((row) => _matches(row, where, whereArgs));
    return before - list.length;
  }

  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    final list = _tables[table] ??= [];
    var count = 0;
    for (var i = 0; i < list.length; i++) {
      if (_matches(list[i], where, whereArgs)) {
        list[i] = {...list[i], ...values};
        count++;
      }
    }
    return count;
  }

  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) async {
    var rows = (_tables[table] ?? [])
        .where((row) => _matches(row, where, whereArgs))
        .map((row) => Map<String, Object?>.from(row))
        .toList();
    if (orderBy != null && orderBy.isNotEmpty) {
      final col = orderBy.split(RegExp(r'\s+')).first;
      final desc = orderBy.toLowerCase().contains('desc');
      rows.sort((a, b) {
        final av = a[col];
        final bv = b[col];
        if (av is num && bv is num) {
          return desc ? bv.compareTo(av) : av.compareTo(bv);
        }
        final cmp = '${av ?? ''}'.compareTo('${bv ?? ''}');
        return desc ? -cmp : cmp;
      });
    }
    if (offset != null && offset > 0) {
      rows = rows.skip(offset).toList();
    }
    if (limit != null) {
      rows = rows.take(limit).toList();
    }
    return rows;
  }

  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async {
    final args = arguments ?? const [];
    if (sql.toUpperCase().contains('COUNT(*)')) {
      final from = RegExp(r'FROM\s+(\w+)', caseSensitive: false).firstMatch(sql);
      final whereMatch = RegExp(r'WHERE\s+(.+)$', caseSensitive: false).firstMatch(sql);
      final table = from?.group(1) ?? 'outbox_mutations';
      final count = (_tables[table] ?? [])
          .where((row) => _matches(row, whereMatch?.group(1), args))
          .length;
      return [
        {'c': count},
      ];
    }
    return const [];
  }

  bool _samePrimaryKey(
    String table,
    Map<String, Object?> a,
    Map<String, Object?> b,
  ) {
    switch (table) {
      case 'local_tables':
        return a['org_slug'] == b['org_slug'] && a['table_number'] == b['table_number'];
      case 'local_cache':
        return a['org_slug'] == b['org_slug'] && a['cache_key'] == b['cache_key'];
      case 'sync_state':
        return a['org_slug'] == b['org_slug'] && a['device_id'] == b['device_id'];
      case 'local_orders':
      case 'local_comandas':
      case 'local_caixa':
        return a['id'] == b['id'];
      case 'outbox_mutations':
        return a['client_mutation_id'] == b['client_mutation_id'];
      default:
        return false;
    }
  }

  bool _matches(Map<String, Object?> row, String? where, List<Object?>? whereArgs) {
    if (where == null || where.trim().isEmpty) return true;
    final args = List<Object?>.from(whereArgs ?? const []);
    var argIndex = 0;

    // Consume placeholders left-to-right so
    // `org_slug = ? AND status IN (?, ?)` binds correctly.
    final parts = where.split(RegExp(r'\s+AND\s+', caseSensitive: false));
    for (final part in parts) {
      final trimmed = part.trim();
      if (trimmed.isEmpty) continue;

      final inMatch = RegExp(
        r'^(\w+)\s+IN\s+\(([^)]+)\)$',
        caseSensitive: false,
      ).firstMatch(trimmed);
      if (inMatch != null) {
        final col = inMatch.group(1)!;
        final placeholders = inMatch.group(2)!.split(',');
        final n = placeholders.length;
        if (argIndex + n > args.length) return false;
        final values = args.sublist(argIndex, argIndex + n).map((e) => '$e').toSet();
        argIndex += n;
        if (!values.contains('${row[col]}')) return false;
        continue;
      }

      final eq = RegExp(r'^(\w+)\s*=\s*\?$').firstMatch(trimmed);
      if (eq != null) {
        if (argIndex >= args.length) return false;
        if ('${row[eq.group(1)]}' != '${args[argIndex]}') return false;
        argIndex++;
        continue;
      }
    }
    return true;
  }
}

class GrillMemoryBatch {
  GrillMemoryBatch(this._store);

  final GrillMemoryStore _store;
  final List<Future<void> Function()> _ops = [];

  void insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) {
    _ops.add(() async {
      await _store.insert(table, values, conflictAlgorithm: conflictAlgorithm);
    });
  }

  void delete(String table, {String? where, List<Object?>? whereArgs}) {
    _ops.add(() async {
      await _store.delete(table, where: where, whereArgs: whereArgs);
    });
  }

  Future<List<Object?>> commit({bool? exclusive, bool? noResult, bool? continueOnError}) async {
    for (final op in _ops) {
      await op();
    }
    return const [];
  }
}
