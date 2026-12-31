import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/network/api_client.dart';
import '../../core/network/media_uploader.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/widgets/vaaknow_avatar.dart';
import '../../core/widgets/verified_badge.dart';
import '../auth/auth_models.dart';
import '../auth/auth_provider.dart';
import '../chat/chat_screen.dart';
import '../feed/post_card.dart';
import '../feed/post_models.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  final String? userId; // null = current logged-in user
  const ProfileScreen({super.key, this.userId});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  AppUser? _profileUser;
  List<PostModel> _posts = [];
  bool _loading = true;
  bool _uploadingAvatar = false;

  bool get _isSelf =>
      widget.userId == null || widget.userId == ref.read(authProvider).user?.id;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final currentUser = ref.read(authProvider).user;
    if (currentUser == null) return;
    final targetId = widget.userId ?? currentUser.id;

    try {
      final results = await Future.wait([
        _isSelf
            ? ApiClient.dio.get('/auth/me')
            : ApiClient.dio.get('/users/$targetId'),
        ApiClient.dio.get('/posts/user/$targetId?limit=20'),
      ]);

      final userJson = (results[0].data as Map<String, dynamic>)['user'] as Map<String, dynamic>;
      final postList = ((results[1].data as Map<String, dynamic>)['posts'] as List?) ?? const [];

      final parsedUser = AppUser.fromJson(userJson);
      if (_isSelf) {
        ref.read(authProvider.notifier).updateUser(parsedUser);
      }

      if (!mounted) return;
      setState(() {
        _profileUser = parsedUser;
        _posts = postList.map((e) => PostModel.fromJson(e as Map<String, dynamic>)).toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          if (_isSelf) _profileUser = currentUser;
          _loading = false;
        });
      }
    }
  }

  Future<void> _changeAvatar() async {
    if (!_isSelf) return;
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 800);
    if (picked == null || !mounted) return;

    setState(() => _uploadingAvatar = true);
    try {
      final uploaded = await MediaUploader.uploadFile(
        file: File(picked.path),
        folder: 'avatars',
        resourceType: 'image',
      );
      final res = await ApiClient.dio.put('/auth/profile-picture', data: {
        'avatar': uploaded.url,
        'avatarPublicId': uploaded.publicId,
      });
      final fresh = AppUser.fromJson((res.data as Map<String, dynamic>)['user'] as Map<String, dynamic>);
      await ref.read(authProvider.notifier).updateUser(fresh);
      if (mounted) setState(() => _profileUser = fresh);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.extractError(e))));
      }
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _editDetails() async {
    final u = _profileUser;
    if (u == null) return;
    final bioCtrl = TextEditingController(text: u.bio);
    final workCtrl = TextEditingController(text: u.workplace);
    final eduCtrl = TextEditingController(text: u.education);
    final locCtrl = TextEditingController(text: u.location);
    final homeCtrl = TextEditingController(text: u.hometown);

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Edit Profile', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              TextField(controller: bioCtrl, maxLength: 101, maxLines: 2, decoration: const InputDecoration(labelText: 'Bio')),
              const SizedBox(height: 10),
              TextField(controller: workCtrl, decoration: const InputDecoration(labelText: 'Workplace / School')),
              const SizedBox(height: 10),
              TextField(controller: eduCtrl, decoration: const InputDecoration(labelText: 'Education')),
              const SizedBox(height: 10),
              TextField(controller: locCtrl, decoration: const InputDecoration(labelText: 'Current City')),
              const SizedBox(height: 10),
              TextField(controller: homeCtrl, decoration: const InputDecoration(labelText: 'Hometown')),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(48)),
                child: const Text('Save Changes'),
              ),
            ],
          ),
        ),
      ),
    );
    if (saved != true) return;
    try {
      final res = await ApiClient.dio.put('/auth/profile', data: {
        'bio': bioCtrl.text.trim(),
        'workplace': workCtrl.text.trim(),
        'education': eduCtrl.text.trim(),
        'location': locCtrl.text.trim(),
        'hometown': homeCtrl.text.trim(),
      });
      final fresh = AppUser.fromJson((res.data as Map<String, dynamic>)['user'] as Map<String, dynamic>);
      await ref.read(authProvider.notifier).updateUser(fresh);
      if (mounted) setState(() => _profileUser = fresh);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.extractError(e))));
      }
    }
  }

  Future<void> _friendAction(String endpoint, String method, String nextStatus) async {
    final u = _profileUser;
    if (u == null) return;
    setState(() => _profileUser = u.copyWith(status: nextStatus));
    try {
      if (method == 'POST') {
        await ApiClient.dio.post('/friends/$endpoint/${u.id}');
      } else if (method == 'PUT') {
        await ApiClient.dio.put('/friends/$endpoint/${u.id}');
      } else {
        await ApiClient.dio.delete('/friends/$endpoint/${u.id}');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _profileUser = u);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.extractError(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(authProvider).user;
    final themeMode = ref.watch(themeModeProvider);
    final user = _profileUser ?? (_isSelf ? currentUser : null);

    if (_loading && user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (user == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('User not found.')));
    }

    final photos = _posts.where((p) => p.image.startsWith('http')).toList();

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isSelf ? 'Profile' : user.fullName),
          actions: [
            if (_isSelf) ...[
              IconButton(
                tooltip: 'Toggle Theme',
                onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
                icon: Icon(themeMode == ThemeMode.dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
              ),
              IconButton(
                tooltip: 'Log Out',
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Log Out?'),
                      content: Text('Log out from ${user.fullName}?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                          child: const Text('Log Out'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) ref.read(authProvider.notifier).logout();
                },
                icon: const Icon(Icons.logout_rounded, color: AppColors.danger),
              ),
            ],
          ],
        ),
        body: NestedScrollView(
          headerSliverBuilder: (_, _) => [
            SliverToBoxAdapter(
              child: Container(
                color: Theme.of(context).cardColor,
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: _isSelf ? _changeAvatar : null,
                      child: Stack(
                        children: [
                          VaaknowAvatar(url: user.avatar, gender: user.gender, size: 96, hasBorder: true),
                          if (_isSelf)
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                                child: _uploadingAvatar
                                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                    : const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 16),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(user.fullName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                        if (user.showVerified) ...[const SizedBox(width: 6), const VerifiedBadge(size: 20)],
                      ],
                    ),
                    if (user.bio.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(user.bio, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).hintColor, fontSize: 14)),
                    ],
                    const SizedBox(height: 14),
                    if (_isSelf)
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _editDetails,
                              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                              icon: const Icon(Icons.edit_rounded, size: 18),
                              label: const Text('Edit Profile'),
                            ),
                          ),
                        ],
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: user.status == 'friends'
                                ? OutlinedButton.icon(
                                    onPressed: () => _friendAction('unfriend', 'DELETE', 'none'),
                                    icon: const Icon(Icons.person_remove_rounded, size: 18),
                                    label: const Text('Unfriend'),
                                  )
                                : user.status == 'request_sent'
                                    ? OutlinedButton.icon(
                                        onPressed: () => _friendAction('cancel', 'DELETE', 'none'),
                                        icon: const Icon(Icons.schedule_rounded, size: 18),
                                        label: const Text('Cancel Request'),
                                      )
                                    : user.status == 'request_received'
                                        ? FilledButton.icon(
                                            onPressed: () => _friendAction('accept', 'PUT', 'friends'),
                                            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                                            icon: const Icon(Icons.check_rounded, size: 18),
                                            label: const Text('Accept'),
                                          )
                                        : FilledButton.icon(
                                            onPressed: () => _friendAction('request', 'POST', 'request_sent'),
                                            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                                            icon: const Icon(Icons.person_add_rounded, size: 18),
                                            label: const Text('Add Mitra'),
                                          ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: (currentUser?.isParent ?? false)
                                  ? null
                                  : () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(friend: user))),
                              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                              label: const Text('Message'),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SliverPersistentHeader(
              pinned: true,
              delegate: _TabHeaderDelegate(
                TabBar(
                  tabs: [
                    Tab(text: 'Chirps'),
                    Tab(text: 'About'),
                    Tab(text: 'Photos'),
                  ],
                ),
              ),
            ),
          ],
          body: TabBarView(
            children: [
              _posts.isEmpty
                  ? const Center(child: Text('No chirps yet.'))
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: _posts.length,
                      itemBuilder: (_, i) {
                        final p = _posts[i];
                        return PostCard(
                          post: p,
                          currentUser: currentUser ?? user,
                          onLike: () async {
                            try {
                              final res = await ApiClient.dio.put('/posts/${p.id}/like');
                              final data = res.data as Map<String, dynamic>;
                              if (mounted) {
                                setState(() {
                                  _posts[i] = _posts[i].copyWith(
                                    hasLiked: data['hasLiked'] == true,
                                    likesCount: (data['likesCount'] as num?)?.toInt() ?? _posts[i].likesCount,
                                  );
                                });
                              }
                            } catch (_) {}
                          },
                          onCommentAdded: () {
                            setState(() {
                              _posts[i] = _posts[i].copyWith(commentsCount: _posts[i].commentsCount + 1);
                            });
                          },
                          onDeleted: (id) => setState(() => _posts.removeWhere((x) => x.id == id)),
                          onEdited: (id, content) {
                            final idx = _posts.indexWhere((x) => x.id == id);
                            if (idx != -1) setState(() => _posts[idx] = _posts[idx].copyWith(content: content));
                          },
                        );
                      },
                    ),
              ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  _infoTile(Icons.work_outline_rounded, 'Workplace', user.workplace),
                  _infoTile(Icons.school_outlined, 'Education', user.education),
                  _infoTile(Icons.location_on_outlined, 'Current City', user.location),
                  _infoTile(Icons.home_outlined, 'Hometown', user.hometown),
                  _infoTile(Icons.badge_outlined, 'Role', user.role == 'parent' ? 'Parent' : 'Student'),
                ],
              ),
              photos.isEmpty
                  ? const Center(child: Text('No photos yet.'))
                  : GridView.builder(
                      padding: const EdgeInsets.all(6),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 4,
                        mainAxisSpacing: 4,
                      ),
                      itemCount: photos.length,
                      itemBuilder: (_, i) => ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: CachedNetworkImage(imageUrl: photos[i].image, fit: BoxFit.cover, memCacheWidth: 320),
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoTile(IconData icon, String label, String value) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Icon(icon, color: AppColors.primary),
        title: Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
        subtitle: Text(value.isEmpty ? 'Not added' : value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
      ),
    );
  }
}

class _TabHeaderDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  const _TabHeaderDelegate(this.tabBar);

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(color: Theme.of(context).cardColor, child: tabBar);
  }

  @override
  bool shouldRebuild(covariant _TabHeaderDelegate oldDelegate) => false;
}
