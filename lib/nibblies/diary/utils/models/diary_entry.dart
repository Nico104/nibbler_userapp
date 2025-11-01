

class DiaryEntry {
  final String id;
  final DateTime entryDate;
  final String? title;
  final String bodyMd;
  final List<String> tags;
  final int? rating;
  final DateTime createdAt;
  final DateTime updatedAt;

  DiaryEntry({
    required this.id,
    required this.entryDate,
    this.title,
    required this.bodyMd,
    required this.tags,
    this.rating,
    required this.createdAt,
    required this.updatedAt,
  });

  factory DiaryEntry.fromJson(Map<String, dynamic> json) {
    return DiaryEntry(
      id: json['id'] as String,
      entryDate: DateTime.parse(json['entryDate'] as String),
      title: json['title'] as String?,
      bodyMd: json['bodyMd'] as String,
      tags: (json['tags'] as List<dynamic>?)?.map((e) => e as String).toList() ?? [],
      rating: json['rating'] as int?,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'entryDate': entryDate.toIso8601String(),
      'title': title,
      'bodyMd': bodyMd,
      'tags': tags,
      'rating': rating,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }
}
