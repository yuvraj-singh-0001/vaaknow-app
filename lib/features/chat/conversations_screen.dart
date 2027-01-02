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
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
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
          final current = _items.removeAt(idx);
          final updated = current.copyWith(
            lastMessage: msg,
            unreadCount: current.unreadCount + 1,
          );
          _items.insert(0, updated);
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
    _searchCtrl.dispose();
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

  List<ConversationItem> get _filteredItems {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _items;
    return _items.where((c) {
      final nameMatch = c.friend.fullName.toLowerCase().contains(q);
      final last = c.lastMessage;
      final msgMatch = last != null &&
          !last.isDeletedForEveryone &&
          last.content.toLowerCase().contains(q);
      return nameMatch || msgMatch;
    }).toList();
  }

  Widget _buildSearchBar(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      color: Theme.of(context).cardColor,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      child: TextField(
        controller: _searchCtrl,
        onChanged: (val) => setState(() => _query = val),
        textInputAction: TextInputAction.search,
        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500),
        decoration: InputDecoration(
          hintText: 'Search chats or messages...',
          hintStyle: TextStyle(
            fontSize: 14.2,
            color: isDark ? AppColors.darkSubtext : const Color(0xFF8A97A8),
            fontWeight: FontWeight.w400,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 21,
            color: isDark ? AppColors.darkSubtext : const Color(0xFF64748B),
          ),
          suffixIcon: _query.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close_rounded, size: 19),
                  tooltip: 'Clear search',
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() => _query = '');
                  },
                )
              : null,
          filled: true,
          fillColor: isDark ? AppColors.darkInput : const Color(0xFFF1F5F9),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: BorderSide(
              color: isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0),
              width: 0.9,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: BorderSide(
              color: isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0),
              width: 0.9,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredItems;

    return Scaffold(
      appBar: AppBar(title: const Text('Chats')),
      body: Column(
        children: [
          _buildSearchBar(context),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: _items.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 160),
                              Center(
                                child: Text('No chats yet. Add Birdies to start chatting!'),
                              ),
                            ],
                          )
                        : filtered.isEmpty
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                children: [
                                  const SizedBox(height: 90),
                                  Icon(
                                    Icons.search_off_rounded,
                                    size: 46,
                                    color: Theme.of(context).hintColor.withValues(alpha: 0.6),
                                  ),
                                  const SizedBox(height: 10),
                                  Center(
                                    child: Text(
                                      'No chats found for "${_query.trim()}"',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        color: Theme.of(context).hintColor,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Center(
                                    child: TextButton(
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        setState(() => _query = '');
                                      },
                                      child: const Text('Clear search'),
                                    ),
                                  ),
                                ],
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.only(top: 6, bottom: 16),
                                itemCount: filtered.length,
                                itemBuilder: (_, i) {
                                  final c = filtered[i];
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
                                      final realIdx = _items.indexWhere(
                                        (item) => item.friend.id == c.friend.id,
                                      );
                                      if (realIdx != -1) {
                                        setState(() {
                                          _items[realIdx] =
                                              _items[realIdx].copyWith(unreadCount: 0);
                                        });
                                      }
                                      _emitUnreadTotal();
                                      await Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => ChatScreen(friend: c.friend),
                                        ),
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
                                            style: TextStyle(
                                              fontWeight: c.unreadCount > 0
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        if (c.friend.showVerified) ...[
                                          const SizedBox(width: 4),
                                          const VerifiedBadge(size: 15),
                                        ],
                                      ],
                                    ),
                                    subtitle: Text(
                                      preview,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontWeight: c.unreadCount > 0
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                      ),
                                    ),
                                    trailing: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        if (last != null)
                                          Text(
                                            FormatUtils.messageTime(last.createdAt),
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Theme.of(context).hintColor,
                                            ),
                                          ),
                                        if (c.unreadCount > 0) ...[
                                          const SizedBox(height: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.online,
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              c.unreadCount > 9
                                                  ? '9+'
                                                  : '${c.unreadCount}',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  );
                                },
                              ),
                  ),
          ),
        ],
      ),
    );
  }
}
