// Editor de telas: padrão do cliente (sem e-mail) ou ajuste de um usuário.
// O backend decide a camada (suporte ou gestor) pelo cargo de quem está logado.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_service.dart';
import '../network/convex_client.dart';
import 'screen_access.dart';
import 'screen_catalog.dart';

Future<void> showScreenAccessSheet(
  BuildContext context, {
  required String app,
  required String title,
  String orgSlug = '',
  String userEmail = '',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.9,
      child: _ScreenAccessSheet(app: app, title: title, orgSlug: orgSlug, userEmail: userEmail),
    ),
  );
}

/// Botão "Telas" das listas de usuários. Com usuário e cliente, pergunta qual dos dois ajustar.
class ScreenAccessButton extends StatelessWidget {
  final String app;
  final String orgSlug;
  final String orgName;
  final String userEmail;
  final String userName;
  final Color? color;
  const ScreenAccessButton({
    super.key,
    required this.app,
    this.orgSlug = '',
    this.orgName = '',
    this.userEmail = '',
    this.userName = '',
    this.color,
  });

  void _open(BuildContext context, {required bool forUser}) => showScreenAccessSheet(
        context,
        app: app,
        title: 'Telas de ${forUser ? (userName.isEmpty ? userEmail : userName) : (orgName.isEmpty ? orgSlug : orgName)}',
        orgSlug: orgSlug,
        userEmail: forUser ? userEmail : '',
      );

  @override
  Widget build(BuildContext context) {
    final icon = Icon(Icons.tune_rounded, size: 20, color: color);
    if (userEmail.isEmpty || orgSlug.isEmpty) {
      return IconButton(icon: icon, tooltip: 'Telas', onPressed: () => _open(context, forUser: userEmail.isNotEmpty));
    }
    return PopupMenuButton<bool>(
      icon: icon,
      tooltip: 'Telas',
      onSelected: (forUser) => _open(context, forUser: forUser),
      itemBuilder: (_) => const [
        PopupMenuItem(value: true, child: Text('Telas deste usuário')),
        PopupMenuItem(value: false, child: Text('Telas de todo o cliente')),
      ],
    );
  }
}

class _ScreenAccessSheet extends ConsumerStatefulWidget {
  final String app;
  final String title;
  final String orgSlug;
  final String userEmail;
  const _ScreenAccessSheet({required this.app, required this.title, required this.orgSlug, required this.userEmail});

  @override
  ConsumerState<_ScreenAccessSheet> createState() => _ScreenAccessSheetState();
}

class _ScreenAccessSheetState extends ConsumerState<_ScreenAccessSheet> {
  Set<String>? _hidden;
  Set<String> _other = {};
  bool _isManagerLayer = false;
  bool _custom = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Uri _uri([Map<String, String>? query]) =>
      Uri.parse('${ref.read(convexUrlProvider)}/api/screens/config').replace(queryParameters: query);

  Map<String, String> get _headers => {
        'Authorization': 'Bearer ${ref.read(authTokenProvider) ?? ''}',
        'Content-Type': 'application/json',
      };

  Map<String, dynamic> _decode(http.Response res) {
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode != 200) throw '${body['error'] ?? 'HTTP ${res.statusCode}'}';
    return body;
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final body = _decode(await http
          .get(_uri({'app': widget.app, 'orgSlug': widget.orgSlug, 'userEmail': widget.userEmail}), headers: _headers)
          .timeout(const Duration(seconds: 12)));
      if (!mounted) return;
      setState(() {
        _hidden = {for (final k in body['hidden'] as List) '$k'};
        _other = {for (final k in body['other'] as List) '$k'};
        _isManagerLayer = body['layer'] == 'manager';
        _custom = body['custom'] == true;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  /// `inherit` apaga o ajuste e volta ao padrão.
  Future<void> _save({bool inherit = false}) async {
    setState(() => _saving = true);
    try {
      _decode(await http
          .put(
            _uri(),
            headers: _headers,
            body: jsonEncode({
              'app': widget.app,
              'orgSlug': widget.orgSlug,
              'userEmail': widget.userEmail,
              'hidden': inherit ? null : _hidden!.toList(),
            }),
          )
          .timeout(const Duration(seconds: 12)));
      await ref.read(screenAccessProvider.notifier).refresh();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(const SnackBar(content: Text('Telas salvas. Vale no próximo acesso do usuário.')));
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hidden = _hidden;
    final forUser = widget.userEmail.isNotEmpty;
    final groups = <String, List<AppScreen>>{};
    for (final s in kScreenCatalog[widget.app] ?? const <AppScreen>[]) {
      groups.putIfAbsent(s.group, () => []).add(s);
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              Text(
                !forUser
                    ? 'Padrão de todos os usuários deste cliente.'
                    : _custom
                        ? 'Este usuário tem um ajuste próprio.'
                        : 'Este usuário segue o padrão do cliente.',
                style: theme.textTheme.bodySmall,
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                ),
            ],
          ),
        ),
        Expanded(
          child: hidden == null
              ? Center(
                  child: _error == null
                      ? const CircularProgressIndicator()
                      : OutlinedButton(onPressed: _load, child: const Text('Tentar de novo')),
                )
              : ListView(
                  children: [
                    for (final group in groups.entries) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                        child: Text(group.key.toUpperCase(),
                            style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w800)),
                      ),
                      for (final s in group.value) _tile(s, hidden),
                    ],
                  ],
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Row(
            children: [
              if (forUser && _custom)
                TextButton(onPressed: _saving ? null : () => _save(inherit: true), child: const Text('Usar o padrão')),
              const Spacer(),
              FilledButton(
                onPressed: hidden == null || _saving ? null : _save,
                child: Text(_saving ? 'Salvando…' : 'Salvar'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tile(AppScreen screen, Set<String> hidden) {
    // O gestor não religa o que o suporte desligou.
    final locked = _isManagerLayer && _other.contains(screen.key);
    final note = locked
        ? 'Desligada pelo suporte'
        : !_isManagerLayer && _other.contains(screen.key)
            ? 'Desligada pelo gestor'
            : null;
    return SwitchListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      title: Text(screen.label),
      subtitle: note == null ? null : Text(note),
      value: !locked && !hidden.contains(screen.key),
      onChanged: locked
          ? null
          : (on) => setState(() => on ? hidden.remove(screen.key) : hidden.add(screen.key)),
    );
  }
}
