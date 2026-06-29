import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import '../providers/character_provider.dart';
import '../services/image_gen_service.dart';

/// Returned when the user picks media.
/// [path] is a local file path or https:// URL.
/// [isVideo] is true when the media is a video file.
class MediaPickResult {
  const MediaPickResult({required this.path, required this.isVideo});
  final String path;
  final bool isVideo;
}

class MediaPickerScreen extends ConsumerStatefulWidget {
  const MediaPickerScreen({super.key, this.title = 'Pick Media'});
  final String title;

  @override
  ConsumerState<MediaPickerScreen> createState() => _MediaPickerScreenState();
}

class _MediaPickerScreenState extends ConsumerState<MediaPickerScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _promptCtrl = TextEditingController();
  VideoPlayerController? _videoCtrl;
  String? _pickedVideoPath;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _promptCtrl.dispose();
    _videoCtrl?.dispose();
    super.dispose();
  }

  // ── Gallery ───────────────────────────────────────────────────────────────

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file != null && mounted) {
      Navigator.pop(context, MediaPickResult(path: file.path, isVideo: false));
    }
  }

  Future<void> _pickVideo() async {
    final picker = ImagePicker();
    final file = await picker.pickVideo(source: ImageSource.gallery);
    if (file == null) return;
    await _videoCtrl?.dispose();
    final ctrl = VideoPlayerController.file(File(file.path));
    await ctrl.initialize();
    if (!mounted) return;
    setState(() {
      _pickedVideoPath = file.path;
      _videoCtrl = ctrl;
    });
    ctrl.setLooping(true);
    ctrl.play();
  }

  // ── AI Generate ───────────────────────────────────────────────────────────

  Future<void> _generate() async {
    final prompt = _promptCtrl.text.trim();
    if (prompt.isEmpty) return;
    await ref.read(imageGenProvider.notifier).generate(prompt);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(icon: Icon(Icons.auto_awesome), text: 'AI Generate'),
            Tab(icon: Icon(Icons.photo_library), text: 'Gallery'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _AiGenerateTab(
            promptCtrl: _promptCtrl,
            onGenerate: _generate,
            onUse: (url) =>
                Navigator.pop(context, MediaPickResult(path: url, isVideo: false)),
          ),
          _GalleryTab(
            videoCtrl: _videoCtrl,
            pickedVideoPath: _pickedVideoPath,
            onPickImage: _pickImage,
            onPickVideo: _pickVideo,
            onUseVideo: _pickedVideoPath == null
                ? null
                : () => Navigator.pop(
                      context,
                      MediaPickResult(path: _pickedVideoPath!, isVideo: true),
                    ),
            scheme: scheme,
          ),
        ],
      ),
    );
  }
}

// ── AI Generate tab ───────────────────────────────────────────────────────────

class _AiGenerateTab extends ConsumerWidget {
  const _AiGenerateTab({
    required this.promptCtrl,
    required this.onGenerate,
    required this.onUse,
  });

  final TextEditingController promptCtrl;
  final VoidCallback onGenerate;
  final void Function(String url) onUse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(imageGenProvider);
    final notifier = ref.read(imageGenProvider.notifier);
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Model selector
        DropdownButtonFormField<String>(
          initialValue: state.selectedModel,
          decoration: const InputDecoration(
            labelText: 'Model',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          items: kImageGenModels
              .map((m) => DropdownMenuItem(value: m.$1, child: Text(m.$2)))
              .toList(),
          onChanged: (v) {
            if (v != null) notifier.setModel(v);
          },
        ),
        const SizedBox(height: 12),

        // Prompt input
        TextField(
          controller: promptCtrl,
          maxLines: 3,
          minLines: 2,
          decoration: const InputDecoration(
            labelText: 'Describe the image',
            hintText: 'e.g. fantasy warrior with silver armor, dramatic lighting',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),

        FilledButton.icon(
          onPressed: state.isGenerating ? null : onGenerate,
          icon: const Icon(Icons.auto_awesome, size: 18),
          label: state.isGenerating
              ? const Text('Generating…')
              : const Text('Generate'),
        ),

        if (state.error != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.errorContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(state.error!,
                      style: TextStyle(color: scheme.onErrorContainer)),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: notifier.clearError,
                  color: scheme.onErrorContainer,
                ),
              ],
            ),
          ),
        ],

        if (state.isGenerating) ...[
          const SizedBox(height: 24),
          const Center(child: CircularProgressIndicator()),
          const SizedBox(height: 8),
          const Center(child: Text('This can take 10–30 seconds…')),
        ],

        if (state.resultUrl != null && !state.isGenerating) ...[
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              state.resultUrl!,
              fit: BoxFit.contain,
              loadingBuilder: (_, child, progress) => progress == null
                  ? child
                  : const Center(child: CircularProgressIndicator()),
              errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, size: 48),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: notifier.clearResult,
                  child: const Text('Clear'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => onUse(state.resultUrl!),
                  child: const Text('Use this image'),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

// ── Gallery tab ───────────────────────────────────────────────────────────────

class _GalleryTab extends StatelessWidget {
  const _GalleryTab({
    required this.videoCtrl,
    required this.pickedVideoPath,
    required this.onPickImage,
    required this.onPickVideo,
    required this.onUseVideo,
    required this.scheme,
  });

  final VideoPlayerController? videoCtrl;
  final String? pickedVideoPath;
  final VoidCallback onPickImage;
  final VoidCallback onPickVideo;
  final VoidCallback? onUseVideo;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Pick image
        Card(
          child: ListTile(
            leading: const Icon(Icons.image_outlined),
            title: const Text('Pick image from gallery'),
            subtitle: const Text('Returns immediately on selection'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: onPickImage,
          ),
        ),
        const SizedBox(height: 12),

        // Pick video
        Card(
          child: ListTile(
            leading: const Icon(Icons.videocam_outlined),
            title: const Text('Pick video from gallery'),
            subtitle: const Text('Preview then confirm'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: onPickVideo,
          ),
        ),

        // Video preview
        if (videoCtrl != null && videoCtrl!.value.isInitialized) ...[
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: videoCtrl!.value.aspectRatio,
              child: VideoPlayer(videoCtrl!),
            ),
          ),
          const SizedBox(height: 8),
          _VideoControls(controller: videoCtrl!),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: onUseVideo,
            child: const Text('Use this video'),
          ),
        ],
      ],
    );
  }
}

class _VideoControls extends StatefulWidget {
  const _VideoControls({required this.controller});
  final VideoPlayerController controller;

  @override
  State<_VideoControls> createState() => _VideoControlsState();
}

class _VideoControlsState extends State<_VideoControls> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onUpdate);
  }

  void _onUpdate() => setState(() {});

  @override
  void dispose() {
    widget.controller.removeListener(_onUpdate);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPlaying = widget.controller.value.isPlaying;
    return Row(
      children: [
        IconButton(
          icon: Icon(isPlaying ? Icons.pause : Icons.play_arrow),
          onPressed: () {
            isPlaying
                ? widget.controller.pause()
                : widget.controller.play();
          },
        ),
        Expanded(
          child: VideoProgressIndicator(
            widget.controller,
            allowScrubbing: true,
            padding: const EdgeInsets.symmetric(vertical: 8),
          ),
        ),
      ],
    );
  }
}
