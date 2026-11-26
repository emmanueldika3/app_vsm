import 'dart:convert';
import 'dart:typed_data';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../models/galleryItemsModel.dart';
import '../provider/auth_provider.dart';

class GalleryService {
  final String baseUrl;
  final String? token;

  GalleryService({String? baseUrl, this.token})
    : baseUrl = _normalizeBaseUrl(
        (baseUrl != null && baseUrl.isNotEmpty)
            ? baseUrl
            : AuthProvider.baseUrl,
      );

  static String _normalizeBaseUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'http://127.0.0.1:8000/api';
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  Map<String, String> _headers() {
    return {
      'Accept': 'application/json',
      if (token != null && token!.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  String _buildSafeFileName(GalleryItemModel item, String contentType) {
    final cleanTitle = item.title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final baseName = cleanTitle.isNotEmpty
        ? cleanTitle
        : 'vsm_photo_${item.id}';

    String ext = 'jpg';
    if (contentType.contains('png')) {
      ext = 'png';
    } else if (contentType.contains('webp')) {
      ext = 'webp';
    } else if (contentType.contains('gif')) {
      ext = 'gif';
    } else {
      final segments = Uri.tryParse(item.imageUrl)?.pathSegments;
      if (segments != null && segments.isNotEmpty) {
        final parts = segments.last.split('.');
        if (parts.length > 1) {
          final candidate = parts.last.toLowerCase();
          if (['jpg', 'jpeg', 'png', 'webp', 'gif'].contains(candidate)) {
            ext = candidate == 'jpeg' ? 'jpg' : candidate;
          }
        }
      }
    }

    return '$baseName.$ext';
  }

  Future<String?> downloadImage(GalleryItemModel item) async {
    if (item.imageUrl.isEmpty) {
      throw Exception("URL de l'image indisponible");
    }

    final response = await http.get(Uri.parse(item.imageUrl));
    if (response.statusCode != 200) {
      throw Exception('Téléchargement impossible (${response.statusCode})');
    }

    final contentType = (response.headers['content-type'] ?? '').toLowerCase();
    final fileName = _buildSafeFileName(item, contentType);
    final Uint8List bytes = response.bodyBytes;

    if (kIsWeb) {
      final blob = html.Blob([
        bytes,
      ], contentType.isNotEmpty ? contentType : 'image/jpeg');
      final url = html.Url.createObjectUrlFromBlob(blob);
      final anchor = html.AnchorElement(href: url)
        ..setAttribute('download', fileName)
        ..click();
      anchor.remove();
      html.Url.revokeObjectUrl(url);
      return fileName;
    }

    return fileName;
  }

  Future<List<GalleryItemModel>> fetchGallery({String? category}) async {
    final uri = Uri.parse('$baseUrl/gallery').replace(
      queryParameters: (category != null && category != 'all')
          ? {'category': category}
          : null,
    );

    final response = await http.get(uri, headers: _headers());

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final List<dynamic> rawList = decoded['data'] as List<dynamic>? ?? [];
      return rawList
          .map(
            (e) => GalleryItemModel.fromJson(
              e as Map<String, dynamic>,
              apiBaseUrl: baseUrl,
            ),
          )
          .where((item) => item.imageUrl.isNotEmpty)
          .toList();
    }

    throw Exception('Erreur serveur (${response.statusCode})');
  }

  Future<void> uploadPhoto({
    required XFile file,
    required Uint8List bytes,
    required String title,
    required String category,
    String? description,
  }) async {
    final uri = Uri.parse('$baseUrl/gallery');
    final request = http.MultipartRequest('POST', uri);

    request.headers.addAll(_headers());
    request.fields['title'] = title;
    request.fields['category'] = category;
    if (description != null && description.isNotEmpty) {
      request.fields['description'] = description;
    }

    final filename = file.name.isNotEmpty ? file.name : 'vsm_photo.jpg';
    request.files.add(
      http.MultipartFile.fromBytes('photo', bytes, filename: filename),
    );

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode != 200 && response.statusCode != 201) {
      String msg = "Échec de l'envoi (${response.statusCode})";
      try {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        if (body['message'] != null) msg = body['message'].toString();
      } catch (_) {}
      throw Exception(msg);
    }
  }

  Future<void> deletePhoto(int id) async {
    final uri = Uri.parse('$baseUrl/gallery/$id');
    final response = await http.delete(uri, headers: _headers());

    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception('Suppression impossible (${response.statusCode})');
    }
  }
}
