import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:http/http.dart' as http;

import 'museum_api.dart';

class NotionSignInException implements Exception {
  const NotionSignInException(this.message);

  final String message;
}

const _scheme = 'com.example.login-bear.notion';
const _failed = NotionSignInException('No se pudo iniciar sesión con Notion.');
const _cancelled = NotionSignInException(
  'Inicio de sesión con Notion cancelado.',
);
const _unavailable = NotionSignInException(
  'El acceso con Notion no está configurado.',
);

bool get supportsNotionSignIn =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

Future<void> signInWithNotion(FirebaseAuth auth) async {
  final random = Random.secure();
  final verifier = base64Url
      .encode(List.generate(32, (_) => random.nextInt(256)))
      .replaceAll('=', '');
  final start = MuseumApi.endpoint('auth/notion/start').replace(
    queryParameters: {
      'challenge': sha256.convert(ascii.encode(verifier)).toString(),
    },
  );
  try {
    final callback = Uri.parse(
      await FlutterWebAuth2.authenticate(
        url: start.toString(),
        callbackUrlScheme: _scheme,
      ),
    );
    if (callback.scheme != _scheme || callback.host != 'auth') throw _failed;
    final grant = callback.queryParameters['grant'];
    if (grant == null) {
      throw switch (callback.queryParameters['error']) {
        'cancelled' => _cancelled,
        'unavailable' => _unavailable,
        _ => _failed,
      };
    }

    final client = http.Client();
    try {
      final result = await client
          .post(
            MuseumApi.endpoint('auth/notion/complete'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'verifier': verifier, 'grant': grant}),
          )
          .timeout(const Duration(seconds: 10));
      if (result.statusCode != 200) throw _failed;
      final data = jsonDecode(result.body);
      final token = data is Map<String, Object?> ? data['firebaseToken'] : null;
      if (token is! String || token.isEmpty) throw _failed;
      await auth.signInWithCustomToken(token);
    } finally {
      client.close();
    }
  } on NotionSignInException {
    rethrow;
  } on PlatformException catch (error) {
    throw error.code == 'CANCELED' ? _cancelled : _failed;
  } on Exception {
    throw _failed;
  }
}
