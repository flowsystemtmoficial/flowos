import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flow_os/features/alinhamento/data/business.dart';
import 'package:flow_os/features/alinhamento/presentation/business_commercial.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching=false);
  test('preços comerciais permanecem separados da receita e aceitam valores brasileiros',(){
    final infra=BizInfra.fromJson({'revenue':0,'commercial':{'setup':30000,'monthly':3000,'fee_percent':10}});
    expect(infra.commercial.firstYearFixed,66000);expect(infra.revenue,0);
    final draft=BizCommercialDraft(infra.commercial);addTearDown(draft.dispose);
    draft.fields['setup']!.text='40.000,00';draft.fields['fee_percent']!.text='12,50';
    expect(draft.toJson()['setup'],40000);expect(draft.toJson()['fee_percent'],12.5);
    expect(BizInfra.fromJson({}).commercial.firstYearFixed,0);
  });
  testWidgets('oferta comercial cabe no celular e rejeita fee sem base de apuração',(tester)async{
    tester.view.physicalSize=const Size(390,844);tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    final draft=BizCommercialDraft(null);addTearDown(draft.dispose);
    final form=GlobalKey<FormState>();
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:Form(key:form,child:BizCommercialSection(draft:draft))))));
    await tester.tap(find.text('Oferta de crescimento · Estrutura comercial'));await tester.pumpAndSettle();
    draft.fields['fee_percent']!.text='10';expect(form.currentState!.validate(),isFalse);
    for(final key in ['metric','baseline','fee_basis','measurement','settlement_period']){draft.fields[key]!.text='Definição fictícia';}
    expect(form.currentState!.validate(),isTrue);await tester.pumpAndSettle();expect(tester.takeException(),isNull);
  });
}
