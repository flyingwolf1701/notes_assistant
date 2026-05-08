import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/local_llm_providers.dart';

class DownloadWhisperScreen extends ConsumerStatefulWidget {
  const DownloadWhisperScreen({super.key});

  @override
  ConsumerState<DownloadWhisperScreen> createState() =>
      _DownloadWhisperScreenState();
}

class _DownloadWhisperScreenState extends ConsumerState<DownloadWhisperScreen> {
  CancelToken? _cancelToken;
  double _progress = 0;
  int _fileIndex = 0;
  int _fileCount = 3;
  bool _downloading = false;
  String? _error;

  @override
  void dispose() {
    _cancelToken?.cancel();
    super.dispose();
  }

  Future<void> _startDownload() async {
    setState(() {
      _downloading = true;
      _error = null;
      _progress = 0;
      _fileIndex = 0;
    });
    _cancelToken = CancelToken();
    try {
      await for (final p
          in ref.read(whisperDownloaderProvider).download(cancelToken: _cancelToken)) {
        if (mounted) {
          setState(() {
            _fileIndex = p.fileIndex;
            _fileCount = p.fileCount;
            _progress = p.overallFraction;
          });
        }
      }
      ref.invalidate(whisperDownloadedProvider);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  void _cancel() {
    _cancelToken?.cancel('User cancelled');
    setState(() => _downloading = false);
  }

  Future<void> _delete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Whisper model?'),
        content: const Text('You can re-download it later.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (confirm == true) {
      await ref.read(whisperDownloaderProvider).delete();
      ref.invalidate(whisperDownloadedProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final downloaded = ref.watch(whisperDownloadedProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Whisper On-device Model'), centerTitle: true),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('whisper-tiny.en (int8)',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text('3 files  •  ~40 MB total  •  English only',
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Text(
              'Runs entirely on-device. No internet needed after download. '
              'Accuracy is lower than cloud Whisper — good for quick notes.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 32),
            if (_error != null) ...[
              Text(_error!,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.error)),
              const SizedBox(height: 16),
            ],
            downloaded.when(
              loading: () => const CircularProgressIndicator(),
              error: (e, _) => Text('Error: $e'),
              data: (isDownloaded) {
                if (isDownloaded) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Icon(Icons.check_circle,
                            color: Theme.of(context).colorScheme.primary),
                        const SizedBox(width: 8),
                        const Text('Model ready'),
                      ]),
                      const SizedBox(height: 24),
                      OutlinedButton.icon(
                        onPressed: _delete,
                        icon: Icon(Icons.delete_outline,
                            color: Theme.of(context).colorScheme.error),
                        label: Text('Delete model',
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error)),
                      ),
                    ],
                  );
                }

                if (_downloading) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LinearProgressIndicator(
                          value: _progress > 0 ? _progress : null),
                      const SizedBox(height: 8),
                      Text(
                        'File ${_fileIndex + 1} of $_fileCount  •  '
                        '${(_progress * 100).toStringAsFixed(1)}%',
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton(
                          onPressed: _cancel, child: const Text('Cancel')),
                    ],
                  );
                }

                return OutlinedButton.icon(
                  onPressed: _startDownload,
                  icon: const Icon(Icons.download),
                  label: const Text('Download (~40 MB)'),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
