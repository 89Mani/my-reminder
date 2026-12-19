import 'package:flutter/material.dart';

import '../models.dart';
import '../native.dart';

/// Bottom sheet to choose a ringtone, with play preview.
Future<String?> pickTone(BuildContext context, String current) async {
  String selected = current;
  String? playing;
  final result = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        final scheme = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text('Choose ringtone', style: Theme.of(ctx).textTheme.titleLarge),
              ),
              for (final t in kTones)
                ListTile(
                  leading: Icon(
                    selected == t.key ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                    color: selected == t.key ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                  title: Text(t.label),
                  trailing: IconButton(
                    tooltip: playing == t.key ? 'Stop' : 'Play',
                    icon: Icon(playing == t.key ? Icons.stop_circle_outlined : Icons.play_circle_outline),
                    onPressed: () async {
                      if (playing == t.key) {
                        await Native.stopPreview();
                        setSheet(() => playing = null);
                      } else {
                        await Native.previewTone(t.key);
                        setSheet(() => playing = t.key);
                      }
                    },
                  ),
                  onTap: () async {
                    setSheet(() {
                      selected = t.key;
                      playing = t.key;
                    });
                    await Native.previewTone(t.key);
                  },
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx, selected),
                    child: const Text('Use this ringtone'),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
  await Native.stopPreview();
  return result;
}
