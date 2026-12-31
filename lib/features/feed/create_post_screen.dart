import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/network/api_client.dart';
import '../../core/network/media_uploader.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/vaaknow_avatar.dart';
import '../auth/auth_models.dart';

class CreatePostScreen extends StatefulWidget {
  final AppUser currentUser;
  const CreatePostScreen({super.key, required this.currentUser});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final _ctrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  final _picker = ImagePicker();

  File? _imageFile;
  File? _videoFile;
  bool _showUrlField = false;
  bool _posting = false;
  double _progress = 0;

  @override
  void dispose() {
    _ctrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1440);
    if (picked == null) return;
    setState(() {
      _imageFile = File(picked.path);
      _videoFile = null;
      _urlCtrl.clear();
    });
  }

  Future<void> _pickVideo() async {
    final picked = await _picker.pickVideo(source: ImageSource.gallery, maxDuration: const Duration(minutes: 3));
    if (picked == null) return;
    setState(() {
      _videoFile = File(picked.path);
      _imageFile = null;
      _urlCtrl.clear();
    });
  }

  Future<void> _submit() async {
    final content = _ctrl.text.trim();
    final pastedUrl = _urlCtrl.text.trim();
    if (content.isEmpty && _imageFile == null && _videoFile == null && pastedUrl.isEmpty) return;

    setState(() {
      _posting = true;
      _progress = 0;
    });

    try {
      String imageUrl = '';
      String imagePublicId = '';
      String videoUrl = pastedUrl;
      String videoPublicId = '';
      String videoThumbnail = '';

      if (_imageFile != null) {
        final uploaded = await MediaUploader.uploadFile(
          file: _imageFile!,
          folder: 'posts',
          resourceType: 'image',
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
        );
        imageUrl = uploaded.url;
        imagePublicId = uploaded.publicId;
      }

      if (_videoFile != null) {
        final uploaded = await MediaUploader.uploadFile(
          file: _videoFile!,
          folder: 'reels',
          resourceType: 'video',
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
        );
        videoUrl = uploaded.url;
        videoPublicId = uploaded.publicId;
        videoThumbnail = uploaded.thumbnailUrl;
      }

      await ApiClient.dio.post('/posts', data: {
        'content': content,
        'image': imageUrl,
        'imagePublicId': imagePublicId,
        'video': videoUrl,
        'videoPublicId': videoPublicId,
        'videoThumbnail': videoThumbnail,
        'mediaType': videoUrl.isNotEmpty ? 'reel' : 'post',
      });

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractError(e, fallback: 'Failed to publish chirp'))),
        );
      }
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSubmit = !_posting &&
        (_ctrl.text.trim().isNotEmpty || _imageFile != null || _videoFile != null || _urlCtrl.text.trim().isNotEmpty);

    return Scaffold(
      appBar: AppBar(
        title: Text(_videoFile != null || _urlCtrl.text.isNotEmpty ? 'New Reel' : 'Create Chirp'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: canSubmit ? _submit : null,
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              child: Text(_posting ? 'Posting...' : 'Post'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_posting && _progress > 0 && _progress < 1)
            LinearProgressIndicator(value: _progress, color: AppColors.primary),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      VaaknowAvatar(url: widget.currentUser.avatar, gender: widget.currentUser.gender, size: 44),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.currentUser.fullName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                          Text(
                            _videoFile != null ? 'Sharing a Reel (direct S3 upload)' : 'Sharing with Birdies',
                            style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _ctrl,
                    maxLines: null,
                    minLines: 4,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontSize: 17),
                    decoration: const InputDecoration(
                      hintText: "What's chirping in your mind?",
                      filled: false,
                      border: InputBorder.none,
                    ),
                  ),
                  if (_imageFile != null) ...[
                    const SizedBox(height: 12),
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.file(_imageFile!, width: double.infinity, fit: BoxFit.cover),
                        ),
                        Positioned(
                          top: 8,
                          right: 8,
                          child: IconButton.filled(
                            onPressed: () => setState(() => _imageFile = null),
                            style: IconButton.styleFrom(backgroundColor: Colors.black54),
                            icon: const Icon(Icons.close, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (_videoFile != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.videocam_rounded, color: AppColors.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _videoFile!.path.split(Platform.pathSeparator).last,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                          IconButton(
                            onPressed: () => setState(() => _videoFile = null),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_showUrlField) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _urlCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Paste MP4 video URL (optional)',
                        prefixIcon: Icon(Icons.link_rounded),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(12, 8, 12, MediaQuery.of(context).padding.bottom + 8),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                TextButton.icon(
                  onPressed: _posting ? null : _pickImage,
                  icon: const Icon(Icons.photo_library_rounded, color: Colors.green),
                  label: const Text('Photo'),
                ),
                TextButton.icon(
                  onPressed: _posting ? null : _pickVideo,
                  icon: const Icon(Icons.video_library_rounded, color: Colors.deepPurple),
                  label: const Text('Reel'),
                ),
                TextButton.icon(
                  onPressed: _posting ? null : () => setState(() => _showUrlField = !_showUrlField),
                  icon: const Icon(Icons.link_rounded, color: AppColors.primary),
                  label: const Text('Video URL'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
