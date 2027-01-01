class PixelUnionFamilyRelease {
  const PixelUnionFamilyRelease({
    required this.tagName,
    required this.name,
    required this.body,
    required this.htmlUrl,
    this.publishedAt,
  });

  final String tagName;
  final String name;
  final String body;
  final String htmlUrl;
  final DateTime? publishedAt;

  String get title => name.trim().isEmpty ? tagName : name;

  factory PixelUnionFamilyRelease.fromJson(Map<String, dynamic> json) {
    final publishedAtRaw = json['published_at'] as String?;
    return PixelUnionFamilyRelease(
      tagName: (json['tag_name'] as String?)?.trim() ?? '',
      name: (json['name'] as String?)?.trim() ?? '',
      body: (json['body'] as String?) ?? '',
      htmlUrl: (json['html_url'] as String?)?.trim() ?? '',
      publishedAt: publishedAtRaw == null || publishedAtRaw.isEmpty ? null : DateTime.tryParse(publishedAtRaw),
    );
  }
}
