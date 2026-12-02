import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

typedef Json = Map<String, Object?>;

class Artwork {
  Artwork(Json json)
    : id = json['id'] as int,
      title = json['title'] as String,
      artist = json['artist'] as String,
      period = json['period'] as String,
      imageUrl = json['imageUrl'] as String,
      imageAsset =
          json['imageAsset'] as String? ??
          ((json['imageUrl'] as String).startsWith('assets/')
              ? json['imageUrl'] as String
              : null),
      category = json['category'] as String? ?? 'Pintura',
      observation = json['observation'] as String? ?? '';

  final int id;
  final String title, artist, period, imageUrl, category, observation;
  final String? imageAsset;
}

class Exhibition {
  Exhibition(Json json)
    : id = json['id'] as String,
      title = json['title'] as String,
      artworkIds = (json['artworkIds'] as List<Object?>).cast<int>();

  final String id, title;
  final List<int> artworkIds;
}

class MuseumApi {
  MuseumApi({this.idToken});

  final Future<String?> Function()? idToken;
  static Uri endpoint(String path) => Uri.parse('$_base/api/$path');

  static String get _base =>
      const String.fromEnvironment('MUSEUM_API').isNotEmpty
      ? const String.fromEnvironment('MUSEUM_API')
      : !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? 'http://10.0.2.2:8091'
      : 'http://127.0.0.1:8091';

  Future<List<Artwork>> artworks() async =>
      (await _list('artworks')).map(Artwork.new).toList();

  Future<void> saveArtwork(int? id, Json fields, {XFile? image}) async {
    final method = id == null ? 'POST' : 'PUT';
    final path = id == null ? 'artworks' : 'artworks/$id';
    if (image == null) {
      await _send(method, path, fields);
      return;
    }

    final token = await idToken?.call();
    if (token == null) throw http.ClientException('Firebase session required');
    final request = http.MultipartRequest(method, endpoint(path))
      ..headers['Authorization'] = 'Bearer $token'
      ..fields['draft'] = jsonEncode(fields)
      ..files.add(
        http.MultipartFile(
          'image',
          image.openRead(),
          await image.length(),
          filename: image.name,
        ),
      );
    await _execute(request, const Duration(seconds: 40));
  }

  Future<void> deleteArtwork(int id) => _send('DELETE', 'artworks/$id');

  Future<List<Exhibition>> exhibitions() async =>
      (await _list('exhibitions')).map(Exhibition.new).toList();

  Future<List<Json>> _list(String path) async {
    final response = await _send('GET', path);
    return (jsonDecode(response) as List<Object?>).cast<Json>();
  }

  Future<void> save(String? id, String title, List<int> ids) async {
    await _send(
      id == null ? 'POST' : 'PUT',
      id == null ? 'exhibitions' : 'exhibitions/$id',
      {'title': title, 'artworkIds': ids},
    );
  }

  Future<void> delete(String id) async {
    await _send('DELETE', 'exhibitions/$id');
  }

  Future<String> _send(String method, String path, [Json? body]) async {
    final request = http.Request(method, endpoint(path));
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    return _execute(request, const Duration(seconds: 8));
  }

  Future<String> _execute(http.BaseRequest request, Duration timeout) async {
    final client = http.Client();
    try {
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
      if (response.statusCode >= 400) {
        throw http.ClientException('HTTP ${response.statusCode}', request.url);
      }
      return utf8.decode(response.bodyBytes);
    } finally {
      client.close();
    }
  }
}
