import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';

/// Avatar người dùng dùng đồng bộ trên mọi màn hình.
/// Cache ảnh Google/Facebook lên ổ đĩa bằng cached_network_image, tự fallback về chữ cái đầu khi offline/lỗi.
class UserAvatar extends StatelessWidget {
  final String? photoUrl;
  final String? displayName;
  final double radius;

  const UserAvatar({
    super.key,
    this.photoUrl,
    this.displayName,
    this.radius = 24,
  });

  String _initials(String? name) {
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty) return 'U';
    final parts = trimmed.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'U';
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return parts[0][0].toUpperCase();
  }

  Widget _buildInitials() {
    return Center(
      child: Text(
        _initials(displayName),
        style: AppTextStyles.headingLarge(color: AppColors.primaryDark).copyWith(
          fontSize: radius * 0.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = photoUrl?.trim();
    final hasImage = url != null && url.isNotEmpty;
    final diameter = radius * 2;

    return Container(
      width: diameter,
      height: diameter,
      decoration: const BoxDecoration(
        color: AppColors.primaryLight,
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      child: hasImage
          ? CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              width: diameter,
              height: diameter,
              placeholder: (_, __) => _buildInitials(),
              errorWidget: (_, __, ___) => _buildInitials(),
            )
          : _buildInitials(),
    );
  }
}
