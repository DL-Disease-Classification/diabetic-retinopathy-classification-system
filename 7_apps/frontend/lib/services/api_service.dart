import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../models/scan_result.dart';

/// Talks to the team's model service, following its contract
/// (7_apps/api_contract.md, v0.2, in the model repository):
///
///   POST {baseUrl}/predict   multipart: image, include_heatmap
///   → grade, probabilities (5), image_usable, quality_reason,
///     image_png + heatmap_png (base64), model_version
///
/// For now the service is a mock: correct shape, made-up answers. The real
/// model will replace it behind the same address, with no change here.
class ApiService {
  /// true  = random results made inside the app, no service needed.
  /// false = ask the model service (it must be running).
  static const bool useMock = false;

  /// Put the service's address here once it is online, or the computer's
  /// address for a real phone on the same Wi-Fi: 'http://192.168.1.20:8000'.
  /// Empty = the service runs on this same computer.
  static const String serverUrl = '';

  static String get baseUrl {
    if (serverUrl.isNotEmpty) return serverUrl;
    // The Android emulator reaches its computer through 10.0.2.2
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://localhost:8000';
  }

  /// Throws [UnusablePhotoException] when the photo must be retaken, and
  /// [ApiException] when the service can't answer.
  static Future<ScanResult> analyze(XFile image, Eye eye) async {
    if (useMock) return _mock(image, eye);

    final http.Response response;
    try {
      response = await _send(image).timeout(const Duration(minutes: 5)); // team's agreed limit
    } on TimeoutException {
      throw const ApiException('api_err_timeout');
    } on http.ClientException {
      throw const ApiException('api_err_offline');
    }

    final Map<String, dynamic> json;
    try {
      json = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw const ApiException('api_err_server');
    }

    if (response.statusCode != 200) {
      throw switch (json['error']) {
        'not_an_image' || 'no_image' => const ApiException('api_err_not_image', retake: true),
        'image_too_large' => const ApiException('api_err_too_large', retake: true),
        'model_loading' => const ApiException('api_err_loading'),
        _ => const ApiException('api_err_server'),
      };
    }
    if (json['image_usable'] != true) {
      throw UnusablePhotoException((json['quality_reason'] as String?) ?? '');
    }
    return ScanResult.fromJson(json, eye: eye, imagePath: _pathOf(image));
  }

  /// Only the photo is sent: no name or any other patient detail.
  static Future<http.Response> _send(XFile image) async {
    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl/predict'))
      ..fields['include_heatmap'] = 'true'
      ..files.add(http.MultipartFile.fromBytes('image', await image.readAsBytes(),
          filename: image.name));
    return http.Response.fromStream(await request.send());
  }

  static Future<ScanResult> _mock(XFile image, Eye eye) async {
    await Future.delayed(const Duration(seconds: 3));
    final r = Random();
    final grade = r.nextInt(5);
    final top = 0.8 + r.nextDouble() * 0.18;
    return ScanResult.fromJson(
      {
        'grade': grade,
        'probabilities': [for (var g = 0; g < 5; g++) g == grade ? top : (1 - top) / 4],
        'model_version': 'mock-app',
      },
      eye: eye,
      imagePath: _pathOf(image),
    );
  }

  /// Phones keep the photo's file path; on the web there is no real path.
  static String? _pathOf(XFile image) => kIsWeb ? null : image.path;
}

/// The service could not answer. [key] is the text to show.
class ApiException implements Exception {
  final String key;
  final bool retake; // the photo is the problem, so trying it again won't help
  const ApiException(this.key, {this.retake = false});
}

/// The photo arrived but isn't good enough to grade.
class UnusablePhotoException implements Exception {
  final String reason; // too_blurry | too_dark | not_a_retina
  const UnusablePhotoException(this.reason);

  String get key => switch (reason) {
        'too_blurry' => 'photo_too_blurry',
        'too_dark' => 'photo_too_dark',
        'not_a_retina' => 'photo_not_retina',
        _ => 'photo_unusable',
      };
}
