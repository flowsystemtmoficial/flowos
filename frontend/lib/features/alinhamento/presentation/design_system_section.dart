import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/flow_theme.dart';
import '../../../fitflow/core/theme/app_theme.dart' as fitflow_theme;
import '../data/design_system_io.dart';
import 'alinhamento_theme.dart';
import 'imob_ai_io_dialogs.dart';
import 'imob_export_button.dart';
import 'infra_workspace_config.dart';

const _kBaseTarget = 'base';
const _kSwatches = [
  '0EA5E9', '3B82F6', '8B5CF6', 'EC4899', 'E11D48', 'EF4444', 'FF6B00', 'F59E0B',
  '10B981', '14B8A6', '000000', '0B0C10', '16161C', '1F2833', '9CA3AF', 'FFFFFF',
];

/// Design System das aplicações da infra: base + ajustes por aplicação, com preview.
/// Os apps leem o que for salvo aqui (ver `core/config/dynamic_config_service.dart`).
class DesignSystemSection extends ConsumerStatefulWidget {
  final InfraWorkspaceConfig config;

  /// Tom de voz e personalidade da marca, para o prompt de IA.
  final String brandContext;

  const DesignSystemSection({super.key, required this.config, this.brandContext = ''});

  @override
  ConsumerState<DesignSystemSection> createState() => _DesignSystemState();
}

class _DesignSystemState extends ConsumerState<DesignSystemSection> {
  DesignSystem _system = const DesignSystem();
  String _target = _kBaseTarget;
  String _identityColor = '';
  String? _loadError;
  bool _loading = true;
  bool _saving = false;
  bool _dirty = false;

  /// Recria os campos quando o valor muda por fora (importar, voltar ao padrão, amostra de cor).
  int _revision = 0;

  String get _ecosystem => widget.config.brandEcosystem!;
  List<(String, String)> get _apps => widget.config.designApps;

  DesignTokens get _current => _target == _kBaseTarget ? _system.base : (_system.apps[_target] ?? DesignTokens.empty);

