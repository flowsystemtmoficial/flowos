import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/auth/grill_operator_store.dart';
import '../../../core/config/app_config.dart';
import '../../../core/utils/url_helper.dart';

/// Tela inicial do GrillFlow: o garçom toca no próprio card e digita o PIN, como no PDV.
class GrillOperatorPicker extends ConsumerStatefulWidget {
  const GrillOperatorPicker({super.key, required this.orgSlug, required this.onUseEmail});

  final String orgSlug;
  final VoidCallback onUseEmail;

  @override
  ConsumerState<GrillOperatorPicker> createState() => _GrillOperatorPickerState();
}

class _GrillOperatorPickerState extends ConsumerState<GrillOperatorPicker> {
  final _store = GrillOperatorStore();
  List<Map<String, dynamic>> _staff = [];
  Map<String, GrillOperator> _cards = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cards = await _store.cards();
    var staff = await _store.cachedStaff(widget.orgSlug);
    if (mounted && staff.isNotEmpty) {
      setState(() {
        _staff = staff;
        _cards = cards;
        _loading = false;
      });
    }
    try {
      staff = await ref.read(authServiceProvider).grillStaff(widget.orgSlug);
      await _store.cacheStaff(widget.orgSlug, staff);
    } catch (_) {
      // Sem internet: vale a lista guardada.
    }
    if (mounted) {
      setState(() {
        _staff = staff;
        _cards = cards;
        _loading = false;
      });
    }
  }

  Future<void> _open(Map<String, dynamic> waiter) async {
    final id = '${waiter['id']}';
    final card = (await _store.cards())[id];
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF12151C),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => card != null && card.canUsePin
          ? _PinSheet(waiter: waiter, card: card, orgSlug: widget.orgSlug)
          : _PasswordSheet(waiter: waiter, orgSlug: widget.orgSlug),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    return Scaffold(
      backgroundColor: const Color(0xFF09090B),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 32),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                config.appName,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 6),
            const Text('Quem vai entrar?', style: TextStyle(color: Colors.white60, fontSize: 15)),
            const SizedBox(height: 24),
            Expanded(
              child: _loading
                  ? Center(child: CircularProgressIndicator(color: config.primaryColor))
                  : _staff.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Não encontrei os garçons.\nConfira a internet ou entre com o e-mail.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.white60, height: 1.5),
                              ),
                              const SizedBox(height: 12),
                              TextButton(onPressed: _load, child: const Text('Tentar de novo')),
                            ],
                          ),
                        )
                      : GridView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 170,
                            mainAxisExtent: 150,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                          ),
                          itemCount: _staff.length,
                          itemBuilder: (context, index) {
                            final waiter = _staff[index];
                            final hasPin = _cards['${waiter['id']}']?.canUsePin ?? false;
                            return Material(
                              color: Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(18),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(18),
                                onTap: () => _open(waiter),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    _Avatar(waiter: waiter, size: 64),
                                    const SizedBox(height: 10),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 8),
                                      child: Text(
                                        '${waiter['nome']}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      hasPin ? 'PIN' : 'Senha',
                                      style: const TextStyle(color: Colors.white38, fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
            TextButton(
              onPressed: widget.onUseEmail,
              child: const Text('Entrar com e-mail', style: TextStyle(color: Colors.white70)),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.waiter, required this.size});

  final Map<String, dynamic> waiter;
  final double size;

  @override
  Widget build(BuildContext context) {
    final url = normalizeUrl(waiter['avatarUrl'] as String?);
    final name = '${waiter['nome']}'.trim();
    final initial = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      color: Colors.white12,
      child: Text(
        name.isEmpty ? '?' : name[0].toUpperCase(),
        style: TextStyle(color: Colors.white, fontSize: size * 0.4, fontWeight: FontWeight.w800),
      ),
    );
    return ClipOval(
      child: url.isEmpty || url.contains('i.pravatar.cc')
          ? initial
          : Image.network(url, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => initial),
    );
  }
}

/// Primeira vez do garçom neste aparelho: senha da conta e PIN novo.
class _PasswordSheet extends ConsumerStatefulWidget {
  const _PasswordSheet({required this.waiter, required this.orgSlug});

  final Map<String, dynamic> waiter;
  final String orgSlug;

