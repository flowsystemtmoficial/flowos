import 'package:flutter/material.dart';

/// Navigator raiz do FitFlow. Fica num arquivo próprio para que quem só precisa da chave
/// (ex.: o diálogo de atualização OTA, importado pelo app.dart de todos os flavors) não
/// arraste o router inteiro do FitFlow (`app_router.dart`, ~100 mil linhas de telas) para o build.
final rootNavigatorKey = GlobalKey<NavigatorState>();
