import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../core/network/socket_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../core/widgets/vaaknow_avatar.dart';
import '../../core/widgets/verified_badge.dart';
import 'chat_models.dart';
import 'chat_screen.dart';

class ConversationsScreen extends ConsumerStatefulWidget {
  final void Function(int totalUnread)? onUnreadChanged;
  const ConversationsScreen({super.key, this.onUnreadChanged});

  @override
  ConsumerState<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends ConsumerState<ConversationsScreen> {
  final List<ConversationItem> _items = [];
  bool _loading = true;
  StreamSubscription? _msgSub;
  StreamSubscription? _statusSub;

  @override
  void initState() {
    super.initState();
    _load();
    _msgSub = SocketService.instance.onMessage.listen((raw) {
      final msg = ChatMessage.fromJson(raw);
      if (!mounted) return;
      final idx = _items.indexWhere((c) => c.friend.id == msg.sender);
      if (idx != -1) {
        setState(() {
          final updated = _items.removeAt(idx).copyWith(
                lastMessage: msg,
                unreadCount: _items.isEmpty ? 1 : 0,
              );
          _items.insert(0, updated.copyWith(unreadCount: updated.unreadCount == 0 ? 1 : updated.unreadCount));
        });
        _emitUnreadTotal();
      } else {
        _load();
      }
    });
    _statusSub = SocketService.instance.onStatusChange.listen((data) {
      final uid = data['userId']?.toString();
      if (uid == null || !mounted) return;
      final idx = _items.indexWhere((c) => c.friend.id == uid);
      if (idx != -1) {
        setState(() {
          _items[idx] = _items[idx].copyWith(
            friend: _items[idx].friend.copyWith(
                  isOnline: data['isOnline'] == true,
                  lastSeen: data['lastSeen']?.toString(),
                ),
          );
        });
      }
    });
  }

  @override
  void dispose() {
    _msgSub?.cancel();
    _statusSub?.cancel();
    super.dispose();
  }

  void _emitUnreadTotal() {
    final total = _items.fold<int>(0, (sum, c) => sum + c.unreadCount);
    widget.onUnreadChanged?.call(total);
  }

  Future<void> _load() async {
    try {
      final res = await ApiClient.dio.get('/chat/conversations');
      final raw = (res.data as List?) ?? const [];
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(raw.map((e) => ConversationItem.fromJson(e as Map<String, dynamic>)));
        _loading = false;
      });
      _emitUnreadTotal();
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Chats')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _items.isEmpty
                  ? const Center(child: Text('No chats yet. Add Birdies to start chatting!'))
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      itemCount: _items.length,
                      itemBuilder: (_, i) {
                        final c = _items[i];
                        final last = c.lastMessage;
                        final preview = last == null
                            ? 'Say hi! 👋'
                            : last.isDeletedForEveryone
                                ? 'Message deleted'
                                : last.type == 'image'
                                    ? '📷 Photo'
                                    : last.content;

                        return ListTile(
                          onTap: () async {
                            setState(() => _items[i] = c.copyWith(unreadCount: 0));
                            _emitUnreadTotal();
                            await Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => ChatScreen(friend: c.friend)),
                            );
                            _load();
                          },
                          leading: VaaknowAvatar(
                            url: c.friend.avatar,
                            gender: c.friend.gender,
                            size: 52,
                            showOnline: true,
                            isOnline: c.friend.isOnline,
                          ),
                          title: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  c.friend.fullName,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontWeight: c.unreadCount > 0 ? FontWeight.w800 : FontWeight.w600),
                                ),
                              ),
                              if (c.friend.showVerified) ...[const SizedBox(width: 4), const VerifiedBadge(size: 15)],
                            ],
                          ),
                          subtitle: Text(
                            preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: c.unreadCount > 0 ? FontWeight.w600 : FontWeight.w400),
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (last != null)
                                Text(FormatUtils.messageTime(last.createdAt), style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor)),
                              if (c.unreadCount > 0) ...[
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(color: AppColors.online, borderRadius: BorderRadius.circular(12)),
                                  child: Text(
                                    c.unreadCount > 9 ? '9+' : '${c.unreadCount}',
                                    style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