  @override
  ConsumerState<_PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends ConsumerState<_PasswordSheet> {
  final _password = TextEditingController();
  final _pin = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (_password.text.isEmpty || _pin.text.length < 4) {
      setState(() => _error = 'Digite a senha e um PIN de 4 a 6 números.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    // O login troca a tela: o que for preciso depois dele é pego antes.
    final navigator = Navigator.of(context);
    try {
      await ref.read(authStateProvider.notifier).login(
            '',
            _password.text,
            staffId: '${widget.waiter['id']}',
            staffOrg: widget.orgSlug,
            pin: _pin.text,
          );
      if (navigator.mounted && mounted) navigator.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e is AuthException ? e.message : 'Não foi possível entrar: $e';
      });
    }
  }

  InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white60),
        counterText: '',
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.06),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      );

  @override
  Widget build(BuildContext context) {
    final primary = ref.watch(appConfigProvider).primaryColor;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Avatar(waiter: widget.waiter, size: 64),
            const SizedBox(height: 10),
            Text(
              '${widget.waiter['nome']}',
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'Entre com a senha uma vez e crie o PIN deste aparelho.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white60, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _password,
              obscureText: true,
              autofocus: true,
              textInputAction: TextInputAction.next,
              style: const TextStyle(color: Colors.white),
              decoration: _decoration('Senha'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _pin,
              obscureText: true,
              maxLength: 6,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onSubmitted: (_) => _submit(),
              style: const TextStyle(color: Colors.white),
              decoration: _decoration('PIN novo (4 a 6 números)'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.redAccent)),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _submit,
              style: FilledButton.styleFrom(backgroundColor: primary, minimumSize: const Size.fromHeight(50)),
              child: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Entrar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Teclado numérico do PIN.
class _PinSheet extends ConsumerStatefulWidget {
  const _PinSheet({required this.waiter, required this.card, required this.orgSlug});

  final Map<String, dynamic> waiter;
  final GrillOperator card;
  final String orgSlug;

  @override
  ConsumerState<_PinSheet> createState() => _PinSheetState();
}

class _PinSheetState extends ConsumerState<_PinSheet> {
  String _pin = '';
  String? _error;
  bool _busy = false;
  bool _needsPassword = false;

  Future<void> _submit() async {
    if (_busy || _pin.length < 4) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final store = GrillOperatorStore();
    final auth = ref.read(authStateProvider.notifier);
    final ok = await store.checkPin(widget.card, _pin);
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _busy = false;
        _pin = '';
        _needsPassword = !widget.card.canUsePin;
        _error = 'PIN errado.';
      });
      return;
    }
    final navigator = Navigator.of(context);
    final entered = await auth.enterAsOperator(widget.card);
    if (entered) {
      if (mounted) navigator.pop();
      return;
    }
    await auth.switchOperator();
    if (mounted) {
      setState(() {
        _busy = false;
        _needsPassword = true;
      });
    }
  }

  void _type(String digit) {
    if (!_busy && _pin.length < 6) setState(() => _pin += digit);
  }

  Widget _key(Widget child, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.all(5),
        child: Material(
          color: Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: SizedBox(width: 80, height: 56, child: Center(child: child)),
          ),
        ),
      );

  Widget _digit(String d) => _key(
        Text(d, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w600)),
        () => _type(d),
      );

  @override
  Widget build(BuildContext context) {
    if (_needsPassword) return _PasswordSheet(waiter: widget.waiter, orgSlug: widget.orgSlug);
    final primary = ref.watch(appConfigProvider).primaryColor;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Avatar(waiter: widget.waiter, size: 64),
            const SizedBox(height: 10),
            Text(
              '${widget.waiter['nome']}',
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            Text(
              _pin.isEmpty ? 'Digite o PIN' : '●  ' * _pin.length,
              style: TextStyle(color: _pin.isEmpty ? Colors.white38 : primary, fontSize: 18),
            ),
            SizedBox(
              height: 24,
              child: _error == null ? null : Text(_error!, style: const TextStyle(color: Colors.redAccent)),
            ),
            for (final row in const [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9'],
            ])
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (final d in row) _digit(d)]),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _key(const Icon(Icons.backspace_outlined, color: Colors.white70), () {
                  if (!_busy && _pin.isNotEmpty) setState(() => _pin = _pin.substring(0, _pin.length - 1));
                }),
                _digit('0'),
                _key(
                  _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Icon(Icons.check, color: primary),
                  _submit,
                ),
              ],
            ),
            TextButton(
              onPressed: () => setState(() => _needsPassword = true),
              child: const Text('Entrar com a senha', style: TextStyle(color: Colors.white60)),
            ),
          ],
        ),
      ),
    );
  }
}
