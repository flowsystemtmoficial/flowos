import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

const _maxSide = 2000;
const _keepUpTo = 1536 * 1024;

/// Foto escolhida por "Arquivos e pastas" vai crua: HEIC vira JPEG (o site não abre HEIC) e foto
/// grande é reduzida. Pequena em formato comum segue como está.
Future<({Uint8List bytes, String name})> imobPreparePhoto(Uint8List bytes, String name) async {
  final dot = name.lastIndexOf('.');
  final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  final heic = ext == 'heic' || ext == 'heif';
  if (!heic && bytes.length <= _keepUpTo) return (bytes: bytes, name: name);

  try {
    final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromUint8List(bytes),
      getTargetSize: (w, h) {
        if (math.max(w, h) <= _maxSide) return const ui.TargetImageSize();
        return w >= h ? const ui.TargetImageSize(width: _maxSide) : const ui.TargetImageSize(height: _maxSide);
      },
    );
    final image = (await codec.getNextFrame()).image;
    final rgba = await image.toByteData();
    final width = image.width;
    final height = image.height;
    image.dispose();
    codec.dispose();
    final jpg = await compute(_encodeJpg, (width: width, height: height, rgba: rgba!.buffer.asUint8List()));
    return (bytes: jpg, name: '${dot < 0 ? name : name.substring(0, dot)}.jpg');
  } catch (e) {
    // Android antigo não decodifica HEIC: melhor recusar do que publicar uma foto que não abre.
    if (heic) throw Exception('este aparelho não converte HEIC. Escolha a foto pela Galeria.');
    return (bytes: bytes, name: name);
  }
}

Uint8List _encodeJpg(({int width, int height, Uint8List rgba}) p) => img.encodeJpg(
      img.Image.fromBytes(width: p.width, height: p.height, bytes: p.rgba.buffer, numChannels: 4),
      quality: 82,
    );
