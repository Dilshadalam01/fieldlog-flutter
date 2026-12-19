import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubits/log_visit/log_visit_cubit.dart';
import '../cubits/log_visit/log_visit_state.dart';

class PhotoPickerField extends StatelessWidget {
  const PhotoPickerField(this.state, {super.key});
  final LogVisitState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<LogVisitCubit>();
    final theme = Theme.of(context);
    final path = state.photoPath;
    final error = switch (state.photoIssue) {
      PhotoIssue.unavailable =>
        'Camera access is unavailable. Check camera permissions.',
      PhotoIssue.capture => 'Unable to capture the photo. Please try again.',
      PhotoIssue.storage => 'Unable to save the photo. Retry or remove it.',
      null => null,
    };
    final action = OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      onPressed: state.busy
          ? null
          : () {
              FocusScope.of(context).unfocus();
              cubit.capturePhoto();
            },
      icon: state.capturing
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.photo_camera_outlined),
      label: Text(path == null ? 'Take photo' : 'Retake'),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Shop photo (optional)', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (path == null) ...[
          Text('Capture the shop front.', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 8),
          action,
        ] else ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.file(
              File(path),
              height: 184,
              fit: BoxFit.cover,
              cacheWidth: 900,
              semanticLabel: 'Shop photo preview',
              errorBuilder: (_, _, _) => const SizedBox(
                height: 80,
                child: Center(
                  child: Text(
                    'Preview unavailable. Retake or remove the photo.',
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              action,
              TextButton.icon(
                style: TextButton.styleFrom(
                  minimumSize: const Size(64, 48),
                  foregroundColor: theme.colorScheme.error,
                ),
                onPressed: state.busy ? null : cubit.removePhoto,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Remove'),
              ),
            ],
          ),
        ],
        if (error != null)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                error,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          ),
      ],
    );
  }
}
