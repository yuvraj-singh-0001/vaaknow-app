import '../auth/auth_models.dart';

class StoryItem {
  final String id;
  final String image;
  final List<String> viewers;
  final List<String> likes;
  final String createdAt;

  const StoryItem({
    required this.id,
    required this.image,
    this.viewers = const [],
    this.likes = const [],
    this.createdAt = '',
  });

  factory StoryItem.fromJson(Map<String, dynamic> json) {
    final rawViewers = (json['viewers'] as List?) ?? const [];
    final rawLikes = (json['likes'] as List?) ?? const [];

    return StoryItem(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      image: (json['image'] ?? '').toString(),
      viewers: rawViewers.map((e) => e is Map ? (e['_id'] ?? e['id'] ?? '').toString() : e.toString()).toList(),
      likes: rawLikes.map((e) => e is Map ? (e['_id'] ?? e['id'] ?? '').toString() : e.toString()).toList(),
      createdAt: (json['createdAt'] ?? '').toString(),
    );
  }
}

class StoryGroup {
  final AppUser user;
  final List<StoryItem> stories;
  final bool hasUnseen;

  const StoryGroup({
    required this.user,
    required this.stories,
    this.hasUnseen = false,
  });

  factory StoryGroup.fromJson(Map<String, dynamic> json) {
    final userRaw = json['user'] as Map<String, dynamic>? ?? const {};
    final listRaw = (json['stories'] as List?) ?? const [];

    return StoryGroup(
      user: AppUser.fromJson(userRaw),
      stories: listRaw.map((e) => StoryItem.fromJson(e as Map<String, dynamic>)).toList(),
      hasUnseen: json['hasUnseen'] == true,
    );
  }
}
