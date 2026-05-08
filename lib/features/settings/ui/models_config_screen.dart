import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/ai_provider.dart';
import '../../../core/providers/local_llm_providers.dart';
import '../../transcription/providers/transcription_provider.dart';
import '../../image_transcription/providers/image_transcription_provider.dart';
import 'download_model_screen.dart';
import 'download_whisper_screen.dart';

const _cloudVisionOptions = [
  _ModelOption('Qwen3 Flash', 'qwen/qwen3.5-flash-02-23'),
  _ModelOption('Llama 4 Scout', 'meta-llama/llama-4-scout-17b-16e-instruct'),
];

class _ModelOption {
  const _ModelOption(this.label, this.modelId);
  final String label;
  final String modelId;
}

const _kCustom = 'custom';
const _kGemma = 'gemma_local';

class ModelsConfigScreen extends ConsumerStatefulWidget {
  const ModelsConfigScreen({super.key});

  @override
  ConsumerState<ModelsConfigScreen> createState() => _ModelsConfigScreenState();
}

class _ModelsConfigScreenState extends ConsumerState<ModelsConfigScreen> {
  late final TextEditingController _transcribeCtrl;
  late final TextEditingController _refineCtrl;
  late final TextEditingController _customExtractCtrl;
  late final TextEditingController _customMergeCtrl;

  late bool _transcribeIsLocal;
  late bool _refineIsLocal;
  late String _refineProviderId;
  late String _selectedVision;
  late String _visionProviderId;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _transcribeCtrl = TextEditingController(text: ref.read(transcribeModelProvider));
    _refineCtrl = TextEditingController(text: ref.read(refineModelProvider));
    _transcribeIsLocal = ref.read(useLocalTranscribeProvider);
    _refineIsLocal = ref.read(useLocalRefineProvider);
    _refineProviderId = ref.read(refineProviderIdProvider);
    _visionProviderId = ref.read(visionProviderIdProvider);

    final currentExtract = ref.read(visionExtractModelProvider);
    _customExtractCtrl = TextEditingController(text: currentExtract);
    _customMergeCtrl = TextEditingController(text: ref.read(visionMergeModelProvider));

