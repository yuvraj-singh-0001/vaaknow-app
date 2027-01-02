import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../core/widgets/report_sheet.dart';
import '../../core/widgets/vaaknow_avatar.dart';
import '../../core/widgets/verified_badge.dart';
import '../auth/auth_models.dart';
import '../profile/profile_screen.dart';
import 'comments_sheet.dart';
import 'post_models.dart';

class PostCard extends StatelessWidget {
  final PostModel post;
  final AppUser currentUser;
  final VoidCallback onLike;
  final VoidCallback onCommentAdded;
  final void Function(String postId)? onDeleted;
  final void Function(String postId, String newContent)? onEdited;

  const PostCard({
    super.key,
    required this.post,
    required this.currentUser,
    required this.onLike,
    required this.onCommentAdded,
    this.onDeleted,
    this.onEdited,
  });

  bool get _isOwner => post.user.id == currentUser.id;

  Future<void> _editPost(BuildContext context) async {
    final ctrl = TextEditingController(text: post.content);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Chirp'),
        content: TextField(
          controller: ctrl,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'Update your post...'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == null) return;
    try {
      await ApiClient.dio.put('/posts/${post.id}/edit', data: {'content': saved});
      onEdited?.call(post.id, saved);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.extractError(e))));
      }
    }
  }

  Future<void> _deletePost(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Chirp?'),
        content: const Text('This post will be permanently deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ApiClient.dio.delete('/posts/${post.id}');
      onDeleted?.call(post.id);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.extractError(e))));
      }
    }
  }

  void _openComments(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => CommentsSheet(
        postId: post.id,
        canComment: !currentUser.isParent,
        onCommentAdded: onCommentAdded,
      ),
    );
  }

  void _openProfile(BuildContext context) {
    if (post.user.id.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProfileScreen(userId: post.user.id == currentUser.id ? null : post.user.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).dividerColor, width: 0.7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 4, 8),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => _openProfile(context),
                  child: VaaknowAvatar(url: post.user.avatar, gender: post.user.gender, size: 42),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: () => _openProfile(context),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                post.user.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                              ),
                            ),
                            if (post.user.showVerified) ...[
                              const SizedBox(width: 4),
                              const VerifiedBadge(size: 16),
                            ],
                          ],
                        ),
                        Text(
                          '${FormatUtils.relativeTime(post.createdAt)}${post.editedAt != null ? ' · Edited' : ''}',
                          style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                        ),
                      ],
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') _editPost(context);
                    if (value == 'delete') _deletePost(context);
                    if (value == 'report_post') {
                      ReportSheet.show(
                        context,
                        targetType: 'post',
                        targetId: post.id,
                        title: 'Report Chirp',
                      );
                    }
                    if (value == 'report_user') {
                      ReportSheet.show(
                        context,
                        targetType: 'user',
                        targetId: post.user.id,
                        title: 'Report ${post.user.firstName}',
                      );
                    }
                  },
                  itemBuilder: (_) => _isOwner
                      ? const [
                          PopupMenuItem(value: 'edit', child: Text('Edit Chirp')),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text(
                              'Delete Chirp',
                              style: TextStyle(color: AppColors.danger),
                            ),
                          ),
                        ]
                      : [
                          const PopupMenuItem(
                            value: 'report_post',
                            child: Text('Report Chirp'),
                          ),
                          PopupMenuItem(
                            value: 'report_user',
                            child: Text(
                              'Report ${post.user.firstName}',
                              style: const TextStyle(color: AppColors.danger),
                            ),
                          ),
                        ],
                ),
              ],
            ),
          ),

          // Text content
          if (post.content.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 10),
              child: Text(post.content, style: const TextStyle(fontSize: 15, height: 1.4)),
            ),

          // Image media
          if (post.image.startsWith('http'))
            ClipRect(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: CachedNetworkImage(
                  imageUrl: post.image,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  placeholder: (_, _) => Container(height: 220, color: Theme.of(context).scaffoldBackgroundColor),
                  errorWidget: (_, _, _) => const SizedBox(height: 120, child: Center(child: Icon(Icons.broken_image_outlined))),
                ),
              ),
            ),

          // Stats row
          if (post.likesCount > 0 || post.commentsCount > 0 || post.sharesCount > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
              child: Row(
                children: [
                  if (post.likesCount > 0) ...[
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                      child: const Icon(Icons.thumb_up_rounded, size: 10, color: Colors.white),
                    ),
                    const SizedBox(width: 5),
                    Text(FormatUtils.formatCount(post.likesCount), style: TextStyle(fontSize: 12.5, color: Theme.of(context).hintColor)),
                  ],
                  const Spacer(),
                  if (post.commentsCount > 0)
                    GestureDetector(
                      onTap: () => _openComments(context),
                      child: Text(
                        '${FormatUtils.formatCount(post.commentsCount)} comments',
                        style: TextStyle(fontSize: 12.5, color: Theme.of(context).hintColor),
                      ),
                    ),
                  if (post.sharesCount > 0) ...[
                    const SizedBox(width: 10),
                    Text(
                      '${FormatUtils.formatCount(post.sharesCount)} shares',
                      style: TextStyle(fontSize: 12.5, color: Theme.of(context).hintColor),
                    ),
                  ],
                ],
              ),
            ),

          const Divider(height: 1, indent: 12, endIndent: 12),

          // Action buttons
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: currentUser.isParent
                        ? null
                        : () {
                            HapticFeedback.lightImpact();
                            onLike();
                          },
                    icon: Icon(
                      post.hasLiked ? Icons.thumb_up_rounded : Icons.thumb_up_outlined,
                      size: 19,
                      color: post.hasLiked ? AppColors.primary : null,
                    ),
                    label: Text(
                      'Like',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: post.hasLiked ? AppColors.primary : null,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: TextButton.icon(
                    onPressed: () => _openComments(context),
                    icon: const Icon(Icons.mode_comment_outlined, size: 19),
                    label: const Text('Comment', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ),
                Expanded(
                  child: TextButton.icon(
                    onPressed: currentUser.isParent
                        ? null
                        : () async {
                            try {
                              await ApiClient.dio.put('/posts/${post.id}/share');
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Chirp shared!')),
                                );
                              }
                            } catch (_) {}
                          },
                    icon: const Icon(Icons.share_outlined, size: 19),
                    label: const Text('Share', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
