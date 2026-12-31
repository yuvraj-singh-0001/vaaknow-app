import 'dart:async';
import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/network/api_client.dart';
import '../../core/network/media_uploader.dart';
import '../../core/network/socket_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../core/widgets/vaaknow_avatar.dart';
import '../../core/widgets/verified_badge.dart';
import '../auth/auth_models.dart';
import '../auth/auth_provider.dart';
import '../profile/profile_screen.dart';
import 'chat_models.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final AppUser friend;
  const ChatScreen({super.key, required this.friend});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<ChatMessage> _messages = [];

  bool _loading = true;
  bool _isTyping = false;
  late bool _isOnline;
  String? _lastSeen;
  String? _editingId;
  bool _uploadingImg = false;
  Timer? _typingTimer;

  final List<StreamSubscription> _subs = [];

  @override
  void initState() {
    super.initState();
    _isOnline = widget.friend.isOnline;
    _lastSeen = widget.friend.lastSeen;
    _loadMessages();
    _bindSocket();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _typingTimer?.cancel();
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _bindSocket() {
    final socket = SocketService.instance;
    final meId = ref.read(authProvider).user?.id ?? '';

    _subs.add(socket.onMessage.listen((raw) {
      final msg = ChatMessage.fromJson(raw);
      if (msg.sender != widget.friend.id || !mounted) return;
      if (_messages.any((m) => m.id == msg.id)) return;
      setState(() => _messages.add(msg));
      _scrollToBottom();
      socket.emitSeen([msg.id], meId, widget.friend.id);
    }));

    _subs.add(socket.onSeenUpdate.listen((data) {
      final ids = ((data['messageIds'] as List?) ?? const []).map((e) => e.toString()).toSet();
      if (!mounted || ids.isEmpty) return;
      setState(() {
        for (var i = 0; i < _messages.length; i++) {
          if (ids.contains(_messages[i].id)) {
            _messages[i] = _messages[i].copyWith(status: 'seen');
          }
        }
      });
    }));

    _subs.add(socket.onTyping.listen((sender) {
      if (sender == widget.friend.id && mounted) setState(() => _isTyping = true);
    }));

    _subs.add(socket.onStopTyping.listen((sender) {
      if (sender == widget.friend.id && mounted) setState(() => _isTyping = false);
    }));

    _subs.add(socket.onStatusChange.listen((data) {
      if (data['userId']?.toString() == widget.friend.id && mounted) {
        setState(() {
          _isOnline = data['isOnline'] == true;
          _lastSeen = data['lastSeen']?.toString();
        });
      }
    }));

    _subs.add(socket.onMessageDeleted.listen((id) {
      if (!mounted) return;
      final idx = _messages.indexWhere((m) => m.id == id);
      if (idx != -1) {
        setState(() => _messages[idx] = _messages[idx].copyWith(isDeletedForEveryone: true));
      }
    }));

    _subs.add(socket.onMessageEdited.listen((raw) {
      final updated = ChatMessage.fromJson(raw);
      if (!mounted) return;
      final idx = _messages.indexWhere((m) => m.id == updated.id);
      if (idx != -1) setState(() => _messages[idx] = updated);
    }));
  }

  Future<void> _loadMessages() async {
    try {
      final meId = ref.read(authProvider).user?.id ?? '';
      final res = await ApiClient.dio.get('/chat/messages/${widget.friend.id}?limit=60');
      final raw = (res.data as List?) ?? const [];
      final loaded = raw.map((e) => ChatMessage.fromJson(e as Map<String, dynamic>)).toList();
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(loaded);
        _loading = false;
      });
      _scrollToBottom(jump: true);

      final unseen = loaded.where((m) => m.sender == widget.friend.id && m.status != 'seen').map((m) => m.id).toList();
      if (unseen.isNotEmpty) {
        SocketService.instance.emitSeen(unseen, meId, widget.friend.id);
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _scrollToBottom({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      final pos = _scrollCtrl.position.maxScrollExtent;
      if (jump) {
        _scrollCtrl.jumpTo(pos);
      } else {
        _scrollCtrl.animateTo(pos, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
      }
    });
  }

  void _onTyping(String value) {
    final meId = ref.read(authProvider).user?.id ?? '';
    SocketService.instance.emitTyping(meId, widget.friend.id);
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(seconds: 2), () {
      SocketService.instance.emitStopTyping(meId, widget.friend.id);
    });
  }

  void _sendText() {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    final meId = ref.read(authProvider).user?.id ?? '';
    _ctrl.clear();

    if (_editingId != null) {
      final editId = _editingId!;
      setState(() => _editingId = null);
      SocketService.instance.editMessage(
        {'messageId': editId, 'content': text, 'receiver': widget.friend.id},
        (res) {
          if (!mounted) return;
          if (res?['status'] == 'ok') {
            final idx = _messages.indexWhere((m) => m.id == editId);
            if (idx != -1) setState(() => _messages[idx] = _messages[idx].copyWith(content: text, isEdited: true));
          } else if (res?['status'] == 'profanity_error') {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Edit blocked due to inappropriate content.')),
            );
          }
        },
      );
      return;
    }

    SocketService.instance.sendMessage(
      {
        'sender': meId,
        'receiver': widget.friend.id,
        'content': text,
        'type': 'text',
      },
      (res) {
        if (!mounted || res == null) return;
        if (res['status'] == 'ok' && res['message'] is Map) {
          final msg = ChatMessage.fromJson(Map<String, dynamic>.from(res['message'] as Map));
          if (!_messages.any((m) => m.id == msg.id)) {
            setState(() => _messages.add(msg));
            _scrollToBottom();
          }
        } else if (res['status'] == 'profanity_error') {
          final deactivated = res['isDeactivated'] == true;
          final cats = (res['caughtCategories'] as List?)?.join(', ') ?? 'unsafe';
          setState(() {
            _messages.add(
              ChatMessage(
                id: DateTime.now().millisecondsSinceEpoch.toString(),
                sender: meId,
                receiver: widget.friend.id,
                content: text,
                createdAt: DateTime.now().toIso8601String(),
                isProfanityError: true,
                warningText: deactivated
                    ? 'Account suspended for 24 hours due to repeated violations.'
                    : 'Blocked ($cats). Repeated violations lead to a 24h ban.',
              ),
            );
          });
          _scrollToBottom();
          if (deactivated) {
            Future.delayed(const Duration(seconds: 2), () => ref.read(authProvider.notifier).logout());
          }
        } else if (res['error'] != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['error'].toString())));
        }
      },
    );
  }

  Future<void> _sendImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80, maxWidth: 1200);
    if (picked == null || !mounted) return;
    final meId = ref.read(authProvider).user?.id ?? '';
    setState(() => _uploadingImg = true);
    try {
      final uploaded = await MediaUploader.uploadFile(
        file: File(picked.path),
        folder: 'chat',
        resourceType: 'image',
      );
      SocketService.instance.sendMessage(
        {
          'sender': meId,
          'receiver': widget.friend.id,
          'content': '',
          'type': 'image',
          'imageUrl': uploaded.url,
          'imagePublicId': uploaded.publicId,
        },
        (res) {
          if (mounted && res?['status'] == 'ok' && res?['message'] is Map) {
            final msg = ChatMessage.fromJson(Map<String, dynamic>.from(res!['message'] as Map));
            setState(() => _messages.add(msg));
            _scrollToBottom();
          }
        },
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.extractError(e))));
      }
    } finally {
      if (mounted) setState(() => _uploadingImg = false);
    }
  }

  Future<void> _showMsgOptions(ChatMessage msg, bool isMine) async {
    if (msg.isDeletedForEveryone || msg.isProfanityError) return;
    final meId = ref.read(authProvider).user?.id ?? '';
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isMine && msg.type == 'text')
              ListTile(
                leading: const Icon(Icons.edit_rounded),
                title: const Text('Edit Message'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _editingId = msg.id;
                    _ctrl.text = msg.content;
                  });
                },
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded),
              title: const Text('Delete for Me'),
              onTap: () {
                Navigator.pop(ctx);
                SocketService.instance.emitDeleteForMe(msg.id, meId);
                setState(() => _messages.removeWhere((m) => m.id == msg.id));
              },
            ),
            if (isMine)
              ListTile(
                leading: const Icon(Icons.delete_forever_rounded, color: AppColors.danger),
                title: const Text('Delete for Everyone', style: TextStyle(color: AppColors.danger)),
                onTap: () {
                  Navigator.pop(ctx);
                  SocketService.instance.emitDeleteForEveryone(msg.id, widget.friend.id);
                  final idx = _messages.indexWhere((m) => m.id == msg.id);
                  if (idx != -1) setState(() => _messages[idx] = _messages[idx].copyWith(isDeletedForEveryone: true));
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleBlock(bool block) async {
    try {
      await ApiClient.dio.put('/chat/${block ? 'block' : 'unblock'}/${widget.friend.id}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(block ? 'User blocked' : 'User unblocked')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.extractError(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final meId = ref.watch(authProvider).user?.id ?? '';

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: GestureDetector(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: widget.friend.id))),
          child: Row(
            children: [
              VaaknowAvatar(
                url: widget.friend.avatar,
                gender: widget.friend.gender,
                size: 38,
                showOnline: true,
                isOnline: _isOnline,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(child: Text(widget.friend.fullName, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                        if (widget.friend.showVerified) ...[const SizedBox(width: 4), const VerifiedBadge(size: 14)],
                      ],
                    ),
                    Text(
                      _isTyping
                          ? 'typing...'
                          : _isOnline
                              ? 'Online'
                              : _lastSeen != null
                                  ? 'Active ${FormatUtils.relativeTime(_lastSeen)}'
                                  : 'Offline',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: (_isTyping || _isOnline) ? AppColors.online : Theme.of(context).hintColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'block') _toggleBlock(true);
              if (v == 'unblock') _toggleBlock(false);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'block', child: Text('Block User')),
              PopupMenuItem(value: 'unblock', child: Text('Unblock User')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    itemCount: _messages.length,
                    itemBuilder: (_, i) {
                      final msg = _messages[i];
                      final isMine = msg.sender == meId;

                      if (msg.isDeletedForEveryone) {
                        return Align(
                          alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Theme.of(context).dividerColor),
                            ),
                            child: Text('This message was deleted', style: TextStyle(fontStyle: FontStyle.italic, color: Theme.of(context).hintColor, fontSize: 13)),
                          ),
                        );
                      }

                      return Align(
                        alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
                        child: GestureDetector(
                          onLongPress: () => _showMsgOptions(msg, isMine),
                          child: Column(
                            crossAxisAlignment: isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                            children: [
                              Container(
                                constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.74),
                                margin: const EdgeInsets.only(top: 4),
                                padding: msg.type == 'image'
                                    ? const EdgeInsets.all(4)
                                    : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                  color: msg.isProfanityError
                                      ? AppColors.danger.withValues(alpha: 0.12)
                                      : isMine
                                          ? AppColors.primary
                                          : Theme.of(context).cardColor,
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(18),
                                    topRight: const Radius.circular(18),
                                    bottomLeft: Radius.circular(isMine ? 18 : 4),
                                    bottomRight: Radius.circular(isMine ? 4 : 18),
                                  ),
                                  border: msg.isProfanityError
                                      ? Border.all(color: AppColors.danger.withValues(alpha: 0.5))
                                      : null,
                                ),
                                child: msg.type == 'image' && msg.imageUrl.startsWith('http')
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(14),
                                        child: CachedNetworkImage(imageUrl: msg.imageUrl, width: 220, fit: BoxFit.cover),
                                      )
                                    : Text(
                                        msg.content,
                                        style: TextStyle(
                                          color: msg.isProfanityError
                                              ? AppColors.danger
                                              : isMine
                                                  ? Colors.white
                                                  : null,
                                          fontSize: 15,
                                        ),
                                      ),
                              ),
                              if (msg.isProfanityError && msg.warningText != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2, bottom: 4),
                                  child: Text(
                                    msg.warningText!,
                                    style: const TextStyle(color: AppColors.danger, fontSize: 11, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              Padding(
                                padding: const EdgeInsets.only(top: 2, bottom: 4, left: 4, right: 4),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(FormatUtils.messageTime(msg.createdAt), style: TextStyle(fontSize: 10.5, color: Theme.of(context).hintColor)),
                                    if (msg.isEdited)
                                      Text(' · edited', style: TextStyle(fontSize: 10.5, fontStyle: FontStyle.italic, color: Theme.of(context).hintColor)),
                                    if (isMine && !msg.isProfanityError) ...[
                                      const SizedBox(width: 4),
                                      Icon(
                                        msg.status == 'sent' ? Icons.check_rounded : Icons.done_all_rounded,
                                        size: 14,
                                        color: msg.status == 'seen' ? AppColors.primary : Theme.of(context).hintColor,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (_editingId != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              color: AppColors.primary.withValues(alpha: 0.1),
              child: Row(
                children: [
                  const Text('Editing message...', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 13)),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      setState(() {
                        _editingId = null;
                        _ctrl.clear();
                      });
                    },
                  ),
                ],
              ),
            ),
          Container(
            padding: EdgeInsets.fromLTRB(8, 8, 8, MediaQuery.of(context).padding.bottom + 8),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: _uploadingImg ? null : _sendImage,
                  icon: _uploadingImg
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.image_rounded, color: AppColors.primary),
                ),
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    onChanged: _onTyping,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendText(),
                    decoration: const InputDecoration(
                      hintText: 'Message...',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filled(
                  onPressed: _sendText,
                  style: IconButton.styleFrom(backgroundColor: AppColors.primary),
                  icon: const Icon(Icons.send_rounded, color: Colors.white, size: 19),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
