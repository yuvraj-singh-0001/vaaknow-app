import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../utils/format_utils.dart';

class VaaknowAvatar extends StatelessWidget {
  final String? url;
  final String? gender;
  final double size;
  final bool showOnline;
  final bool isOnline;
  final bool hasBorder;

  const VaaknowAvatar({
    super.key,
    this.url,
    this.gender,
    this.size = 42,
    this.showOnline = false,
    this.isOnline = false,
    this.hasBorder = false,
  });

  @override
  Widget build(BuildContext context) {
    final fallbackAsset = FormatUtils.defaultAvatarAsset(gender);
    final hasValidUrl = url != null && url!.trim().isNotEmpty && url!.startsWith('http');

    final image = ClipOval(
      child: hasValidUrl
          ? CachedNetworkImage(
              imageUrl: url!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              memCacheWidth: (size * 3).round(),
              placeholder: (_, _) => Image.asset(fallbackAsset, width: size, height: size, fit: BoxFit.cover),
              errorWidget: (_, _, _) => Image.asset(fallbackAsset, width: size, height: size, fit: BoxFit.cover),
            )
          : Image.asset(fallbackAsset, width: size, height: size, fit: BoxFit.cover),
    );

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: hasBorder
                ? BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Theme.of(context).cardColor, width: 3),
                  )
                : null,
            child: image,
          ),
          if (showOnline && isOnline)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: size * 0.28,
                height: size * 0.28,
                decoration: BoxDecoration(
                  color: AppColors.online,
                  shape: BoxShape.circle,
                  border: Border.all(color: Theme.of(context).cardColor, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
