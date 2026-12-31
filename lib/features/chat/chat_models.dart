import '../auth/auth_models.dart';

class ChatMessage {
  final String id;
  final String sender;
  final String receiver;
  final String content;
  final String type; // 'text' | 'image'
  final String imageUrl;
  final String status; // 'sent' | 'delivered' | 'seen'
  final bool isDeletedForEveryone;
  final bool isEdited;
  final String createdAt;
  final bool isProfanityError;
  final String? warningText;

  const ChatMessage({
    required this.id,
    required this.sender,
    required this.receiver,
    this.content = '',
    this.type = 'text',
    this.imageUrl = '',
    this.status = 'sent',
    this.isDeletedForEveryone = false,
    this.isEdited = false,
    this.createdAt = '',
    this.isProfanityError = false,
    this.warningText,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      sender: (json['sender'] ?? '').toString(),
      receiver: (json['receiver'] ?? '').toString(),
      content: (json['content'] ?? '').toString(),
      type: (json['type'] ?? 'text').toString(),
      imageUrl: (json['imageUrl'] ?? '').toString(),
      status: (json['status'] ?? 'sent').toString(),
      isDeletedForEveryone: json['isDeletedForEveryone'] == true,
      isEdited: json['isEdited'] == true,
      createdAt: (json['createdAt'] ?? '').toString(),
    );
  }

  ChatMessage copyWith({
    String? content,
    String? status,
    bool? isDeletedForEveryone,
    bool? isEdited,
  }) {
    return ChatMessage(
      id: id,
      sender: sender,
      receiver: receiver,
      content: content ?? this.content,
      type: type,
      imageUrl: imageUrl,
      status: status ?? this.status,
      isDeletedForEveryone: isDeletedForEveryone ?? this.isDeletedForEveryone,
      isEdited: isEdited ?? this.isEdited,
      createdAt: createdAt,
      isProfanityError: isProfanityError,
      warningText: warningText,
    );
  }
}

class ConversationItem {
  final AppUser friend;
  final ChatMessage? lastMessage;
  final int unreadCount;

  const ConversationItem({
    required this.friend,
    this.lastMessage,
    this.unreadCount = 0,
  });

  factory ConversationItem.fromJson(Map<String, dynamic> json) {
    final friendRaw = json['friend'] as Map<String, dynamic>? ?? const {};
    final lastRaw = json['lastMessage'];
    return ConversationItem(
      friend: AppUser.fromJson(friendRaw),
      lastMessage: lastRaw is Map<String, dynamic> ? ChatMessage.fromJson(lastRaw) : null,
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
    );
  }

  ConversationItem copyWith({AppUser? friend, ChatMessage? lastMessage, int? unreadCount}) {
    return ConversationItem(
      friend: friend ?? this.friend,
      lastMessage: lastMessage ?? this.lastMessage,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }
}
