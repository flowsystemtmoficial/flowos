import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_config.dart';

/// Web do ImobGrowth (imobgrowth.fgaos.com.br/app): o app é só a infra do ImobGrowth do Triforce.
/// APK e apps white-label de cliente continuam com o app do corretor.
bool isImobInfraOnly(AppConfig config) => kIsWeb && config.flavor == Flavor.imobgrowth && !config.isWhiteLabel;

/// [isImobInfraOnly] para quem só tem o [BuildContext].
bool isImobInfraOnlyOf(BuildContext context) =>
    isImobInfraOnly(ProviderScope.containerOf(context, listen: false).read(appConfigProvider));

const _kImobInfraBase = '/alinhamento/operacao/infra-ia/imobgrowth';
const kImobInfraHome = '$_kImobInfraBase/visao-geral';

/// Rotas abertas no modo só-infra: as telas da infra e o editor de oferta (aberto por Mecanismo / Oferta).
bool imobInfraAllowsPath(String path) =>
    path.startsWith('$_kImobInfraBase/') ||
    path == '/alinhamento/business/oferta/editar' ||
    path == '/change-password';