  /// O que o campo vazio herda: a base, quando se está ajustando uma aplicação.
  DesignTokens get _inherited => _target == _kBaseTarget ? DesignTokens.empty : _system.base;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final res = await ref.read(convexClientProvider).query('system:getConfigByEcosystem', {'ecosystem': _ecosystem});
      if (!mounted) return;
      var system = DesignSystem.fromJson(res?['designSystem']);
      final identity = designHex(res?['primaryColor']);
      // Ainda sem nada salvo: começa pela cor da Identidade visual (só vale depois de salvar).
      if (system.isEmpty && identity.isNotEmpty) {
        system = DesignSystem(base: DesignTokens(colors: {'primary': identity}));
      }
      setState(() {
        _system = system;
        _identityColor = identity;
        _loading = false;
        _dirty = false;
        _revision++;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = '$e'.replaceFirst('Exception: ', '');
      });
    }
  }

  void _update(DesignTokens tokens, {bool rebuildFields = false}) {
    setState(() {
      _system = _target == _kBaseTarget
          ? DesignSystem(base: tokens, apps: _system.apps)
          : DesignSystem(base: _system.base, apps: {..._system.apps, _target: tokens});
      _dirty = true;
      if (rebuildFields) _revision++;
    });
  }

  void _setColor(String key, String value, {bool rebuildFields = false}) {
    final hex = designHex(value);
    // Hex pela metade: espera completar antes de mexer no valor.
    if (hex.isEmpty && value.trim().isNotEmpty) return;
    final colors = {..._current.colors};
    if (hex.isEmpty) {
      colors.remove(key);
    } else {
      colors[key] = hex;
    }
    _update(_current.copyWith(colors: colors), rebuildFields: rebuildFields);
  }

  void _setRadius(String key, int? value) {
    final radius = {..._current.radius};
    if (value == null) {
      radius.remove(key);
    } else {
      radius[key] = value;
    }
    _update(_current.copyWith(radius: radius));
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
    ));
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(convexClientProvider).mutation('system:updateDesignSystem', {
        'ecosystem': _ecosystem,
        'designSystem': _system.toJson(),
      });
      if (!mounted) return;
      setState(() => _dirty = false);
      _snack('Design System salvo. Os apps pegam na próxima abertura.');
    } catch (e) {
      _snack('Erro ao salvar: ${'$e'.replaceFirst('Exception: ', '')}', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _import() async {
    final result = await showImobImport<DesignSystemImport>(
      context,
      title: 'Importar Design System da IA',
      parse: DesignSystemImport.parse,
      counts: (v) => v.counts,
    );
    if (result == null || !mounted) return;
    setState(() {
      _system = result.$1.applyTo(_system, replace: result.$2);
      _dirty = true;
      _revision++;
    });
    _snack('Importado. Confira o preview e salve.');
  }

  void _prompt() => showImobPrompt(
        context,
        title: 'Prompt do Design System do ${widget.config.label}',
        onImport: _import,
        prompt: buildDesignSystemPrompt(
          infraName: widget.config.label,
          segment: widget.config.brandSubtitle,
          apps: _apps,
          current: _system,
          identityColor: _identityColor,
          brandContext: widget.brandContext,
        ),
      );

  /// Tema que o app usa hoje, sem Design System.
  ThemeData _codeTheme(String app, String mode) {
    final primary = designColorFromHex(_identityColor) ?? widget.config.accent;
    if (app == 'pdv') {
      // Cores de `grillflow-csharp/.../Themes/Colors.xaml`.
      return const DesignTokens(colors: {
        'primary': 'FF4500',
        'secondary': 'FFB300',
        'background': '0B0C10',
        'surface': '121218',
        'text': 'F5F5F5',
        'textMuted': '9AA0A6',
      }).applyTo(FlowTheme.buildDarkTheme(primaryColor: primary));
    }
    if (widget.config.platformSlug == 'fitflow') {
      return fitflow_theme.AppTheme.buildTheme(primary: primary, secondary: primary);
    }
    return mode == 'light'
        ? FlowTheme.buildLightTheme(primaryColor: primary)
        : FlowTheme.buildDarkTheme(primaryColor: primary);
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.config.accent;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 32),
      Row(children: [
        Icon(Icons.design_services_outlined, color: accent, size: 20),
        const SizedBox(width: 8),
        Text('Design System das aplicações', style: alnText(16, weight: FontWeight.w800)),
      ]),
      const SizedBox(height: 4),
      Text(
        'A base vale para todas as aplicações; cada uma pode ajustar o que precisar. Campo vazio herda. '
        'Cliente com marca própria mantém as cores primária e secundária dele. No ImobGrowth, a cor que o corretor escolheu no perfil vale no lugar da primária.',
        style: alnText(12.5, color: kAlnTextSec),
      ),
      const SizedBox(height: 14),
      if (_loading)
        const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
      else if (_loadError != null)
        Row(children: [
          Expanded(child: Text('Erro ao carregar: $_loadError', style: alnText(12.5, color: Colors.redAccent))),
          TextButton(onPressed: _load, child: const Text('Tentar de novo')),
        ])
      else ...[
        _toolbar(),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, c) {
          // Durante transições o painel chega a ser medido com ~1px de largura.
          if (c.maxWidth < 240) return const SizedBox.shrink();
          if (c.maxWidth >= 900) {
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 5, child: _editor()),
              const SizedBox(width: 18),
              Expanded(flex: 6, child: _preview()),
            ]);
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _editor(),
            const SizedBox(height: 18),
            _preview(),
          ]);
        }),
      ],
    ]);
  }

  Widget _toolbar() => Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SegmentedButton<String>(
          segments: [
            const ButtonSegment(value: _kBaseTarget, label: Text('Base')),
            for (final (key, name) in _apps) ButtonSegment(value: key, label: Text(name)),
          ],
          selected: {_target},
          onSelectionChanged: (s) => setState(() {
            _target = s.first;
            _revision++;
          }),
        ),
        FilledButton.icon(
          onPressed: _saving || !_dirty ? null : _save,
          icon: const Icon(Icons.save_rounded, size: 18),
          label: Text(_saving ? 'Salvando...' : 'Salvar'),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: kImobAiColor, foregroundColor: Colors.black),
          onPressed: _prompt,
          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
          label: const Text('Gerar prompt de IA'),
        ),
        ImobDocExportButton(
          doc: designSystemExport(_system, _apps, label: widget.config.label),
          compact: true,
        ),
        TextButton.icon(
          onPressed: _current.isEmpty ? null : () => _update(DesignTokens.empty, rebuildFields: true),
          icon: const Icon(Icons.restart_alt_rounded, size: 16),
          label: Text(_target == _kBaseTarget ? 'Voltar ao padrão' : 'Herdar tudo da base'),
        ),
      ]);

  Widget _card(String title, Widget child) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: kAlnBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: alnText(13.5, weight: FontWeight.w800)),
          const SizedBox(height: 12),
          child,
        ]),
      );

  String get _emptyLabel => _target == _kBaseTarget ? 'padrão do app' : 'da base';

  Widget _editor() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _card(
          'Modo',
          Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<String>(
              segments: [
                ButtonSegment(value: '', label: Text(_target == _kBaseTarget ? 'Padrão' : 'Herdar')),
                const ButtonSegment(value: 'dark', label: Text('Escuro')),
                const ButtonSegment(value: 'light', label: Text('Claro')),
              ],
              selected: {_current.mode},
              onSelectionChanged: (s) => _update(_current.copyWith(mode: s.first)),
            ),
          ),
        ),
        _card(
          'Cores',
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final (key, label) in kDesignColorKeys) SizedBox(width: 210, child: _colorField(key, label)),
          ]),
        ),
        _card(
          'Fontes',
          Wrap(spacing: 10, runSpacing: 10, children: [
            SizedBox(
              width: 210,
              child: _fontField('Títulos', _current.headingFont, _inherited.headingFont,
                  (v) => _update(_current.copyWith(headingFont: v))),
            ),
            SizedBox(
              width: 210,
              child: _fontField(
                  'Texto', _current.bodyFont, _inherited.bodyFont, (v) => _update(_current.copyWith(bodyFont: v))),
            ),
          ]),
        ),
        _card(
          'Cantos arredondados',
          Column(children: [for (final (key, label) in kDesignRadiusKeys) _radiusRow(key, label)]),
        ),
      ]);

  Widget _colorField(String key, String label) {
    final own = _current.colors[key];
    final shown = designColorFromHex(own ?? _inherited.colors[key]);
    return TextFormField(
      key: ValueKey('$_target-$key-$_revision'),
      initialValue: own ?? '',
      style: alnText(12.5),
      maxLength: 7,
      decoration: InputDecoration(
        labelText: label,
        counterText: '',
        hintText: _inherited.colors[key] ?? _emptyLabel,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        isDense: true,
        prefixIcon: IconButton(
          tooltip: 'Escolher cor',
          onPressed: () => _pickColor(key, label),
          icon: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: shown ?? Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white38),
            ),
          ),
        ),
      ),
      onChanged: (v) => _setColor(key, v),
    );
  }

  Future<void> _pickColor(String key, String label) async {
    final picked = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text(label, style: alnText(15, weight: FontWeight.w800)),
        content: SizedBox(
          width: 320,
          child: Wrap(spacing: 10, runSpacing: 10, children: [
            for (final hex in _kSwatches)
              InkWell(
                onTap: () => Navigator.pop(dialog, hex),
                customBorder: const CircleBorder(),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: designColorFromHex(hex),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white38),
                  ),
                ),
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, ''), child: const Text('Limpar')),
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancelar')),
        ],
      ),
    );
    if (picked != null && mounted) _setColor(key, picked, rebuildFields: true);
  }

  Widget _fontField(String label, String value, String inherited, ValueChanged<String> onChanged) =>
      DropdownButtonFormField<String>(
        key: ValueKey('$_target-$label-$_revision'),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label, isDense: true),
        items: [
          DropdownMenuItem(value: '', child: Text(inherited.isEmpty ? _emptyLabel : '$inherited (da base)')),
          for (final f in kDesignFonts) DropdownMenuItem(value: f, child: Text(f)),
        ],
        onChanged: (v) => onChanged(v ?? ''),
      );

  Widget _radiusRow(String key, String label) {
    final own = _current.radius[key];
    final value = own ?? _inherited.radius[key] ?? (key == 'card' ? 16 : 12);
    return Row(children: [
      SizedBox(width: 72, child: Text(label, style: alnText(12.5))),
      Expanded(
        child: Slider(
          value: value.toDouble(),
          max: 32,
          divisions: 32,
          onChanged: (v) => _setRadius(key, v.round()),
        ),
      ),
      SizedBox(
        width: 96,
        child: Text(own == null ? _emptyLabel : '$own px', style: alnText(11.5, color: kAlnTextSec)),
      ),
      IconButton(
        tooltip: 'Limpar',
        onPressed: own == null ? null : () => _setRadius(key, null),
        icon: const Icon(Icons.close_rounded, size: 16),
      ),
    ]);
  }

  Widget _preview() {
    // Na base, o preview usa a primeira aplicação.
    final app = _target == _kBaseTarget ? _apps.first.$1 : _target;
    final tokens = _system.resolve(app);
    final theme = tokens.applyTo(_codeTheme(app, tokens.mode));
    final scheme = theme.colorScheme;
    final background = tokens.color('background') ??
        (theme.scaffoldBackgroundColor != Colors.transparent
            ? theme.scaffoldBackgroundColor
            : (theme.brightness == Brightness.light ? FlowTheme.backgroundLight : FlowTheme.backgroundDark));
    final text = theme.textTheme.bodyLarge?.color ?? scheme.onSurface;

    double contrast(Color a, Color b) {
      final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
      return x > y ? x / y : y / x;
    }

    final warnings = [
      if (contrast(text, background) < 4.5) 'Texto sobre o fundo com pouco contraste.',
      if (contrast(scheme.onPrimary, scheme.primary) < 4.5) 'Texto sobre a cor primária com pouco contraste.',
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final w in warnings)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            const Icon(Icons.warning_amber_rounded, size: 16, color: Color(0xFFFBBF24)),
            const SizedBox(width: 6),
            Expanded(child: Text(w, style: alnText(12, color: const Color(0xFFFBBF24)))),
          ]),
        ),
      Theme(
        data: theme,
        child: Builder(
          builder: (context) => Material(
            color: background,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: kAlnBorder),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Título da tela', style: theme.textTheme.headlineSmall),
                const SizedBox(height: 4),
                Text('Texto principal de uma tela do app.', style: theme.textTheme.bodyLarge),
                Text('Texto de apoio, legendas e descrições.', style: theme.textTheme.bodyMedium),
                const SizedBox(height: 16),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  ElevatedButton(onPressed: () {}, child: const Text('Principal')),
                  FilledButton(onPressed: () {}, child: const Text('Confirmar')),
                  OutlinedButton(onPressed: () {}, child: const Text('Secundário')),
                  TextButton(onPressed: () {}, child: const Text('Link')),
                ]),
                const SizedBox(height: 16),
                const TextField(decoration: InputDecoration(labelText: 'Campo de texto', hintText: 'Digite aqui')),
                const SizedBox(height: 16),
                Card(
                  child: ListTile(
                    leading: Icon(Icons.star_rounded, color: scheme.primary),
                    title: Text('Cartão', style: theme.textTheme.titleLarge?.copyWith(fontSize: 16)),
                    subtitle: Text('Conteúdo do cartão', style: theme.textTheme.bodyMedium),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final (key, label) in const [('success', 'Sucesso'), ('warning', 'Alerta'), ('danger', 'Erro')])
                    _status(label, tokens.color(key), key),
                ]),
                const SizedBox(height: 12),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final c in [scheme.primary, scheme.secondary, scheme.surface, scheme.outline, background, text])
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: c,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.grey),
                      ),
                    ),
                ]),
              ]),
            ),
          ),
        ),
      ),
      if (app == 'pdv')
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Aproximação: o PDV é um programa Windows. Ele aplica cores, cantos e a fonte do texto (se instalada no '
            'computador). No modo claro, só as cores primária e secundária mudam, porque há fundos escuros fixos.',
            style: alnText(11.5, color: kAlnTextSec),
          ),
        ),
    ]);
  }

  Widget _status(String label, Color? color, String key) {
    final c = color ??
        switch (key) {
          'success' => const Color(0xFF10B981),
          'warning' => const Color(0xFFF59E0B),
          _ => const Color(0xFFEF4444),
        };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(999)),
      child: Text(label, style: alnText(11.5, weight: FontWeight.w700, color: designOnColor(c))),
    );
  }
}
