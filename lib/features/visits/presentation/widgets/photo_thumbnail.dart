import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/repositories/photo_storage.dart';

class PhotoThumbnail extends StatefulWidget {
  const PhotoThumbnail({
    super.key,
    required this.reference,
    required this.fallback,
  });
  final String? reference;
  final Widget fallback;
  @override
  State<PhotoThumbnail> createState() => _PhotoThumbnailState();
}

class _PhotoThumbnailState extends State<PhotoThumbnail> {
  Future<String?>? _path;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(PhotoThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reference != oldWidget.reference) _resolve();
  }

  void _resolve() {
    final reference = widget.reference;
    _path = reference == null
        ? null
        : context.read<PhotoStorage>().resolve(reference);
  }

  @override
  Widget build(BuildContext context) {
    if (_path == null) return widget.fallback;
    return FutureBuilder<String?>(
      future: _path,
      builder: (context, result) {
        final path = result.data;
        if (result.connectionState != ConnectionState.done || path == null) {
          return widget.fallback;
        }
        final file = File(path);
        return Image.file(
          file,
          width: 56,
          height: 56,
          cacheWidth: 168,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => widget.fallback,
          frameBuilder: (context, image, frame, _) {
            if (frame == null) return widget.fallback;
            return Semantics(
              container: true,
              button: true,
              label: 'View shop photo',
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _show(file),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: image,
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _show(File file) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Image.file(
                file,
                fit: BoxFit.contain,
                semanticLabel: 'Shop front',
                errorBuilder: (_, _, _) => const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Photo unavailable'),
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }
}
