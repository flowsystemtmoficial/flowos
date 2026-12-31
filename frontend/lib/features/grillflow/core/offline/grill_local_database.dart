import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'grill_memory_store.dart';

/// SQLite local store for GrillFlow offline-first operations.
class GrillLocalDatabase {
  GrillLocalDatabase._(this._db) : _memory = null;
  GrillLocalDatabase._web(this._memory) : _db = null;

  final Database? _db;
  final GrillMemoryStore? _memory;
  static GrillLocalDatabase? _instance;

  dynamic get _store => _db ?? _memory!;

  static Future<GrillLocalDatabase> open() async {
    if (_instance != null) return _instance!;
    if (kIsWeb) {
      _instance = GrillLocalDatabase._web(GrillMemoryStore());
      return _instance!;
    }
    if (defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, 'grillflow_offline.db');
    final db = await openDatabase(
      path,
      version: 3,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE local_comandas ADD COLUMN table_number INTEGER');
        }
        if (oldVersion < 3) {
          await db.execute('ALTER TABLE outbox_mutations ADD COLUMN operator_email TEXT');
        }
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE local_tables (
            org_slug TEXT NOT NULL,
            table_number INTEGER NOT NULL,
            id TEXT,
            status TEXT NOT NULL DEFAULT 'livre',
            current_total REAL NOT NULL DEFAULT 0,
            waiter_name TEXT,
            version INTEGER NOT NULL DEFAULT 0,
            updated_at TEXT NOT NULL,
            PRIMARY KEY (org_slug, table_number)
          )
        ''');
        await db.execute('''
          CREATE TABLE local_orders (
            id TEXT PRIMARY KEY,
            org_slug TEXT NOT NULL,
            table_number INTEGER NOT NULL,
            items_json TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'preparando',
            created_at TEXT NOT NULL,
            is_local_only INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE local_comandas (
            id TEXT PRIMARY KEY,
            org_slug TEXT NOT NULL,
            comanda_number INTEGER NOT NULL,
            status TEXT NOT NULL,
            customer_name TEXT,
            customer_id TEXT,
            table_number INTEGER,
            current_total REAL NOT NULL DEFAULT 0,
            opened_by TEXT,
            orders_json TEXT NOT NULL DEFAULT '[]',
            updated_at TEXT NOT NULL,
            is_local_only INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE local_caixa (
            id TEXT PRIMARY KEY,
            org_slug TEXT NOT NULL,
            status TEXT NOT NULL,
            opened_by TEXT,
            initial_balance REAL NOT NULL DEFAULT 0,
            current_balance REAL NOT NULL DEFAULT 0,
            opened_at TEXT,
            updated_at TEXT NOT NULL,
            is_local_only INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE local_cache (
            org_slug TEXT NOT NULL,
            cache_key TEXT NOT NULL,
            json_payload TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            PRIMARY KEY (org_slug, cache_key)
          )
        ''');
        await db.execute('''
          CREATE TABLE outbox_mutations (
            client_mutation_id TEXT PRIMARY KEY,
            org_slug TEXT NOT NULL,
            device_id TEXT NOT NULL,
            path TEXT NOT NULL,
            args_json TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'pending',
            last_error TEXT,
            created_at TEXT NOT NULL,
            synced_at TEXT,
            operator_email TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE sync_state (
            org_slug TEXT NOT NULL,
            device_id TEXT NOT NULL,
            last_pull_at TEXT,
            last_cursor TEXT,
            pending_count INTEGER NOT NULL DEFAULT 0,
            PRIMARY KEY (org_slug, device_id)
          )
        ''');
        await db.execute('''
          CREATE TABLE sync_conflicts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            org_slug TEXT NOT NULL,
            entity_type TEXT NOT NULL,
            entity_id TEXT NOT NULL,
            local_json TEXT NOT NULL,
            server_json TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'open',
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_outbox_pending ON outbox_mutations(org_slug, status)',
        );
        await db.execute(
          'CREATE INDEX idx_orders_table ON local_orders(org_slug, table_number, status)',
        );
      },
    );
    _instance = GrillLocalDatabase._(db);
    return _instance!;
  }

  static Future<void> closeDb() async {
    await _instance?._db?.close();
    _instance = null;
  }

  dynamic get raw => _store;

  Future<void> setCache(String orgSlug, String key, dynamic value) async {
    await _store.insert(
      'local_cache',
      {
        'org_slug': orgSlug,
        'cache_key': key,
        'json_payload': jsonEncode(value),
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<dynamic> getCache(String orgSlug, String key) async {
    final rows = await _store.query(
      'local_cache',
      where: 'org_slug = ? AND cache_key = ?',
      whereArgs: [orgSlug, key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return jsonDecode(rows.first['json_payload'] as String);
  }

  Stream<int> watchPendingOutboxCount(String orgSlug) async* {
    yield await countPendingOutbox(orgSlug);
    yield* Stream.periodic(const Duration(seconds: 2), (_) async {
      return countPendingOutbox(orgSlug);
    }).asyncMap((future) => future);
  }

  Future<int> countPendingOutbox(String orgSlug) async {
    final result = await _store.rawQuery(
      'SELECT COUNT(*) as c FROM outbox_mutations WHERE org_slug = ? AND status = ?',
      [orgSlug, 'pending'],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<List<Map<String, dynamic>>> getTables(String orgSlug) async {
    return _store.query(
      'local_tables',
      where: 'org_slug = ?',
      whereArgs: [orgSlug],
      orderBy: 'table_number ASC',
    );
  }

  Future<List<Map<String, dynamic>>> getActiveOrders(String orgSlug) async {
    return _store.query(
      'local_orders',
      where: 'org_slug = ? AND status IN (?, ?)',
      whereArgs: [orgSlug, 'preparando', 'entregue'],
      orderBy: 'created_at ASC',
    );
  }

  Future<Map<String, dynamic>?> getOpenCaixa(String orgSlug) async {
    final rows = await _store.query(
      'local_caixa',
      where: 'org_slug = ? AND status = ?',
      whereArgs: [orgSlug, 'aberto'],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<List<Map<String, dynamic>>> getOpenComandas(String orgSlug) async {
    return _store.query(
      'local_comandas',
      where: 'org_slug = ? AND status = ?',
      whereArgs: [orgSlug, 'aberta'],
      orderBy: 'comanda_number ASC',
    );
  }

  Future<void> upsertTable(String orgSlug, Map<String, dynamic> table) async {
    await _store.insert(
      'local_tables',
      {
        'org_slug': orgSlug,
        'table_number': table['tableNumber'],
        'id': table['id'] ?? table['_id'],
        'status': table['status'] ?? 'livre',
        'current_total': _toDouble(table['currentTotal']),
        'waiter_name': table['waiterName'],
        'version': table['version'] ?? 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Muda só a situação, sem apagar total e garçom da mesa.
  Future<void> setTableStatus(String orgSlug, int tableNumber, String status) async {
    await _store.update(
      'local_tables',
      {'status': status, 'updated_at': DateTime.now().toIso8601String()},
      where: 'org_slug = ? AND table_number = ?',
      whereArgs: [orgSlug, tableNumber],
    );
  }

  Future<void> replaceTablesFromServer(
    String orgSlug,
    List<Map<String, dynamic>> tables,
  ) async {
    final batch = _store.batch();
    // A lista do servidor é completa: mesa que só existe aqui (abertura recusada) some.
    batch.delete('local_tables', where: 'org_slug = ?', whereArgs: [orgSlug]);
    for (final table in tables) {
      batch.insert(
        'local_tables',
        {
          'org_slug': orgSlug,
          'table_number': table['tableNumber'],
          'id': table['id'] ?? table['_id'],
          'status': table['status'] ?? 'livre',
          'current_total': _toDouble(table['currentTotal']),
          'waiter_name': table['waiterName'],
          'version': table['version'] ?? 0,
          'updated_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> replaceOrdersFromServer(
    String orgSlug,
    List<Map<String, dynamic>> orders,
  ) async {
    final batch = _store.batch();
    batch.delete('local_orders', where: 'org_slug = ?', whereArgs: [orgSlug]);
    for (final order in orders) {
      batch.insert('local_orders', {
        'id': order['id'] ?? order['_id'],
        'org_slug': orgSlug,
        'table_number': order['tableNumber'],
        'items_json': jsonEncode(order['items'] ?? []),
        'status': order['status'] ?? 'preparando',
        'created_at': _msToIso(order['createdAt']),
        'is_local_only': 0,
      });
    }
    await batch.commit(noResult: true);
  }

  Future<void> replaceComandasFromServer(
    String orgSlug,
    List<Map<String, dynamic>> comandas,
  ) async {
    final batch = _store.batch();
    batch.delete('local_comandas', where: 'org_slug = ?', whereArgs: [orgSlug]);
    for (final c in comandas) {
      batch.insert('local_comandas', {
        'id': c['id'] ?? c['_id'],
        'org_slug': orgSlug,
        'comanda_number': c['comandaNumber'],
        'status': c['status'] ?? 'aberta',
        'customer_name': c['customerName'],
        'customer_id': c['customerId'],
        'table_number': c['tableNumber'],
        'current_total': _toDouble(c['currentTotal']),
        'opened_by': c['openedBy'],
        'orders_json': jsonEncode(c['orders'] ?? []),
        'updated_at': DateTime.now().toIso8601String(),
        'is_local_only': 0,
      });
    }
    await batch.commit(noResult: true);
  }

  static double _toDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }

  Future<void> upsertCaixa(String orgSlug, Map<String, dynamic>? caixa) async {
    await _store.transaction((txn) async {
      await txn.delete('local_caixa', where: 'org_slug = ?', whereArgs: [orgSlug]);
      if (caixa == null) return;
      final id = caixa['id'] ?? caixa['_id'];
      if (id == null) return;
      await txn.insert('local_caixa', {
        'id': id.toString(),
        'org_slug': orgSlug,
        'status': caixa['status'] ?? caixa['Status'] ?? 'aberto',
        'opened_by': caixa['openedBy'] ?? caixa['opened_by'],
        'initial_balance': _toDouble(caixa['initialBalance'] ?? caixa['initial_balance']),
        'current_balance': _toDouble(caixa['currentBalance'] ?? caixa['current_balance']),
        'opened_at': _msToIso(caixa['openedAt'] ?? caixa['opened_at']),
        'updated_at': DateTime.now().toIso8601String(),
        'is_local_only': 0,
      });
    });
  }

  Future<void> enqueueOutbox({
    required String clientMutationId,
    required String orgSlug,
    required String deviceId,
    required String path,
    required Map<String, dynamic> args,
    String? operatorEmail,
  }) async {
    await _store.insert(
      'outbox_mutations',
      {
        'client_mutation_id': clientMutationId,
        'org_slug': orgSlug,
        'device_id': deviceId,
        'path': path,
        'args_json': jsonEncode(args),
        'status': 'pending',
        'created_at': DateTime.now().toIso8601String(),
        'operator_email': operatorEmail,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<List<Map<String, dynamic>>> pendingOutbox(String orgSlug) async {
    return _store.query(
      'outbox_mutations',
      where: 'org_slug = ? AND status = ?',
      whereArgs: [orgSlug, 'pending'],
      orderBy: 'created_at ASC',
    );
  }

  Future<List<Map<String, dynamic>>> failedOutbox(String orgSlug) async {
    return _store.query(
      'outbox_mutations',
      where: 'org_slug = ? AND status = ?',
      whereArgs: [orgSlug, 'failed'],
      orderBy: 'created_at ASC',
    );
  }

  /// Sai da fila e do aviso, mas a linha fica no aparelho como registro.
  Future<void> discardOutbox(String clientMutationId) async {
    await _store.update(
      'outbox_mutations',
      {'status': 'discarded'},
      where: 'client_mutation_id = ?',
      whereArgs: [clientMutationId],
    );
  }

  /// Devolve uma operação recusada para a fila, com o mesmo id e a hora original.
  Future<void> retryOutbox(String clientMutationId) async {
    await _store.update(
      'outbox_mutations',
      {'status': 'pending', 'last_error': null},
      where: 'client_mutation_id = ? AND status = ?',
      whereArgs: [clientMutationId, 'failed'],
    );
  }

  Future<void> markOutboxSynced(String clientMutationId) async {
    await _store.update(
      'outbox_mutations',
      {
        'status': 'synced',
        'synced_at': DateTime.now().toIso8601String(),
      },
      where: 'client_mutation_id = ?',
      whereArgs: [clientMutationId],
    );
  }

  Future<void> markOutboxFailed(String clientMutationId, String error) async {
    await _store.update(
      'outbox_mutations',
      {'last_error': error, 'status': 'failed'},
      where: 'client_mutation_id = ?',
      whereArgs: [clientMutationId],
    );
  }

  Future<void> setSyncCursor(
    String orgSlug,
    String deviceId, {
    String? cursor,
    DateTime? pullAt,
  }) async {
    await _store.insert(
      'sync_state',
      {
        'org_slug': orgSlug,
        'device_id': deviceId,
        'last_cursor': cursor,
        'last_pull_at': pullAt?.toIso8601String(),
        'pending_count': await countPendingOutbox(orgSlug),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, dynamic>?> getSyncState(String orgSlug, String deviceId) async {
    final rows = await _store.query(
      'sync_state',
      where: 'org_slug = ? AND device_id = ?',
      whereArgs: [orgSlug, deviceId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  String _msToIso(dynamic value) {
    if (value == null) return DateTime.now().toIso8601String();
    if (value is String) return value;
    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch(value.toInt()).toIso8601String();
    }
    return DateTime.now().toIso8601String();
  }
}
