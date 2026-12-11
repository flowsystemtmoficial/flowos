import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/capsulas.dart';

class CapsulaForm extends ConsumerStatefulWidget {
  const CapsulaForm({super.key});
  @override
  ConsumerState<CapsulaForm> createState() => _CapsulaFormState();
}

class _CapsulaFormState extends ConsumerState<CapsulaForm> {
  final _form = GlobalKey<FormState>();
  final _titulo = TextEditingController(),
      _mensagem = TextEditingController(),
      _video = TextEditingController();
  late DateTime _abertura = _emAnos(2);
  bool _salvando = false;
  DateTime _emAnos(int anos) {
    final hoje = DateTime.now();
    return DateTime(hoje.year + anos, hoje.month, hoje.day);
  }

  @override
  void dispose() {
    _titulo.dispose();
    _mensagem.dispose();
    _video.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _salvando = true);
    try {
      await ref.read(capsulasRepositoryProvider).criar({
        'titulo': _titulo.text,
        'mensagem': _mensagem.text,
        'videoUrl': _video.text,
        'abertura':
            '${_abertura.year.toString().padLeft(4, '0')}-${_abertura.month.toString().padLeft(2, '0')}-${_abertura.day.toString().padLeft(2, '0')}',
      });
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Para meu eu do futuro'),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _titulo,
                maxLength: 255,
                decoration: const InputDecoration(labelText: 'Título'),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Dê um nome à cápsula.' : null,
              ),
              TextFormField(
                controller: _mensagem,
                maxLines: 6,
                maxLength: 20000,
                decoration: const InputDecoration(
                  labelText: 'Mensagem',
                  hintText:
                      'Quem sou hoje? O que espero viver? O que quero lembrar?',
                ),
                validator: (v) =>
                    (v ?? '').trim().isEmpty && _video.text.trim().isEmpty
                    ? 'Escreva uma mensagem ou adicione um vídeo.'
                    : null,
              ),
              TextFormField(
                controller: _video,
                decoration: const InputDecoration(
                  labelText: 'Link do vídeo (opcional)',
                  helperText:
                      'Guarde o vídeo em um serviço onde possa mantê-lo por anos.',
                ),
                validator: (v) {
                  if ((v ?? '').trim().isEmpty) {
                    return null;
                  }
                  final uri = Uri.tryParse(v!.trim());
                  return uri == null ||
                          !['https', 'http'].contains(uri.scheme) ||
                          uri.host.isEmpty ||
                          uri.userInfo.isNotEmpty
                      ? 'Informe um link HTTP ou HTTPS válido.'
                      : null;
                },
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                children: [
                  for (final anos in [2, 3])
                    ActionChip(
                      label: Text('Daqui a $anos anos'),
                      onPressed: _salvando
                          ? null
                          : () => setState(() => _abertura = _emAnos(anos)),
                    ),
                ],
              ),
              TextButton.icon(
                icon: const Icon(Icons.event),
                label: Text(
                  'Abrir em ${_abertura.day}/${_abertura.month}/${_abertura.year}',
                ),
                onPressed: _salvando
                    ? null
                    : () async {
                        final hoje = DateUtils.dateOnly(DateTime.now());
                        final data = await showDatePicker(
                          context: context,
                          initialDate: _abertura,
                          firstDate: hoje.add(const Duration(days: 1)),
                          lastDate: DateTime(hoje.year + 30),
                        );
                        if (data != null && mounted) {
                          setState(() => _abertura = data);
                        }
                      },
              ),
              const Text(
                'Ao selar, a mensagem fica guardada até a data escolhida. Você receberá um lembrete conforme suas configurações do Triforce.',
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _salvando ? null : () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: _salvando ? null : _salvar,
        child: Text(_salvando ? 'Selando…' : 'Selar cápsula'),
      ),
    ],
  );
}
