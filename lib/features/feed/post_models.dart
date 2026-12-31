import '../auth/auth_models.dart';

class PostModel {
  final String id;
  final AppUser user;
  final String content;
  final String image;
  final String video;
  final String videoThumbnail;
  final String mediaType;
  final int likesCount;
  final int commentsCount;
  final int sharesCount;
  final int viewsCount;
  final bool hasLiked;
  final bool isOfficial;
  final String createdAt;
  final String? editedAt;

  const PostModel({
    required this.id,
    required this.user,
    this.content = '',
    this.image = '',
    this.video = '',
    this.videoThumbnail = '',
    this.mediaType = 'post',
    this.likesCount = 0,
    this.commentsCount = 0,
    this.sharesCount = 0,
    this.viewsCount = 0,
    this.hasLiked = false,
    this.isOfficial = false,
    this.createdAt = '',
    this.editedAt,
  });

  bool get isVideo => video.isNotEmpty || mediaType == 'reel' || mediaType == 'video';

  factory PostModel.fromJson(Map<String, dynamic> json) {
    final userRaw = json['user'];
    final author = userRaw is Map<String, dynamic>
        ? AppUser.fromJson(userRaw)
        : const AppUser(id: '', firstName: 'User', lastName: '');

    return PostModel(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      user: author,
      content: (json['content'] ?? '').toString(),
      image: (json['image'] ?? '').toString(),
      video: (json['video'] ?? '').toString(),
      videoThumbnail: (json['videoThumbnail'] ?? '').toString(),
      mediaType: (json['mediaType'] ?? 'post').toString(),
      likesCount: (json['likesCount'] as num?)?.toInt() ?? 0,
      commentsCount: (json['commentsCount'] as num?)?.toInt() ?? 0,
      sharesCount: (json['sharesCount'] as num?)?.toInt() ?? 0,
      viewsCount: (json['viewsCount'] as num?)?.toInt() ?? 0,
      hasLiked: json['hasLiked'] == true,
      isOfficial: json['isOfficial'] == true,
      createdAt: (json['createdAt'] ?? '').toString(),
      editedAt: json['editedAt']?.toString(),
    );
  }

  PostModel copyWith({
    String? content,
    int? likesCount,
    int? commentsCount,
    int? sharesCount,
    bool? hasLiked,
    String? editedAt,
  }) {
    return PostModel(
      id: id,
      user: user,
      content: content ?? this.content,
      image: image,
      video: video,
      videoThumbnail: videoThumbnail,
      mediaType: mediaType,
      likesCount: likesCount ?? this.likesCount,
      commentsCount: commentsCount ?? this.commentsCount,
      sharesCount: sharesCount ?? this.sharesCount,
      viewsCount: viewsCount,
      hasLiked: hasLiked ?? this.hasLiked,
      isOfficial: isOfficial,
      createdAt: createdAt,
      editedAt: editedAt ?? this.editedAt,
    );
  }
}

class CommentModel {
  final String id;
  final AppUser user;
  final String content;
  final String createdAt;

  const CommentModel({
    required this.id,
    required this.user,
    required this.content,
    this.createdAt = '',
  });

  factory CommentModel.fromJson(Map<String, dynamic> json) {
    final userRaw = json['user'];
    final author = userRaw is Map<String, dynamic>
        ? AppUser.fromJson(userRaw)
        : const AppUser(id: '', firstName: 'User', lastName: '');

    return CommentModel(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      user: author,
      content: (json['content'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
    );
  }
}
