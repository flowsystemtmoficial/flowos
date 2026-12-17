import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flow_os/core/auth/auth_service.dart';
import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/grillflow/data/grill_restaurants.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';

/// Cadastro de clientes das infras (ImobGrowth e Growth Restaurante).
/// Único caminho de criação: o chatbot TRI (fluxos `cliente_imob` e `cliente_restaurante`).
/// As telas de Clientes & Leads só listam e gerenciam.

String clienteSlugify(String text) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const to = 'aaaaaeeeeiiiiooooouuuucn';
  var s = text.toLowerCase();
  for (var i = 0; i < from.length; i++) {
    s = s.replaceAll(from[i], to[i]);
  }
  s = s.replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  return s.length > 60 ? s.substring(0, 60) : s;
}

Future<String> _token() async => (await SharedPreferences.getInstance()).getString('auth_jwt_token') ?? '';

/// Cria o corretor (tenant) e o login `imobgrowth_admin`. Devolve o slug do site.
Future<String> cadastrarClienteImob(
  WidgetRef ref, {
  required String name,
  required String slug,
  required String email,
  required String password,
  String whatsapp = '',
  String city = '',
  double monthlyFee = 0,
}) async {
  final tenant = await ref.read(imobGrowthRepositoryProvider).adminCreateTenant({
    'name': name,
    'slug': slug,
    'ownerName': name,
    'email': email,
    'whatsapp': whatsapp,
    'city': city,
    if (monthlyFee > 0) 'monthlyFee': monthlyFee.toStringAsFixed(2),
    'startedAt': DateTime.now().toIso8601String().substring(0, 10),
  });
  try {
    await ref.read(authServiceProvider).createUser(
          token: await _token(),
          email: email,
          password: password,
          role: 'imobgrowth_admin',
          username: 'imob-${tenant.slug}',
          organizationSlug: tenant.slug,
        );
  } catch (e) {
    ref.invalidate(imobAdminTenantsProvider);
    throw Exception('O cliente "${tenant.name}" foi criado, mas o login falhou: '
        '${'$e'.replaceFirst('Exception: ', '')}. Ajuste o e-mail/senha em Gerenciar.');
  }
  ref.invalidate(imobAdminTenantsProvider);
  return tenant.slug;
}

/// Cria o login `grill_admin`, a organização e o vínculo `owner`. Devolve o slug do restaurante.
Future<String> cadastrarRestauranteGrill(
  WidgetRef ref, {
  required String name,
  required String slug,
  required String email,
  required String password,
}) async {
  final convex = ref.read(convexClientProvider);
  // `grill:createOrganization` sobrescreve o nome de um slug existente: confere antes.
  final orgs = await convex.query('grill:listOrganizations', {});
  if (orgs is List && orgs.any((o) => o is Map && '${o['slug']}'.toLowerCase() == slug)) {
    throw Exception('Já existe um restaurante com o identificador "$slug". Use outro.');
  }

  await ref.read(authServiceProvider).createUser(
        token: await _token(),
        email: email,
        password: password,
        role: 'grill_admin',
        username: 'grill-$slug',
        organizationSlug: slug,
      );
  try {
    await convex.mutation('grill:createOrganization', {'name': name, 'slug': slug});
    await convex.mutation('grill:createUser', {'email': email, 'organizationSlug': slug, 'role': 'owner'});
  } catch (e) {
    ref.invalidate(grillOperationProvider);
    throw Exception('O login do dono foi criado, mas o restaurante não foi concluído: '
        '${'$e'.replaceFirst('Exception: ', '')}. Avise o suporte antes de repetir.');
  }
  ref.invalidate(grillOperationProvider);
  return slug;
}
