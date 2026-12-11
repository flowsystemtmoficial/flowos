import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:webview_flutter/webview_flutter.dart';

class FaceRecognitionEngine {
  final WebViewController controller;
  final ValueNotifier<bool> isModelLoaded = ValueNotifier<bool>(false);
  final ValueNotifier<String?> errorMsg = ValueNotifier<String?>(null);

  final Map<String, Completer<dynamic>> _pendingRequests = {};
  int _requestCounter = 0;

  FaceRecognitionEngine() : controller = WebViewController() {
    _initController();
  }

  void _initController() {
    controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'FaceApiLog',
        onMessageReceived: (JavaScriptMessage msg) {
          if (kDebugMode) {
            print('[FaceApi Webview] ${msg.message}');
          }
        },
      )
      ..addJavaScriptChannel(
        'FaceApiInitialized',
        onMessageReceived: (JavaScriptMessage msg) {
          if (msg.message == 'loaded') {
            isModelLoaded.value = true;
            errorMsg.value = null;
          } else if (msg.message.startsWith('error:')) {
            errorMsg.value = msg.message.replaceFirst('error:', '').trim();
          }
        },
      )
      ..addJavaScriptChannel(
        'FaceApiResult',
        onMessageReceived: (JavaScriptMessage msg) {
          try {
            final Map<String, dynamic> result = jsonDecode(msg.message);
            final String requestId = result['requestId'];
            final bool success = result['success'];
            final dynamic data = result['data'];
            final String error = result['error'] ?? '';

            final completer = _pendingRequests.remove(requestId);
            if (completer != null) {
              if (success) {
                completer.complete(data);
              } else {
                completer.completeError(Exception(error));
              }
            }
          } catch (e) {
            if (kDebugMode) {
              print('Error parsing FaceApiResult: $e');
            }
          }
        },
      )
      ..loadHtmlString(_htmlContent, baseUrl: 'https://app.fitflow.com.br/');
  }

  Future<List<double>> extractDescriptor(String base64Image) async {
    if (!isModelLoaded.value) {
      throw Exception('Modelos de detecção facial ainda não carregados.');
    }

    final requestId = 'req_${_requestCounter++}';
    final completer = Completer<dynamic>();
    _pendingRequests[requestId] = completer;

    final cleanBase64 = base64Image.replaceAll('\n', '').replaceAll('\r', '');
    await controller.runJavaScript("extractDescriptor('$requestId', '$cleanBase64')");

    final result = await completer.future;
    return List<double>.from(result.map((x) => (x as num).toDouble()));
  }

  Future<List<String>> matchAttendanceFromPhoto(
    String base64GroupImage,
    List<dynamic> students,
  ) async {
    if (!isModelLoaded.value) {
      throw Exception('Modelos de detecção facial ainda não carregados.');
    }

    final requestId = 'req_${_requestCounter++}';
    final completer = Completer<dynamic>();
    _pendingRequests[requestId] = completer;

    final cleanBase64 = base64GroupImage.replaceAll('\n', '').replaceAll('\r', '');
    final studentsJson = jsonEncode(students);

    await controller.runJavaScript(
      "analyzePhotoAttendance('$requestId', '$cleanBase64', $studentsJson)"
    );

    final result = await completer.future;
    return List<String>.from(result);
  }

  void dispose() {
    isModelLoaded.dispose();
    errorMsg.dispose();
    _pendingRequests.clear();
  }

  static const String _htmlContent = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <script src="https://cdn.jsdelivr.net/npm/@vladmandic/face-api@1.7.12/dist/face-api.js"></script>
  <script>
    const MODEL_URL = "https://cdn.jsdelivr.net/npm/@vladmandic/face-api@1.7.12/model";
    
    function log(msg) {
      if (window.FaceApiLog) {
        window.FaceApiLog.postMessage(msg);
      } else {
        console.log(msg);
      }
    }

    function sendResult(requestId, success, data, errorMsg = "") {
      if (window.FaceApiResult) {
        window.FaceApiResult.postMessage(JSON.stringify({
          requestId: requestId,
          success: success,
          data: data,
          error: errorMsg
        }));
      }
    }

    let modelsLoaded = false;
    async function loadModels() {
      if (modelsLoaded) return;
      try {
        log("Carregando modelos face-api...");
        await Promise.all([
          faceapi.nets.tinyFaceDetector.loadFromUri(MODEL_URL),
          faceapi.nets.faceLandmark68Net.loadFromUri(MODEL_URL),
          faceapi.nets.faceRecognitionNet.loadFromUri(MODEL_URL)
        ]);
        modelsLoaded = true;
        log("Modelos carregados com sucesso!");
        if (window.FaceApiInitialized) {
          window.FaceApiInitialized.postMessage("loaded");
        }
      } catch (err) {
        log("Erro ao carregar modelos: " + err.message);
        if (window.FaceApiInitialized) {
          window.FaceApiInitialized.postMessage("error: " + err.message);
        }
      }
    }

    function loadImage(base64) {
      return new Promise((resolve, reject) => {
        const img = new Image();
        img.onload = () => resolve(img);
        img.onerror = (e) => reject(new Error("Erro ao carregar imagem no HTML"));
        if (!base64.startsWith("data:image")) {
          img.src = "data:image/jpeg;base64," + base64;
        } else {
          img.src = base64;
        }
      });
    }

    async function extractDescriptor(requestId, base64Image) {
      try {
        if (!modelsLoaded) {
          throw new Error("Modelos não carregados");
        }
        log("Extraindo descritor para requisição: " + requestId);
        const img = await loadImage(base64Image);
        
        const detection = await faceapi.detectSingleFace(
          img,
          new faceapi.TinyFaceDetectorOptions({ inputSize: 224, scoreThreshold: 0.5 })
        ).withFaceLandmarks().withFaceDescriptor();

        if (!detection) {
          throw new Error("Nenhum rosto detectado na foto. Centralize bem o seu rosto sob boa iluminação.");
        }

        const descriptorArray = Array.from(detection.descriptor);
        sendResult(requestId, true, descriptorArray);
      } catch (err) {
        log("Erro na extração: " + err.message);
        sendResult(requestId, false, null, err.message);
      }
    }

    function prepareImageForGroupDetection(image) {
      const maxSide = Math.max(image.naturalWidth, image.naturalHeight);
      const upscaleFactor = maxSide <= 1400 ? 2 : maxSide <= 2200 ? 1.5 : 1;
      if (upscaleFactor <= 1) return image;

      const canvas = document.createElement("canvas");
      canvas.width = Math.round(image.naturalWidth * upscaleFactor);
      canvas.height = Math.round(image.naturalHeight * upscaleFactor);
      const ctx = canvas.getContext("2d");
      if (!ctx) return image;

      ctx.imageSmoothingEnabled = true;
      ctx.imageSmoothingQuality = "high";
      ctx.drawImage(image, 0, 0, canvas.width, canvas.height);
      return canvas;
    }

    async function analyzePhotoAttendance(requestId, base64GroupImage, students) {
      try {
        if (!modelsLoaded) {
          throw new Error("Modelos não carregados");
        }
        log("Analisando foto da chamada para requisição: " + requestId);
        const img = await loadImage(base64GroupImage);

        // Prep image by upscaling small/medium resolutions (identical to react admin)
        const detectionInput = prepareImageForGroupDetection(img);
        const isUpscaled = detectionInput !== img;

        const configs = [
          { inputSize: 608, scoreThreshold: 0.30 },
          { inputSize: 608, scoreThreshold: 0.20 },
          { inputSize: 608, scoreThreshold: 0.10 }
        ];

        let detections = [];
        for (const config of configs) {
          const options = new faceapi.TinyFaceDetectorOptions(config);
          const batch = await faceapi.detectAllFaces(detectionInput, options)
            .withFaceLandmarks()
            .withFaceDescriptors();
          
          for (const det of batch) {
            const idx = detections.findIndex(m => {
              const a = m.detection.box;
              const b = det.detection.box;
              const x1 = Math.max(a.x, b.x);
              const y1 = Math.max(a.y, b.y);
              const x2 = Math.min(a.x + a.width, b.x + b.width);
              const y2 = Math.min(a.y + a.height, b.y + b.height);
              const inter = Math.max(0, x2 - x1) * Math.max(0, y2 - y1);
              if (inter === 0) return false;
              const union = a.width * a.height + b.width * b.height - inter;
              return (inter / union) > 0.35;
            });
            if (idx === -1) {
              detections.push(det);
            } else if (det.detection.score > detections[idx].detection.score) {
              detections[idx] = det;
            }
          }
          if (detections.length >= 12) break;
        }

        log("Detectou " + detections.length + " rostos na imagem.");

        if (detections.length === 0) {
          throw new Error("Nenhum rosto detectado na foto. Tente aproximar ou melhorar a iluminação da turma.");
        }

        // Map results back if upscaled
        if (isUpscaled) {
          detections = faceapi.resizeResults(detections, {
            width: img.naturalWidth,
            height: img.naturalHeight
          });
        }

        const labeledDescriptors = students.map(s => {
          if (!s.faceDescriptors || s.faceDescriptors.length === 0) return null;
          const descriptors = s.faceDescriptors.map(d => new Float32Array(d));
          return new faceapi.LabeledFaceDescriptors(s._id, descriptors);
        }).filter(ld => ld !== null);

        if (labeledDescriptors.length === 0) {
          throw new Error("Nenhum aluno nesta turma possui biometria facial cadastrada.");
        }

        const matcher = new faceapi.FaceMatcher(labeledDescriptors, 0.68);
        const matchedIds = [];

        for (const det of detections) {
          const match = matcher.findBestMatch(det.descriptor);
          if (match.label !== "unknown" && match.distance <= 0.58) {
            matchedIds.push(match.label);
          }
        }

        log("Resultado da chamada facial: " + JSON.stringify(matchedIds));
        sendResult(requestId, true, matchedIds);
      } catch (err) {
        log("Erro na análise facial: " + err.message);
        sendResult(requestId, false, null, err.message);
      }
    }

    // Force initialization explicitly
    document.addEventListener('DOMContentLoaded', loadModels);
    setTimeout(loadModels, 1000);
  </script>
</head>
<body>
  <div style="color: white; font-family: sans-serif; font-size: 14px;">
    Face API Engine Running...
  </div>
</body>
</html>
''';
}
