import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/network/api_client.dart';
import '../../core/network/media_uploader.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/format_utils.dart';
import '../../core/widgets/vaaknow_avatar.dart';
import '../../core/widgets/verified_badge.dart';
import '../auth/auth_models.dart';
import '../auth/auth_provider.dart';
import '../chat/chat_screen.dart';
import '../feed/create_post_screen.dart';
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
  int? _mitraCount;
  int _activeTab = 0; // 0 = Chirps, 1 = About, 2 = Photos, 3 = Reels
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
        ApiClient.dio.get('/posts/user/$targetId?limit=40'),
      ]);

      final userJson =
          (results[0].data as Map<String, dynamic>)['user'] as Map<String, dynamic>;
      final postList =
          ((results[1].data as Map<String, dynamic>)['posts'] as List?) ?? const [];

      int? friendsCount;
      if (_isSelf) {
        try {
          final fRes = await ApiClient.dio.get('/friends');
          final fData = fRes.data;
          if (fData is Map<String, dynamic> && fData['friends'] is List) {
            friendsCount = (fData['friends'] as List).length;
          }
        } catch (_) {}
      }

      final parsedUser = AppUser.fromJson(userJson);
      if (_isSelf) {
        ref.read(authProvider.notifier).updateUser(parsedUser);
      }

      if (!mounted) return;
      setState(() {
        _profileUser = parsedUser;
        _posts = postList
            .map((e) => PostModel.fromJson(e as Map<String, dynamic>))
            .toList();
        if (friendsCount != null) _mitraCount = friendsCount;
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
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 800,
    );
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
      final fresh = AppUser.fromJson(
        (res.data as Map<String, dynamic>)['user'] as Map<String, dynamic>,
      );
      await ref.read(authProvider.notifier).updateUser(fresh);
      if (mounted) setState(() => _profileUser = fresh);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractError(e))),
        );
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
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Edit Profile',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: bioCtrl,
                maxLength: 101,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Bio',
                  prefixIcon: Icon(Icons.edit_note_rounded),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: workCtrl,
                decoration: const InputDecoration(
                  labelText: 'Workplace / School',
                  prefixIcon: Icon(Icons.work_outline_rounded),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: eduCtrl,
                decoration: const InputDecoration(
                  labelText: 'Education',
                  prefixIcon: Icon(Icons.school_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: locCtrl,
                decoration: const InputDecoration(
                  labelText: 'Lives in (Current City)',
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: homeCtrl,
                decoration: const InputDecoration(
                  labelText: 'From (Hometown)',
                  prefixIcon: Icon(Icons.home_outlined),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Save Changes',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                ),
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
      final fresh = AppUser.fromJson(
        (res.data as Map<String, dynamic>)['user'] as Map<String, dynamic>,
      );
      await ref.read(authProvider.notifier).updateUser(fresh);
      if (mounted) setState(() => _profileUser = fresh);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractError(e))),
        );
      }
    }
  }

  Future<void> _friendAction(
    String endpoint,
    String method,
    String nextStatus,
  ) async {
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractError(e))),
        );
      }
    }
  }

  void _confirmLogout(AppUser user) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Log Out?'),
        content: Text('Log out from ${user.fullName}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
    if (ok == true) ref.read(authProvider.notifier).logout();
  }

  Future<void> _confirmDeleteAccount(AppUser user) async {
    final pwdCtrl = TextEditingController();
    bool obscure = true;
    bool deleting = false;
    String? errText;

    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: !deleting,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.delete_forever_rounded, color: AppColors.danger),
              SizedBox(width: 8),
              Expanded(child: Text('Delete Account?')),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'This will permanently delete ${user.fullName}, all Chirps, Reels, Stories, messages, Mitra connections, uploaded media, and game progress. This cannot be undone.',
                  style: const TextStyle(fontSize: 13.5, height: 1.45),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: pwdCtrl,
                  obscureText: obscure,
                  enabled: !deleting,
                  decoration: InputDecoration(
                    labelText: 'Confirm Password',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () => setModalState(() => obscure = !obscure),
                    ),
                    errorText: errText,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: deleting ? null : () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: deleting
                  ? null
                  : () async {
                      final pwd = pwdCtrl.text;
                      if (pwd.isEmpty) {
                        setModalState(
                          () => errText = 'Please enter your password.',
                        );
                        return;
                      }
                      setModalState(() {
                        deleting = true;
                        errText = null;
                      });
                      final err = await ref
                          .read(authProvider.notifier)
                          .deleteAccount(pwd);
                      if (!ctx.mounted) return;
                      if (err != null) {
                        setModalState(() {
                          deleting = false;
                          errText = err;
                        });
                      } else {
                        Navigator.pop(ctx, true);
                      }
                    },
              child: deleting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Delete Permanently'),
            ),
          ],
        ),
      ),
    );

    pwdCtrl.dispose();
    if (deleted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your account has been permanently deleted.'),
        ),
      );
    }
  }

  void _openPhotoViewer(String imageUrl) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                child: CachedNetworkImage(imageUrl: imageUrl, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: MediaQuery.of(ctx).padding.top + 8,
              right: 12,
              child: IconButton(
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _coverActionBtn({
    required IconData icon,
    required VoidCallback onTap,
    required String tooltip,
    Color iconColor = Colors.white,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withValues(alpha: 0.30),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, color: iconColor, size: 19),
          ),
        ),
      ),
    );
  }

  Widget _buildAtAGlanceCard(AppUser user, bool isDark) {
    final rows = <Widget>[];
    if (user.location.isNotEmpty) {
      rows.add(_glanceRow(Icons.location_on_outlined, 'Lives in ', user.location, isDark));
    }
    if (user.hometown.isNotEmpty) {
      rows.add(_glanceRow(Icons.home_outlined, 'From ', user.hometown, isDark));
    }
    if (user.education.isNotEmpty) {
      rows.add(_glanceRow(Icons.school_outlined, 'Studies at ', user.education, isDark));
    }
    if (user.workplace.isNotEmpty) {
      rows.add(_glanceRow(Icons.work_outline_rounded, 'At ', user.workplace, isDark));
    }

    if (rows.isEmpty) {
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            _isSelf
                ? 'Add your city, school, or hometown to complete your profile.'
                : 'No details added yet.',
            style: TextStyle(
              fontSize: 13.5,
              color: Theme.of(context).hintColor,
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'At a glance',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
              ),
              GestureDetector(
                onTap: () => _isSelf ? _editDetails() : setState(() => _activeTab = 1),
                child: Text(
                  _isSelf ? 'Edit' : 'See all',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...rows,
        ],
      ),
    );
  }

  Widget _glanceRow(IconData icon, String prefix, String value, bool isDark) {
    final textColor = isDark ? AppColors.darkText : const Color(0xFF1E293B);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(
            icon,
            size: 20,
            color: isDark ? AppColors.darkSubtext : const Color(0xFF475569),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: TextStyle(fontSize: 14.2, color: textColor),
                children: [
                  TextSpan(
                    text: prefix,
                    style: TextStyle(
                      color: isDark ? AppColors.darkSubtext : const Color(0xFF475569),
                    ),
                  ),
                  TextSpan(
                    text: value,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPillTabs(bool isDark) {
    final tabs = ['Chirps', 'About', 'Photos', 'Reels'];
    return Container(
      width: double.infinity,
      color: Theme.of(context).cardColor,
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: List.generate(tabs.length, (i) {
            final active = _activeTab == i;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => setState(() => _activeTab = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  decoration: BoxDecoration(
                    color: active
                        ? (isDark
                            ? AppColors.primary.withValues(alpha: 0.24)
                            : const Color(0xFFE7F3FF))
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Text(
                    tabs[i],
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                      color: active
                          ? AppColors.primary
                          : (isDark ? AppColors.darkSubtext : const Color(0xFF475569)),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildAboutSection(AppUser user, bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Theme.of(context).dividerColor, width: 0.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Profile Details',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    if (_isSelf)
                      TextButton.icon(
                        onPressed: _editDetails,
                        icon: const Icon(Icons.edit_rounded, size: 16),
                        label: const Text('Edit'),
                      ),
                  ],
                ),
                const Divider(height: 16),
                _aboutRow(Icons.edit_note_rounded, 'Bio', user.bio, isDark),
                _aboutRow(Icons.work_outline_rounded, 'Workplace / School', user.workplace, isDark),
                _aboutRow(Icons.school_outlined, 'Education', user.education, isDark),
                _aboutRow(Icons.location_on_outlined, 'Current City', user.location, isDark),
                _aboutRow(Icons.home_outlined, 'Hometown', user.hometown, isDark),
                if (user.gender.isNotEmpty)
                  _aboutRow(
                    Icons.person_outline_rounded,
                    'Gender',
                    '${user.gender[0].toUpperCase()}${user.gender.substring(1)}',
                    isDark,
                  ),
              ],
            ),
          ),
          if (_isSelf) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF2B1416)
                    : const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF7F1D1D)
                      : const Color(0xFFFECACA),
                  width: 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.shield_outlined,
                        color: AppColors.danger,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Account & Data',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? const Color(0xFFFCA5A5)
                              : const Color(0xFF991B1B),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Permanently delete your account, Chirps, Reels, Stories, chats, media, and game progress.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: isDark
                          ? const Color(0xFFFECACA)
                          : const Color(0xFF7F1D1D),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => _confirmDeleteAccount(user),
                    icon: const Icon(Icons.delete_forever_rounded, size: 19),
                    label: const Text(
                      'Delete Account',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _aboutRow(IconData icon, String label, String value, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                ),
                const SizedBox(height: 2),
                Text(
                  value.isEmpty ? 'Not added yet' : value,
                  style: TextStyle(
                    fontSize: 14.8,
                    fontWeight: value.isEmpty ? FontWeight.w500 : FontWeight.w700,
                    color: value.isEmpty ? Theme.of(context).hintColor : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotosGrid(List<PostModel> photos) {
    if (photos.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 64),
        child: Column(
          children: [
            Icon(Icons.photo_library_outlined, size: 46, color: Colors.grey),
            SizedBox(height: 8),
            Text('No photos shared yet.'),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 6,
          mainAxisSpacing: 6,
        ),
        itemCount: photos.length,
        itemBuilder: (_, i) => GestureDetector(
          onTap: () => _openPhotoViewer(photos[i].image),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: CachedNetworkImage(
              imageUrl: photos[i].image,
              fit: BoxFit.cover,
              memCacheWidth: 360,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReelsGrid(List<PostModel> reels) {
    if (reels.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 64),
        child: Column(
          children: [
            Icon(Icons.video_library_outlined, size: 46, color: Colors.grey),
            SizedBox(height: 8),
            Text('No reels shared yet.'),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 0.72,
        ),
        itemCount: reels.length,
        itemBuilder: (_, i) {
          final r = reels[i];
          return ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF0F172A), Color(0xFF1E3A5F)],
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const Center(
                    child: Icon(
                      Icons.play_circle_fill_rounded,
                      color: Colors.white70,
                      size: 46,
                    ),
                  ),
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 10,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (r.content.isNotEmpty)
                          Text(
                            r.content,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.visibility_rounded,
                                color: Colors.white70, size: 13),
                            const SizedBox(width: 4),
                            Text(
                              FormatUtils.formatCount(r.viewsCount),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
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

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(authProvider).user;
    final themeMode = ref.watch(themeModeProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = _profileUser ?? (_isSelf ? currentUser : null);

    if (_loading && user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (user == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('User not found.')),
      );
    }

    final photos = _posts.where((p) => p.image.startsWith('http')).toList();
    final reels = _posts.where((p) => p.video.startsWith('http')).toList();
    final topPad = MediaQuery.paddingOf(context).top;
    const coverHeight = 148.0;
    const avatarSize = 116.0;

    final statsParts = <String>[
      '${_posts.length} ${_posts.length == 1 ? 'Chirp' : 'Chirps'}',
      '${photos.length} ${photos.length == 1 ? 'Photo' : 'Photos'}',
      if (_mitraCount != null)
        '$_mitraCount ${_mitraCount == 1 ? 'Mitra' : 'Mitras'}',
    ];

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        color: AppColors.primary,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // Modern cover banner + overlapping profile picture + info header
            SliverToBoxAdapter(
              child: Container(
                color: Theme.of(context).cardColor,
                child: Column(
                  children: [
                    // Cover + Avatar Stack
                    SizedBox(
                      height: topPad + coverHeight + (avatarSize / 2) - 8,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // Branded gradient cover banner
                          Container(
                            height: topPad + coverHeight,
                            width: double.infinity,
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFF0F2B5B),
                                  Color(0xFF1877F2),
                                  Color(0xFF38BDF8),
                                ],
                              ),
                            ),
                            child: Stack(
                              children: [
                                Positioned(
                                  right: -30,
                                  top: -20,
                                  child: Icon(
                                    Icons.shield_rounded,
                                    size: 190,
                                    color: Colors.white.withValues(alpha: 0.08),
                                  ),
                                ),
                                Positioned(
                                  left: -24,
                                  bottom: -30,
                                  child: Container(
                                    width: 120,
                                    height: 120,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: const Color(0xFFF59E0B)
                                          .withValues(alpha: 0.14),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Top cover actions
                          Positioned(
                            left: 12,
                            right: 12,
                            top: topPad + 8,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                if (!_isSelf)
                                  _coverActionBtn(
                                    icon: Icons.arrow_back_rounded,
                                    tooltip: 'Back',
                                    onTap: () => Navigator.of(context).maybePop(),
                                  )
                                else
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.28),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.18),
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Image.asset(
                                          'assets/images/app_icon.png',
                                          width: 18,
                                          height: 18,
                                        ),
                                        const SizedBox(width: 6),
                                        RichText(
                                          text: const TextSpan(
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -0.3,
                                            ),
                                            children: [
                                              TextSpan(
                                                text: 'Vaak',
                                                style: TextStyle(color: Colors.white),
                                              ),
                                              TextSpan(
                                                text: 'now.',
                                                style: TextStyle(
                                                  color: Color(0xFFFBBF24),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                if (_isSelf)
                                  Row(
                                    children: [
                                      _coverActionBtn(
                                        icon: Icons.edit_outlined,
                                        tooltip: 'Edit Profile',
                                        onTap: _editDetails,
                                      ),
                                      const SizedBox(width: 8),
                                      _coverActionBtn(
                                        icon: themeMode == ThemeMode.dark
                                            ? Icons.light_mode_rounded
                                            : Icons.dark_mode_rounded,
                                        tooltip: 'Toggle Theme',
                                        onTap: () => ref
                                            .read(themeModeProvider.notifier)
                                            .toggle(),
                                      ),
                                      const SizedBox(width: 8),
                                      _coverActionBtn(
                                        icon: Icons.logout_rounded,
                                        tooltip: 'Log Out',
                                        iconColor: const Color(0xFFFFD1D1),
                                        onTap: () => _confirmLogout(user),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),

                          // Curved white transition lip at bottom of cover
                          Positioned(
                            left: 0,
                            right: 0,
                            top: topPad + coverHeight - 16,
                            child: Container(
                              height: 20,
                              decoration: BoxDecoration(
                                color: Theme.of(context).cardColor,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(24),
                                ),
                              ),
                            ),
                          ),

                          // Overlapping circular profile picture + camera badge
                          Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            child: Center(
                              child: GestureDetector(
                                onTap: _isSelf ? _changeAvatar : null,
                                child: Stack(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(4.5),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).cardColor,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.16),
                                            blurRadius: 18,
                                            offset: const Offset(0, 6),
                                          ),
                                        ],
                                      ),
                                      child: VaaknowAvatar(
                                        url: user.avatar,
                                        gender: user.gender,
                                        size: avatarSize - 9,
                                      ),
                                    ),
                                    if (_isSelf)
                                      Positioned(
                                        right: 4,
                                        bottom: 4,
                                        child: Container(
                                          padding: const EdgeInsets.all(7),
                                          decoration: BoxDecoration(
                                            color: isDark
                                                ? const Color(0xFF2D3138)
                                                : const Color(0xFFE4E6EB),
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Theme.of(context).cardColor,
                                              width: 2.5,
                                            ),
                                          ),
                                          child: _uploadingAvatar
                                              ? const SizedBox(
                                                  width: 15,
                                                  height: 15,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                  ),
                                                )
                                              : Icon(
                                                  Icons.camera_alt_rounded,
                                                  size: 16,
                                                  color: isDark
                                                      ? Colors.white
                                                      : const Color(0xFF1C1E21),
                                                ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Name + Verified badge
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              user.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                          ),
                          if (user.showVerified) ...[
                            const SizedBox(width: 6),
                            const VerifiedBadge(size: 20),
                          ],
                        ],
                      ),
                    ),
                    // Bio subtitle (only shown when user has added a bio)
                    if (user.bio.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Text(
                          user.bio,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.8,
                            color: Theme.of(context).hintColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),

                    // Real live stats row (zero fake numbers!)
                    Text(
                      statsParts.join('  •  '),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.darkText
                            : const Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Side-by-side modern action buttons
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                      child: _isSelf
                          ? Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 44,
                                    child: FilledButton.icon(
                                      onPressed: _editDetails,
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.primary,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(11),
                                        ),
                                      ),
                                      icon: const Icon(Icons.edit_rounded,
                                          size: 18),
                                      label: const Text(
                                        'Edit Profile',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                if (!user.isParent) ...[
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: SizedBox(
                                      height: 44,
                                      child: FilledButton.tonalIcon(
                                        onPressed: () async {
                                          final created =
                                              await Navigator.of(context)
                                                  .push<bool>(
                                            MaterialPageRoute(
                                              builder: (_) => CreatePostScreen(
                                                currentUser: user,
                                              ),
                                            ),
                                          );
                                          if (created == true) _load();
                                        },
                                        style: FilledButton.styleFrom(
                                          backgroundColor: isDark
                                              ? const Color(0xFF2D3138)
                                              : const Color(0xFFE4E8EE),
                                          foregroundColor: isDark
                                              ? Colors.white
                                              : const Color(0xFF1C1E21),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(11),
                                          ),
                                        ),
                                        icon: const Icon(Icons.add_rounded,
                                            size: 20),
                                        label: const Text(
                                          'Create',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            )
                          : Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 44,
                                    child: user.status == 'friends'
                                        ? OutlinedButton.icon(
                                            onPressed: () => _friendAction(
                                                'unfriend', 'DELETE', 'none'),
                                            style: OutlinedButton.styleFrom(
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(11),
                                              ),
                                            ),
                                            icon: const Icon(
                                                Icons.person_remove_rounded,
                                                size: 18),
                                            label: const Text('Unfriend'),
                                          )
                                        : user.status == 'request_sent'
                                            ? OutlinedButton.icon(
                                                onPressed: () => _friendAction(
                                                    'cancel', 'DELETE', 'none'),
                                                style: OutlinedButton.styleFrom(
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            11),
                                                  ),
                                                ),
                                                icon: const Icon(
                                                    Icons.schedule_rounded,
                                                    size: 18),
                                                label: const Text(
                                                    'Cancel Request'),
                                              )
                                            : user.status == 'request_received'
                                                ? FilledButton.icon(
                                                    onPressed: () =>
                                                        _friendAction('accept',
                                                            'PUT', 'friends'),
                                                    style: FilledButton.styleFrom(
                                                      backgroundColor:
                                                          AppColors.primary,
                                                      shape:
                                                          RoundedRectangleBorder(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(11),
                                                      ),
                                                    ),
                                                    icon: const Icon(
                                                        Icons.check_rounded,
                                                        size: 18),
                                                    label: const Text('Accept'),
                                                  )
                                                : FilledButton.icon(
                                                    onPressed: () =>
                                                        _friendAction(
                                                            'request',
                                                            'POST',
                                                            'request_sent'),
                                                    style: FilledButton.styleFrom(
                                                      backgroundColor:
                                                          AppColors.primary,
                                                      shape:
                                                          RoundedRectangleBorder(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(11),
                                                      ),
                                                    ),
                                                    icon: const Icon(
                                                        Icons
                                                            .person_add_rounded,
                                                        size: 18),
                                                    label:
                                                        const Text('Add Mitra'),
                                                  ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: SizedBox(
                                    height: 44,
                                    child: FilledButton.tonalIcon(
                                      onPressed: (currentUser?.isParent ??
                                              false)
                                          ? null
                                          : () => Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      ChatScreen(friend: user),
                                                ),
                                              ),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: isDark
                                            ? const Color(0xFF2D3138)
                                            : const Color(0xFFE4E8EE),
                                        foregroundColor: isDark
                                            ? Colors.white
                                            : const Color(0xFF1C1E21),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(11),
                                        ),
                                      ),
                                      icon: const Icon(
                                          Icons.chat_bubble_outline_rounded,
                                          size: 18),
                                      label: const Text(
                                        'Message',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                    const Divider(height: 1),
                    _buildPillTabs(isDark),
                  ],
                ),
              ),
            ),

            // Tab Content
            if (_activeTab == 0) ...[
              SliverToBoxAdapter(child: _buildAtAGlanceCard(user, isDark)),
              if (_posts.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 56),
                    child: Center(child: Text('No chirps yet.')),
                  ),
                )
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (_, i) {
                      final p = _posts[i];
                      return PostCard(
                        post: p,
                        currentUser: currentUser ?? user,
                        onLike: () async {
                          try {
                            final res =
                                await ApiClient.dio.put('/posts/${p.id}/like');
                            final data = res.data as Map<String, dynamic>;
                            if (mounted) {
                              setState(() {
                                _posts[i] = _posts[i].copyWith(
                                  hasLiked: data['hasLiked'] == true,
                                  likesCount:
                                      (data['likesCount'] as num?)?.toInt() ??
                                          _posts[i].likesCount,
                                );
                              });
                            }
                          } catch (_) {}
                        },
                        onCommentAdded: () {
                          setState(() {
                            _posts[i] = _posts[i].copyWith(
                              commentsCount: _posts[i].commentsCount + 1,
                            );
                          });
                        },
                        onDeleted: (id) => setState(
                          () => _posts.removeWhere((x) => x.id == id),
                        ),
                        onEdited: (id, content) {
                          final idx = _posts.indexWhere((x) => x.id == id);
                          if (idx != -1) {
                            setState(
                              () => _posts[idx] =
                                  _posts[idx].copyWith(content: content),
                            );
                          }
                        },
                      );
                    },
                    childCount: _posts.length,
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ] else if (_activeTab == 1)
              SliverToBoxAdapter(child: _buildAboutSection(user, isDark))
            else if (_activeTab == 2)
              SliverToBoxAdapter(child: _buildPhotosGrid(photos))
            else
              SliverToBoxAdapter(child: _buildReelsGrid(reels)),
          ],
        ),
      ),
    );
  }
}
