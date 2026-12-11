import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

class StoryCoverImage extends StatelessWidget {
  final String? localPath;
  final String? networkUrl;
  final double width;
  final double height;
  final double borderRadius;
  final double fallbackIconSize;

  const StoryCoverImage({
    super.key,
    required this.localPath,
    required this.networkUrl,
    required this.width,
    required this.height,
    this.borderRadius = 10,
    this.fallbackIconSize = 24,
  });

  Widget _fallback() {
    return Container(
      width: width,
      height: height,
      color: Colors.deepPurple.shade100,
      child: Icon(Icons.music_note, size: fallbackIconSize),
    );
  }

  Widget _networkImage() {
    return Image.network(
      networkUrl ?? '',
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _fallback(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget imageWidget = (!kIsWeb && localPath != null)
        ? Image.file(
            File(localPath!),
            width: width,
            height: height,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _networkImage(),
          )
        : _networkImage();

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: imageWidget,
    );
  }
}
