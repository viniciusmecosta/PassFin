import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

class StoredImage extends StatefulWidget {
  final String? source;
  final Widget fallback;
  final double? size;
  final double? width;
  final double? height;
  final BoxFit fit;

  const StoredImage({
    super.key,
    required this.source,
    required this.fallback,
    this.size,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  @override
  State<StoredImage> createState() => _StoredImageState();
}

class _StoredImageState extends State<StoredImage> {
  ImageProvider? _provider;

  @override
  void initState() {
    super.initState();
    _provider = _decode(widget.source);
  }

  @override
  void didUpdateWidget(covariant StoredImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.source != oldWidget.source) {
      _provider = _decode(widget.source);
    }
  }

  static ImageProvider? _decode(String? source) {
    if (source == null || source.isEmpty) return null;
    if (source.startsWith('http://') || source.startsWith('https://')) {
      return NetworkImage(source);
    }
    if (source.startsWith('file://')) {
      return FileImage(File.fromUri(Uri.parse(source)));
    }
    if (source.length <= 500 && File(source).existsSync()) {
      return FileImage(File(source));
    }
    try {
      final bytes = base64Decode(
        source.startsWith('data:')
            ? source.substring(source.indexOf(',') + 1)
            : source,
      );
      return bytes.isEmpty ? null : MemoryImage(bytes);
    } on FormatException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = widget.width ?? widget.size;
    final height = widget.height ?? widget.size;
    final fallback = SizedBox(
      width: width,
      height: height,
      child: widget.fallback,
    );
    final provider = _provider;
    if (provider == null) return fallback;
    final cacheWidth = width == null || !width.isFinite
        ? null
        : (width * MediaQuery.devicePixelRatioOf(context)).round();
    return Image(
      image: ResizeImage.resizeIfNeeded(cacheWidth, null, provider),
      width: width,
      height: height,
      fit: widget.fit,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}
