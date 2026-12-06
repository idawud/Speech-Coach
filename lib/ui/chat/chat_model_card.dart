import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/chat/chat_errors.dart';
import '../../engine/chat/models/chat_model_store.dart';
import '../settings/settings_providers.dart' show formatMegabytes;
import 'chat_ui_providers.dart';
import 'download_wording.dart';

/// One Chat model: whether it is on the phone, its download (size, progress, Wi-Fi
/// wait, cancel, retry) and, with [allowDelete], deleting it.
class ChatModelCard extends ConsumerWidget {
  /// Creates the card for [kind].
  const ChatModelCard({
    super.key,
    required this.kind,
    this.allowDelete = false,
  });

  /// Which model.
  final ChatModelKind kind;

  /// Whether a downloaded model can be deleted here.
  final bool allowDelete;

  String get _title => switch (kind) {
    ChatModelKind.asr => 'Speech recognition model',
    ChatModelKind.llm => 'Conversation partner (optional)',
  };

  String get _about => switch (kind) {
    ChatModelKind.asr =>
      'Turns what you say into text on this phone. Needed for every '
          'conversation.',
    ChatModelKind.llm =>
      'Makes up follow-up questions from your answers. Without it you get '
          'prepared questions.',
  };

  /// Runs a store action, showing what went wrong (or [failed]) if it throws.
  Future<void> _attempt(
    BuildContext context,
    Future<void> Function() action,
    String failed,
  ) async {
    try {
      await action();
    } on Exception catch (e) {
      debugPrint('Chat: model action failed ($e).');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e is ChatModelException ? e.message : failed)),
      );
    }
  }

  /// The error may bring its own full stop.
  static String _failure(String? error) => error == null
      ? 'The download failed.'
      : 'The download failed: ${error.replaceFirst(RegExp(r'\.+$'), '')}.';

  Future<void> _download(BuildContext context, WidgetRef ref) => _attempt(
    context,
    () => ref.read(chatModelStoreProvider).download(kind),
    "The download couldn't be started. Please try again.",
  );

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final store = ref.read(chatModelStoreProvider);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this model?'),
        content: const Text('You can download it again later over Wi-Fi.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _attempt(
      context,
      () => store.delete(kind),
      "The model couldn't be deleted. Please try again.",
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final store = ref.watch(chatModelStoreProvider);
    final status =
        ref.watch(chatModelStatusProvider(kind)).value ?? store.status(kind);
    final available = ref.watch(
      kind == ChatModelKind.asr
          ? speechAvailableProvider
          : partnerAvailableProvider,
    );
    final support = kind == ChatModelKind.llm
        ? ref.watch(partnerSupportProvider)
        : null;
    final size = status.totalBytes == null
        ? null
        : formatMegabytes(status.totalBytes!);

    final Widget body;
    if (support == PartnerSupport.notAvailable) {
      body = const _Line(
        Icons.block,
        'Not available. Conversations use prepared questions.',
      );
    } else if (status.isActive) {
      body = _progress(context, status, store);
    } else if (available.value == true) {
      body = Row(
        children: [
          Expanded(
            child: _Line(
              Icons.check_circle_outline,
              size == null ? 'On this phone' : 'On this phone ($size)',
            ),
          ),
          if (allowDelete && status.state == ChatDownloadState.downloaded)
            TextButton.icon(
              onPressed: () => _delete(context, ref),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete'),
            ),
        ],
      );
    } else if (available.isLoading) {
      body = const _Line(Icons.hourglass_empty, 'Checking…');
    } else {
      final failed = status.state == ChatDownloadState.failed;
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (failed)
            _Line(Icons.error_outline, _failure(status.error))
          else
            const _Line(Icons.download_for_offline_outlined, 'Not downloaded'),
          if (partialDownloadNote(status) case final note?) ...[
            const SizedBox(height: 4),
            Text(note, style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            onPressed: store.canDownload ? () => _download(context, ref) : null,
            icon: const Icon(Icons.download),
            label: Text(downloadButtonLabel(status, size)),
          ),
          if (!store.canDownload) ...[
            const SizedBox(height: 4),
            Text(
              "Downloading isn't available in this version yet.",
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(_about, style: theme.textTheme.bodyMedium),
            if (support == PartnerSupport.recommended ||
                support == PartnerSupport.maySlow) ...[
              const SizedBox(height: 4),
              _Line(
                support == PartnerSupport.maySlow
                    ? Icons.slow_motion_video
                    : Icons.thumb_up_outlined,
                support == PartnerSupport.maySlow
                    ? 'May be slow on this phone.'
                    : 'Recommended for this phone.',
              ),
            ],
            const SizedBox(height: 12),
            body,
          ],
        ),
      ),
    );
  }

  Widget _progress(
    BuildContext context,
    ChatModelStatus status,
    ChatModelStore store,
  ) {
    final waiting = status.state == ChatDownloadState.waitingForWifi;
    final total = status.totalBytes;
    final fraction = waiting || total == null || total == 0
        ? null
        : status.receivedBytes / total;
    final label = waiting
        ? 'Waiting for Wi-Fi…'
        : total == null
        ? 'Downloading: ${formatMegabytes(status.receivedBytes)}'
        : 'Downloading: ${formatMegabytes(status.receivedBytes)} of '
              '${formatMegabytes(total)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label),
        const SizedBox(height: 8),
        // No endless animation while waiting.
        LinearProgressIndicator(
          value: waiting ? 0 : fraction,
          semanticsLabel: '$_title download',
        ),
        if (waiting) ...[
          const SizedBox(height: 8),
          Text(
            waitingForWifiNote(status),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => store.cancel(kind),
            child: const Text('Cancel'),
          ),
        ),
      ],
    );
  }
}

/// An icon with a line of text.
class _Line extends StatelessWidget {
  const _Line(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 8),
      Expanded(child: Text(text)),
    ],
  );
}
