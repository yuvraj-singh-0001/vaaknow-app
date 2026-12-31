import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/network/api_client.dart';
import '../../core/network/media_uploader.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/vaaknow_avatar.dart';
import '../auth/auth_models.dart';
import 'story_models.dart';
import 'story_viewer_screen.dart';

class StoriesStrip extends StatelessWidget {
  final AppUser currentUser;
  final List<StoryGroup> groups;
  final VoidCallback onRefresh;

  const StoriesStrip({
    super.key,
    required this.currentUser,
    required this.groups,
    required this.onRefresh,
  });

  Future<void> _createStory(BuildContext context) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1200);
    if (picked == null || !context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Uploading story...')),
    );

    try {
      final uploaded = await MediaUploader.uploadFile(
        file: File(picked.path),
        folder: 'stories',
        resourceType: 'image',
      );
      await ApiClient.dio.post('/stories', data: {
        'image': uploaded.url,
        'imagePublicId': uploaded.publicId,
      });
      onRefresh();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Story shared!')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractError(e, fallback: 'Story upload failed'))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 176,
      margin: const EdgeInsets.only(top: 8, bottom: 4),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: groups.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            return GestureDetector(
              onTap: () => _createStory(context),
              child: Container(
                width: 104,
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    Expanded(
                      flex: 3,
                      child: SizedBox(
                        width: double.infinity,
                        child: currentUser.avatar.startsWith('http')
                            ? CachedNetworkImage(imageUrl: currentUser.avatar, fit: BoxFit.cover)
                            : Image.asset(
                                currentUser.gender.toLowerCase() == 'female'
                                    ? 'assets/images/avatar_female.png'
                                    : 'assets/images/avatar_male.png',
                                fit: BoxFit.cover,
                              ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          const Positioned(
                            bottom: 8,
                            child: Text('Create\nStory', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, height: 1.15)),
                          ),
                          Positioned(
                            top: -16,
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                                border: Border.all(color: Theme.of(context).cardColor, width: 3),
                              ),
                              child: const Icon(Icons.add_rounded, color: Colors.white, size: 18),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final group = groups[index - 1];
          final latest = group.stories.last;
          final isOwn = group.user.id == currentUser.id;

          return GestureDetector(
            onTap: () async {
              final changed = await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) => StoryViewerScreen(
                    groups: groups,
                    initialGroupIndex: index - 1,
                    currentUserId: currentUser.id,
                  ),
                ),
              );
              if (changed == true) onRefresh();
            },
            child: Container(
              width: 104,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: Colors.black87,
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (latest.image.startsWith('http'))
                    CachedNetworkImage(
                      imageUrl: latest.image,
                      fit: BoxFit.cover,
                      memCacheWidth: 320,
                    ),
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.black26, Colors.transparent, Colors.black54],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: group.hasUnseen ? AppColors.primary : Colors.white70,
                          width: 2.5,
                        ),
                      ),
                      child: VaaknowAvatar(
                        url: group.user.avatar,
                        gender: group.user.gender,
                        size: 30,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 8,
                    child: Text(
                      isOwn ? 'Your Story' : group.user.firstName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