    if (ref.read(useLocalVisionProvider)) {
      _selectedVision = _kGemma;
    } else if (_cloudVisionOptions.any((o) => o.modelId == currentExtract)) {
      _selectedVision = currentExtract;
    } else {
      _selectedVision = _kCustom;
    }
  }

  @override
  void dispose() {
    _transcribeCtrl.dispose();
    _refineCtrl.dispose();
    _customExtractCtrl.dispose();
    _customMergeCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool('use_local_transcribe', _transcribeIsLocal);
    await prefs.setString('model_transcribe', _transcribeCtrl.text.trim());
    await prefs.setBool('use_local_refine', _refineIsLocal);
    await prefs.setString('provider_refine', _refineProviderId);
    await prefs.setString('model_refine', _refineCtrl.text.trim());

    final useLocalVision = _selectedVision == _kGemma;
    await prefs.setBool('use_local_vision', useLocalVision);
    await prefs.setString('provider_vision', _visionProviderId);

    if (!useLocalVision) {
      if (_selectedVision == _kCustom) {
        await prefs.setString('model_vision_extract', _customExtractCtrl.text.trim());
        await prefs.setString('model_vision_merge', _customMergeCtrl.text.trim());
      } else {
        await prefs.setString('model_vision_extract', _selectedVision);
        await prefs.setString('model_vision_merge', _selectedVision);
      }
    }

    ref.invalidate(transcribeModelProvider);
    ref.invalidate(useLocalTranscribeProvider);
    ref.invalidate(useLocalRefineProvider);
    ref.invalidate(refineProviderIdProvider);
    ref.invalidate(refineModelProvider);
    ref.invalidate(refineServiceProvider);
    ref.invalidate(groqTranscriptionProvider);
    ref.invalidate(useLocalVisionProvider);
    ref.invalidate(visionProviderIdProvider);
    ref.invalidate(visionExtractModelProvider);
    ref.invalidate(visionMergeModelProvider);
    ref.invalidate(visionServiceProvider);

    if (mounted) {
      setState(() => _dirty = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saved'), duration: Duration(seconds: 2)),
      );
    }
  }

  Widget _textField(String label, String hint, TextEditingController ctrl, {String? helperText}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
        const SizedBox(height: 6),
        TextField(
          controller: ctrl,
          decoration: InputDecoration(
            hintText: hint,
            helperText: helperText,
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() => _dirty = true),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _providerDropdown(String value, ValueChanged<String?> onChanged) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      decoration: const InputDecoration(
        labelText: 'Provider',
        border: OutlineInputBorder(),
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      items: [
        for (final p in kKnownProviders)
          DropdownMenuItem(value: p.id, child: Text(p.name)),
      ],
      onChanged: onChanged,
    );
  }

  Widget _manageButton(String label, Widget screen) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, bottom: 8),
      child: OutlinedButton.icon(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => screen),
        ),
        icon: const Icon(Icons.download, size: 16),
        label: Text(label),
      ),
    );
  }

  Widget _sectionHeader(BuildContext context, String title) {
    return Text(title, style: Theme.of(context).textTheme.titleMedium);
  }

  @override
  Widget build(BuildContext context) {
    final downloaded = ref.watch(modelDownloadedProvider);
    final whisperReady = ref.watch(whisperDownloadedProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Configure Models'),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: _dirty ? _save : null,
            child: Text(
              'Save',
              style: TextStyle(
                color: _dirty
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.outline,
                fontWeight: _dirty ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // ── Voice Transcription ──────────────────────────────────────────
          _sectionHeader(context, 'Voice Transcription'),
          const SizedBox(height: 8),

          RadioGroup<bool>(
            groupValue: _transcribeIsLocal,
            onChanged: (v) => setState(() { _transcribeIsLocal = v!; _dirty = true; }),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const RadioListTile<bool>(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Groq Whisper (cloud)'),
                  value: false,
                ),
                if (!_transcribeIsLocal)
                  Padding(
                    padding: const EdgeInsets.only(left: 16, bottom: 8),
                    child: _textField('Model', 'whisper-large-v3-turbo', _transcribeCtrl),
                  ),
                RadioListTile<bool>(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Whisper tiny.en (on-device)'),
                  subtitle: Text(
                    whisperReady.when(
                      data: (ok) => ok ? 'Downloaded & ready' : 'Not downloaded',
                      loading: () => 'Checking…',
                      error: (_, __) => '',
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  value: true,
                ),
                if (_transcribeIsLocal)
                  _manageButton('Manage Whisper model', const DownloadWhisperScreen()),
              ],
            ),
          ),

          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 12),

          // ── Refinement ───────────────────────────────────────────────────
          _sectionHeader(context, 'Refinement'),
          const SizedBox(height: 8),

          RadioGroup<bool>(
            groupValue: _refineIsLocal,
            onChanged: (v) => setState(() { _refineIsLocal = v!; _dirty = true; }),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RadioListTile<bool>(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Gemma 4 (on-device)'),
                  subtitle: Text(
                    downloaded.when(
                      data: (ok) => ok ? 'Downloaded & ready' : 'Not downloaded',
                      loading: () => 'Checking…',
                      error: (_, __) => '',
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  value: true,
                ),
                if (_refineIsLocal)
                  _manageButton('Manage Gemma model', const DownloadModelScreen()),
                const RadioListTile<bool>(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Cloud model'),
                  value: false,
                ),
                if (!_refineIsLocal) ...[
                  const SizedBox(height: 4),
                  _providerDropdown(
                    _refineProviderId,
                    (v) => setState(() { _refineProviderId = v!; _dirty = true; }),
                  ),
                  const SizedBox(height: 12),
                  _textField('Refine model', 'llama-3.3-70b-versatile', _refineCtrl),
                ],
              ],
            ),
          ),

          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 12),

          // ── Image Transcription ──────────────────────────────────────────
          _sectionHeader(context, 'Image Transcription'),
          const SizedBox(height: 8),

          RadioGroup<String>(
            groupValue: _selectedVision,
            onChanged: (v) => setState(() { _selectedVision = v!; _dirty = true; }),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Gemma 4 (on-device)'),
                  subtitle: Text(
                    downloaded.when(
                      data: (ok) => ok ? 'Downloaded & ready' : 'Not downloaded',
                      loading: () => 'Checking…',
                      error: (_, __) => '',
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  value: _kGemma,
                ),
                if (_selectedVision == _kGemma)
                  _manageButton('Manage Gemma model', const DownloadModelScreen()),
                for (final opt in _cloudVisionOptions)
                  RadioListTile<String>(
                    contentPadding: EdgeInsets.zero,
                    title: Text(opt.label),
                    value: opt.modelId,
                  ),
                const RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Custom'),
                  value: _kCustom,
                ),
                if (_selectedVision == _kCustom) ...[
                  const SizedBox(height: 4),
                  _providerDropdown(
                    _visionProviderId,
                    (v) => setState(() { _visionProviderId = v!; _dirty = true; }),
                  ),
                  const SizedBox(height: 12),
                  _textField(
                    'Extract model',
                    'model-id',
                    _customExtractCtrl,
                    helperText: 'Reads the image and pulls out text',
                  ),
                  _textField(
                    'Merge model',
                    'model-id',
                    _customMergeCtrl,
                    helperText: 'Combines and cleans up the extracted text',
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
