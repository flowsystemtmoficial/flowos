import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/imobgrowth/data/imob_erp.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_person_dialog.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

class _Owner {
  String? personId;
  final TextEditingController share;
  _Owner(String initial) : share = TextEditingController(text: initial);
}

class ErpContractFormScreen extends ConsumerStatefulWidget {
  const ErpContractFormScreen({super.key});

  @override
  ConsumerState<ErpContractFormScreen> createState() => _ErpContractFormScreenState();
}

class _ErpContractFormScreenState extends ConsumerState<ErpContractFormScreen> {
  final _rent = TextEditingController();
  final _condo = TextEditingController();
  final _iptu = TextEditingController();
  final _term = TextEditingController(text: '30');
  final _dueDay = TextEditingController(text: '10');
  final _adminFee = TextEditingController(text: '10');
  final _intermediation = TextEditingController(text: '100');
  final _notes = TextEditingController();
  final _fine = TextEditingController(text: '10');
  final _interest = TextEditingController(text: '1');
  final _discount = TextEditingController(text: '0');
  final _exitFine = TextEditingController(text: '3');
  final _owners = [_Owner('100')];
  final List<_Owner> _removed = [];
  String? _propertyId, _renterId, _guarantorId;
  String _startDate = erpIso(DateTime.now());
  String _billingMode = 'arrears';
  String _index = 'igpm';
  String _guarantee = 'none';
  bool _guaranteedPayout = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_rent, _condo, _iptu, _term, _dueDay, _adminFee, _intermediation, _notes, _fine, _interest, _discount, _exitFine]) {
      c.dispose();
    }
    for (final o in [..._owners, ..._removed]) {
      o.share.dispose();
    }
    super.dispose();
  }

  String _decimal(double v) => v <= 0 ? '' : v.toStringAsFixed(2).replaceAll('.', ',');

  void _pickProperty(ErpPropertyOption? p) {
    setState(() {
      _propertyId = p?.id;
      if (p == null) return;
      if (p.forRent) _rent.text = _decimal(p.price);
      _condo.text = _decimal(p.condoFee);
    });
  }

  Future<void> _save() async {
    final numbers = [_rent, _condo, _iptu, _adminFee, _intermediation, _fine, _interest, _discount, _exitFine].map((c) => erpParse(c.text)).toList();
    final shares = [for (final o in _owners) erpParse(o.share.text)];
    final term = int.tryParse(_term.text.trim());
    final dueDay = int.tryParse(_dueDay.text.trim());
    if (numbers.contains(null) || shares.contains(null) || term == null || dueDay == null) {
      return imobSnack(context, 'Confira os valores, o prazo e o dia de vencimento.', error: true);
    }
    if (_propertyId == null || _renterId == null || _owners.any((o) => o.personId == null)) {
      return imobSnack(context, 'Escolha o imóvel, o inquilino e o proprietário.', error: true);
    }
    setState(() => _saving = true);
    final ok = await erpRun(context, ref, 'imob:erpCreateContract', {
      'propertyId': _propertyId,
      'renterId': _renterId,
      'guarantorId': _guarantorId,
      'owners': [for (var i = 0; i < _owners.length; i++) {'personId': _owners[i].personId, 'sharePercent': shares[i]}],
      'startDate': _startDate,
      'termMonths': term,
      'dueDay': dueDay,
      'billingMode': _billingMode,
      'rentAmount': numbers[0],
      'condoAmount': numbers[1],
      'iptuAmount': numbers[2],
      'adminFeePercent': numbers[3],
      'intermediationPercent': numbers[4],
      'lateFinePercent': numbers[5],
      'interestMonthPercent': numbers[6],
      'earlyDiscountPercent': numbers[7],
      'terminationFineMonths': numbers[8],
      'adjustIndex': _index,
      'guarantee': _guarantee,
      'guaranteedPayout': _guaranteedPayout,
      'notes': _notes.text.trim(),
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) context.go('/imobgrowth/gestao/contratos');
  }

  Widget _field(TextEditingController c, String label, {String? prefix, String? suffix}) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: imobInput(context, label, prefix: prefix, suffix: suffix),
      );

  Widget _pair(Widget a, Widget b) => Row(children: [Expanded(child: a), const SizedBox(width: 10), Expanded(child: b)]);

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(text, style: imobText(15, weight: FontWeight.w800)),
      );

  @override
  Widget build(BuildContext context) => ErpPage(
        title: 'Novo contrato',
        children: erpAsync(ref.watch(erpOptionsProvider), (options) {
          final free = options.properties.where((p) => !p.rented).toList();
          final property = free.where((p) => p.id == _propertyId).firstOrNull;
          return [
            _title('Imóvel e partes'),
            ErpSelect(
              label: 'Imóvel',
              value: _propertyId,
              options: {for (final p in free) p.id: p.title},
              onChanged: (id) => _pickProperty(free.where((p) => p.id == id).firstOrNull),
            ),
            for (var i = 0; i < _owners.length; i++)
              Row(key: ObjectKey(_owners[i]), children: [
                Expanded(
                  child: ErpPersonField(
                    label: 'Proprietário',
                    value: _owners[i].personId,
                    people: options.people,
                    suggestedName: i == 0 ? property?.ownerName ?? '' : '',
                    suggestedPhone: i == 0 ? property?.ownerPhone ?? '' : '',
                    suggestedEmail: i == 0 ? property?.ownerEmail ?? '' : '',
                    onChanged: (v) => setState(() => _owners[i].personId = v),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(width: 90, child: _field(_owners[i].share, 'Parte', suffix: '%')),
                if (_owners.length > 1)
                  IconButton(
                    tooltip: 'Remover',
                    onPressed: () => setState(() => _removed.add(_owners.removeAt(i))),
                    icon: const Icon(Icons.close_rounded),
                  ),
              ]),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _owners.add(_Owner(''))),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Outro proprietário'),
              ),
            ),
            ErpPersonField(label: 'Inquilino', value: _renterId, people: options.people, onChanged: (v) => setState(() => _renterId = v)),
            ErpPersonField(
              label: 'Fiador (opcional)',
              value: _guarantorId,
              people: options.people,
              onChanged: (v) => setState(() => _guarantorId = v),
            ),
            _title('Valores e prazo'),
            _pair(_field(_rent, 'Aluguel', prefix: 'R\$ '), _field(_condo, 'Condomínio por mês', prefix: 'R\$ ')),
            _pair(_field(_iptu, 'IPTU por mês', prefix: 'R\$ '), _field(_term, 'Prazo', suffix: 'meses')),
            _pair(
              ErpDateField(label: 'Início', value: _startDate, onChanged: (v) => setState(() => _startDate = v)),
              _field(_dueDay, 'Dia do vencimento'),
            ),
            ErpSelect(
              label: 'Cobrança',
              value: _billingMode,
              options: const {'arrears': 'Mês vencido (paga no mês seguinte)', 'advance': 'Antecipado (paga no próprio mês)'},
              onChanged: (v) => setState(() => _billingMode = v ?? _billingMode),
            ),
            _pair(
              _field(_adminFee, 'Taxa de administração', suffix: '%'),
              _field(_intermediation, 'Intermediação (do 1º aluguel)', suffix: '%'),
            ),
            _pair(
              ErpSelect(label: 'Reajuste', value: _index, options: erpAdjustIndexes, onChanged: (v) => setState(() => _index = v ?? _index)),
              ErpSelect(label: 'Garantia', value: _guarantee, options: erpGuarantees, onChanged: (v) => setState(() => _guarantee = v ?? _guarantee)),
            ),
            _title('Atraso e saída'),
            _pair(_field(_fine, 'Multa por atraso', suffix: '%'), _field(_interest, 'Juros ao mês', suffix: '%')),
            _pair(_field(_discount, 'Desconto até o vencimento', suffix: '%'), _field(_exitFine, 'Multa rescisória', suffix: 'aluguéis')),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Repasse garantido', style: imobText(14, weight: FontWeight.w700)),
              subtitle: Text('A imobiliária pode repassar antes de o inquilino pagar.', style: imobText(12, color: context.imob.textSec)),
              value: _guaranteedPayout,
              onChanged: (v) => setState(() => _guaranteedPayout = v),
            ),
            TextField(controller: _notes, maxLines: 3, decoration: imobInput(context, 'Observações')),
            FilledButton(onPressed: _saving ? null : _save, child: const Text('Criar contrato e gerar parcelas')),
          ];
        }),
      );
}
