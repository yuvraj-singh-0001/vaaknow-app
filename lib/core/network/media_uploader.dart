import 'dart:io';
import 'package:dio/dio.dart';
import 'api_client.dart';

class UploadedMedia {
  final String url;
  final String publicId;
  final String thumbnailUrl;

  const UploadedMedia({
    required this.url,
    required this.publicId,
    this.thumbnailUrl = '',
  });
}

class MediaUploader {
  MediaUploader._();

  /// Uploads an image or video file DIRECTLY from the Flutter app to AWS S3 (CloudFront CDN)
  /// or Cloudinary using a short-lived signature from the backend.
  /// Zero EC2 bandwidth is used for media files!
  static Future<UploadedMedia> uploadFile({
    required File file,
    required String folder, // 'posts' | 'reels' | 'stories' | 'avatars' | 'chat'
    required String resourceType, // 'image' | 'video'
    void Function(double progress)? onProgress,
  }) async {
    final contentType = _guessMimeType(file.path, resourceType);

    final sigRes = await ApiClient.dio.post(
      '/media/signature',
      data: {
        'folder': folder,
        'resourceType': resourceType,
        'contentType': contentType,
      },
    );

    final sig = sigRes.data as Map<String, dynamic>;
    final provider = sig['provider']?.toString() ?? 'none';
    final fileLength = await file.length();
    final maxBytes = (sig['maxBytes'] as num?)?.toInt() ?? (resourceType == 'video' ? 100 * 1024 * 1024 : 5 * 1024 * 1024);

    if (fileLength > maxBytes) {
      final mb = (maxBytes / (1024 * 1024)).round();
      throw Exception('File must be under ${mb}MB.');
    }

    final uploadDio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(minutes: 5),
        receiveTimeout: const Duration(minutes: 2),
      ),
    );

    if (provider == 's3') {
      final uploadUrl = sig['uploadUrl'].toString();
      final mime = sig['contentType']?.toString() ?? contentType;
      await uploadDio.put(
        uploadUrl,
        data: file.openRead(),
        options: Options(
          headers: {
            Headers.contentTypeHeader: mime,
            Headers.contentLengthHeader: fileLength,
          },
        ),
        onSendProgress: (sent, total) {
          if (onProgress != null && total > 0) {
            onProgress(sent / total);
          }
        },
      );

      return UploadedMedia(
        url: sig['fileUrl'].toString(),
        publicId: sig['publicId'].toString(),
      );
    }

    if (provider == 'cloudinary') {
      final formMap = <String, dynamic>{
        'file': await MultipartFile.fromFile(file.path),
        'api_key': sig['apiKey'].toString(),
        'timestamp': sig['timestamp'].toString(),
        'signature': sig['signature'].toString(),
        'folder': sig['folder'].toString(),
      };
      if (sig['context'] != null) {
        formMap['context'] = sig['context'].toString();
      }
      final res = await uploadDio.post(
        sig['uploadUrl'].toString(),
        data: FormData.fromMap(formMap),
        onSendProgress: (sent, total) {
          if (onProgress != null && total > 0) {
            onProgress(sent / total);
          }
        },
      );
      final data = res.data as Map<String, dynamic>;
      final rawUrl = data['secure_url'].toString();
      final publicId = data['public_id'].toString();
      String thumb = '';
      if (resourceType == 'video' && rawUrl.contains('/video/upload/')) {
        thumb = rawUrl
            .replaceFirst('/video/upload/', '/video/upload/so_0,f_jpg,q_auto,w_540/')
            .replaceAll(RegExp(r'\.(mp4|mov|webm|mkv|avi|m3u8)(\?.*)?$', caseSensitive: false), '.jpg');
      }
      return UploadedMedia(url: rawUrl, publicId: publicId, thumbnailUrl: thumb);
    }

    throw Exception('Cloud upload is not configured on the server.');
  }

  static String _guessMimeType(String path, String resourceType) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.heic')) return 'image/heic';
    if (lower.endsWith('.heif')) return 'image/heif';
    if (lower.endsWith('.mp4')) return 'video/mp4';
    if (lower.endsWith('.mov')) return 'video/quicktime';
    if (lower.endsWith('.webm')) return 'video/webm';
    if (lower.endsWith('.mkv')) return 'video/x-matroska';
    return resourceType == 'video' ? 'video/mp4' : 'image/jpeg';
  }
}
