class GalleryItemModel {
  final int id;
  final int? authorId;
  final String title;
  final String imageUrl;
  final String category; // 'match', 'training', 'event', 'general'
  final String? dateLabel;
  final String? description;

  GalleryItemModel({
    required this.id,
    this.authorId,
    required this.title,
    required this.imageUrl,
    this.category = 'general',
    this.dateLabel,
    this.description,
  });

  static String resolveImageUrl(
    String rawUrl,
    String apiBaseUrl, {
    int? itemId,
  }) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';

    final cleanBase = apiBaseUrl.endsWith('/')
        ? apiBaseUrl.substring(0, apiBaseUrl.length - 1)
        : apiBaseUrl;

    final imgUri = Uri.tryParse(trimmed);
    final isLocalHost =
        imgUri != null &&
        (imgUri.host == 'localhost' ||
            imgUri.host == '127.0.0.1' ||
            imgUri.host == '0.0.0.0');

    // En local, passer par /api/gallery/{id}/image pour bénéficier des en-têtes CORS
    if (isLocalHost &&
        imgUri.path.startsWith('/storage/') &&
        itemId != null &&
        itemId > 0) {
      return '$cleanBase/gallery/$itemId/image';
    }

    final baseUri = Uri.tryParse(cleanBase);
    final serverOrigin = baseUri != null && baseUri.hasAuthority
        ? Uri(
            scheme: baseUri.scheme,
            host: baseUri.host,
            port: baseUri.hasPort ? baseUri.port : null,
          )
        : null;

    if (trimmed.startsWith('/')) {
      return serverOrigin != null
          ? serverOrigin.resolve(trimmed).toString()
          : trimmed;
    }

    if (imgUri != null &&
        imgUri.hasScheme &&
        serverOrigin != null &&
        isLocalHost) {
      return imgUri
          .replace(
            scheme: serverOrigin.scheme,
            host: serverOrigin.host,
            port: serverOrigin.hasPort ? serverOrigin.port : null,
          )
          .toString();
    }

    return trimmed;
  }

  factory GalleryItemModel.fromJson(
    Map<String, dynamic> json, {
    String apiBaseUrl = 'http://127.0.0.1:8000/api',
  }) {
    final authorMap = json['author'] is Map<String, dynamic>
        ? json['author'] as Map<String, dynamic>
        : null;

    final id = json['id'] is int
        ? json['id']
        : int.tryParse(json['id']?.toString() ?? '') ?? 0;

    final rawUrl = (json['image_url'] ?? json['photo_url'] ?? json['url'] ?? '')
        .toString();

    return GalleryItemModel(
      id: id,
      authorId: authorMap != null && authorMap['id'] != null
          ? int.tryParse(authorMap['id'].toString())
          : (json['user_id'] != null
                ? int.tryParse(json['user_id'].toString())
                : null),
      title: (json['title'] ?? json['caption'] ?? 'Photo VSM').toString(),
      imageUrl: resolveImageUrl(rawUrl, apiBaseUrl, itemId: id),
      category: (json['category'] ?? json['type'] ?? 'general')
          .toString()
          .toLowerCase()
          .trim(),
      dateLabel: (json['date'] ?? json['photo_date'] ?? json['created_at'])
          ?.toString(),
      description: json['description']?.toString(),
    );
  }
}
