import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/recording.dart';
import '../providers/recordings_provider.dart';
import '../../chat/ui/chat_screen.dart';
import '../../transcription/models/transcription_state.dart';
import '../../transcription/providers/transcription_provider.dart';
import '../../transcription/ui/widgets/audio_player_widget.dart';
import '../../transcription/ui/widgets/action_bar.dart';
import '../../../core/services/obsidian_service.dart';
import '../../../core/widgets/notes_app_bar.dart';

class RecordingsScreen extends ConsumerStatefulWidget {
  const RecordingsScreen({super.key});

  @override
  ConsumerState<RecordingsScreen> createState() => _RecordingsScreenState();
}

class _RecordingsScreenState extends ConsumerState<RecordingsScreen> {
  String? _expandedId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkPendingLocalPolish();
    });
  }

  void _checkPendingLocalPolish() {
    ref.listenManual<String?>(pendingLocalPolishProvider, (prev, next) {
      if (next != null && mounted) _showLocalPolishDialog(next);
    });
  }

  void _showLocalPolishDialog(String recordingId) {
    showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Clean up with local model?'),
        content: const Text(
            'This runs on-device and may take a moment and use battery. Proceed?'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              ref.read(transcriptionProvider.notifier).declineLocalPolish();
            },
            child: const Text('Skip'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              ref
                  .read(transcriptionProvider.notifier)
                  .confirmLocalPolish(recordingId);
            },
            child: const Text('Yes, clean up'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final recordings = ref.watch(recordingsProvider);
    final polishingIds = ref.watch(polishingIdsProvider);
    final scheme = Theme.of(context).colorScheme;

    ref.listen<TranscriptionState>(transcriptionProvider, (prev, next) {
      if (next.errorMessage != null &&
          next.errorMessage != prev?.errorMessage) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.errorMessage!),
            backgroundColor: scheme.error,
            action: SnackBarAction(
              label: 'Dismiss',
              textColor: scheme.onError,
              onPressed: () =>
                  ref.read(transcriptionProvider.notifier).clearError(),
            ),
          ),
        );
      }
    });

    return Scaffold(
      appBar: const NotesAppBar(),
      bottomNavigationBar: const SafeArea(top: false, child: ActionBar()),
      body: recordings.isEmpty
          ? const Center(child: Text('No transcriptions yet.'))
          : ListView.builder(
              padding: const EdgeInsets.only(top: 8, bottom: 16),
              itemCount: recordings.length,
              itemBuilder: (context, index) {
                final r = recordings[index];
                return _RecordingCard(
                  recording: r,
                  isExpanded: _expandedId == r.id,
                  isPolishing: polishingIds.contains(r.id),
                  onToggle: () => setState(() {
                    _expandedId = _expandedId == r.id ? null : r.id;
                  }),
                );
              },
            ),
    );
  }
}

// ── Recording card ─────────────────────────────────────────────────────────────

class _RecordingCard extends ConsumerStatefulWidget {
  const _RecordingCard({
    required this.recording,
    required this.isExpanded,
    required this.isPolishing,
    required this.onToggle,
  });

  final Recording recording;
  final bool isExpanded;
  final bool isPolishing;
  final VoidCallback onToggle;

  @override
  ConsumerState<_RecordingCard> createState() => _RecordingCardState();
}

class _RecordingCardState extends ConsumerState<_RecordingCard> {
  // Per-version state keyed by version id
  final Map<String, bool> _expanded = {};
  final Map<String, bool> _editing = {};
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, bool> _checked = {};

  bool _audioExpanded = false;
  bool _audioChecked = false;

  String? _pendingExpandId;

  @override
  void initState() {
    super.initState();
    _syncControllers(null);
  }

  @override
  void didUpdateWidget(_RecordingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncControllers(oldWidget.recording);
  }

  void _syncControllers(Recording? oldRecording) {
    final versions = widget.recording.versions;
    final oldVersions = oldRecording?.versions ?? [];

    // Remove controllers for deleted versions
    final currentIds = versions.map((v) => v.id).toSet();
    for (final id in _controllers.keys.toList()) {
      if (!currentIds.contains(id)) {
        _controllers.remove(id)?.dispose();
        _expanded.remove(id);
        _editing.remove(id);
        _checked.remove(id);
      }
    }

    for (final version in versions) {
      if (!_controllers.containsKey(version.id)) {
        final isPolished = version.label == 'Polished';
        final isPending = _pendingExpandId == version.id;
        _controllers[version.id] =
            TextEditingController(text: version.text);
        _expanded[version.id] = isPolished || isPending;
        _editing[version.id] = isPending;
        _checked[version.id] = isPolished;
        if (isPending) _pendingExpandId = null;
      } else if (!(_editing[version.id] ?? false)) {
        // Not editing: sync if text changed externally
        final old =
            oldVersions.where((v) => v.id == version.id).firstOrNull;
        if (old != null && old.text != version.text) {
          _controllers[version.id]!.text = version.text;
        }
      }
    }

    // Auto-expand+check polished version when it first arrives mid-session
    if (oldRecording != null &&
        versions.length > 1 &&
        oldVersions.length <= 1) {
      final polishedId = versions[1].id;
      _expanded[polishedId] = true;
      _checked[polishedId] = true;
    }
  }

  @override
  void dispose() {
    for (final ctrl in _controllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  Future<void> _delete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete transcription?'),
        content: const Text('This cannot be undone.'),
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
      await ref
          .read(recordingsProvider.notifier)
          .delete(widget.recording.id);
    }
  }

  Future<void> _deleteAudio() async {
    final path = widget.recording.audioPath;
    if (path != null) {
      try {
        final file = File(path);
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
    final updated = widget.recording.copyWith(removeAudio: true);
    await ref.read(recordingsProvider.notifier).update(updated);
  }

  Future<void> _saveVersionEdit(String versionId) async {
    final ctrl = _controllers[versionId];
    if (ctrl == null) return;
    final updated = widget.recording.copyWith(
      versions: widget.recording.versions
          .map((v) => v.id == versionId ? v.copyWith(text: ctrl.text) : v)
          .toList(),
    );
    await ref.read(recordingsProvider.notifier).update(updated);
    setState(() => _editing[versionId] = false);
  }

  Future<void> _deleteVersion(String versionId) async {
    final updated = widget.recording.copyWith(
      versions: widget.recording.versions
          .where((v) => v.id != versionId)
          .toList(),
    );
    await ref.read(recordingsProvider.notifier).update(updated);
  }

  Future<void> _addVersion({String? sourceText}) async {
    final newId = DateTime.now().millisecondsSinceEpoch.toString();
    final n = widget.recording.versions.length + 1;
    final text = sourceText ?? '';
    final newVersion = TextVersion(id: newId, label: 'V$n', text: text);
    setState(() {
      _pendingExpandId = newId;
      _controllers[newId] = TextEditingController(text: text);
      _expanded[newId] = true;
      _editing[newId] = true;
      _checked[newId] = false;
    });
    final updated = widget.recording.copyWith(
      versions: [...widget.recording.versions, newVersion],
    );
    await ref.read(recordingsProvider.notifier).update(updated);
  }

  void _copy() {
    final r = widget.recording;
    final text = r.polishedText.isNotEmpty ? r.polishedText : r.rawText;
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Copied'), duration: Duration(seconds: 1)),
    );
  }

  void _send() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Send feature coming soon'),
          duration: Duration(seconds: 2)),
    );
  }

  Future<void> _obsidian() async {
    final r = widget.recording;
    final content = r.polishedText.isNotEmpty ? r.polishedText : r.rawText;
    if (content.isEmpty) return;

    final vault = ref.read(obsidianVaultProvider);
    final ok = await ObsidianService().sendNote(
      content: content,
      createdAt: r.createdAt,
      vault: vault,
    );
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Obsidian — is it installed?')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.recording;
    final scheme = Theme.of(context).colorScheme;
    final isImage = r.audioPath == null && r.durationSeconds == 0;
    final dateStr = isImage
        ? DateFormat('MMM d, yyyy').format(r.createdAt)
        : DateFormat('MMM d, yyyy  h:mm a').format(r.createdAt);
    final hasPolished = r.versions.any((v) => v.label == 'Polished');

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ────────────────────────────────────────────────────
          InkWell(
            onTap: widget.onToggle,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              child: Row(
                children: [
                  Icon(
                    isImage ? Icons.image_outlined : Icons.mic_none,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (!isImage) ...[
                              Text(r.durationLabel,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                          color: scheme.onSurfaceVariant)),
                              const SizedBox(width: 6),
                            ],
                            Expanded(
                              child: Text(dateStr,
                                  style:
                                      Theme.of(context).textTheme.titleSmall,
                                  overflow: TextOverflow.ellipsis),
                            ),
                          ],
                        ),
                        if (!widget.isExpanded) ...[
                          const SizedBox(height: 2),
                          Text(
                            r.polishedText.isNotEmpty
                                ? r.polishedText
                                : r.rawText,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.delete_outline,
                        color: scheme.error, size: 18),
                    tooltip: 'Delete',
                    visualDensity: VisualDensity.compact,
                    onPressed: _delete,
                  ),
                  Icon(
                    widget.isExpanded
                        ? Icons.expand_less
                        : Icons.expand_more,
                    size: 20,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
          ),

          // ── Body (expanded) ───────────────────────────────────────────
          if (widget.isExpanded) ...[
            const Divider(height: 1),

            // Text versions first
            for (final version in r.versions)
              _VersionSection(
                version: version,
                isExpanded: _expanded[version.id] ?? false,
                isEditing: _editing[version.id] ?? false,
                isChecked: _checked[version.id] ?? false,
                controller: _controllers[version.id] ??
                    TextEditingController(),
                onToggle: () => setState(() => _expanded[version.id] =
                    !(_expanded[version.id] ?? false)),
                onEdit: () =>
                    setState(() => _editing[version.id] = true),
                onSave: () => _saveVersionEdit(version.id),
                onCancel: () => setState(() {
                  _editing[version.id] = false;
                  _controllers[version.id]?.text = version.text;
                }),
                onDelete: () => _deleteVersion(version.id),
                onNew: () => _addVersion(sourceText: version.text),
                onChecked: (v) =>
                    setState(() => _checked[version.id] = v ?? false),
              ),

            // Polishing indicator or Clean Up button
            if (widget.isPolishing)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: scheme.primary),
                    ),
                    const SizedBox(width: 10),
                    Text('Polishing…',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: scheme.primary)),
                  ],
                ),
              )
            else if (!hasPolished)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                child: OutlinedButton.icon(
                  onPressed: () => ref
                      .read(transcriptionProvider.notifier)
                      .polishRecording(r.id),
                  icon: const Icon(Icons.auto_fix_high, size: 16),
                  label: const Text('Clean Up'),
                ),
              ),

            // Audio row below versions
            if (r.audioPath != null)
              _AudioRow(
                audioPath: r.audioPath!,
                durationLabel: r.durationLabel,
                isExpanded: _audioExpanded,
                isChecked: _audioChecked,
                onToggle: () =>
                    setState(() => _audioExpanded = !_audioExpanded),
                onChecked: (v) =>
                    setState(() => _audioChecked = v ?? false),
                onDelete: _deleteAudio,
              ),

            const SizedBox(height: 4),
          ],

          // ── Footer (always visible) ───────────────────────────────────
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  icon: const Icon(Icons.smart_toy_outlined, size: 18),
                  tooltip: 'AI chat',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    final checkedIds = _checked.entries
                        .where((e) => e.value)
                        .map((e) => e.key)
                        .toList();
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatScreen(
                          recordingId: r.id,
                          initialContextVersionIds: checkedIds,
                        ),
                      ),
                    );
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.copy, size: 18),
                  tooltip: 'Copy',
                  visualDensity: VisualDensity.compact,
                  onPressed: _copy,
                ),
                IconButton(
                  icon: const Icon(Icons.send, size: 18),
                  tooltip: 'Send',
                  visualDensity: VisualDensity.compact,
                  onPressed: _send,
                ),
                IconButton(
                  icon: const Icon(Icons.book_outlined, size: 18),
                  tooltip: 'Send to Obsidian',
                  visualDensity: VisualDensity.compact,
                  onPressed: _obsidian,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Version section ────────────────────────────────────────────────────────────

class _VersionSection extends StatelessWidget {
  const _VersionSection({
    required this.version,
    required this.isExpanded,
    required this.isEditing,
    required this.isChecked,
    required this.controller,
    required this.onToggle,
    required this.onEdit,
    required this.onSave,
    required this.onCancel,
    required this.onDelete,
    required this.onNew,
    required this.onChecked,
  });

  final TextVersion version;
  final bool isExpanded;
  final bool isEditing;
  final bool isChecked;
  final TextEditingController controller;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onSave;
  final VoidCallback onCancel;
  final VoidCallback onDelete;
  final VoidCallback onNew;
  final ValueChanged<bool?> onChecked;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 8, 2),
            child: Row(
              children: [
                Checkbox(
                  value: isChecked,
                  onChanged: onChecked,
                  visualDensity: VisualDensity.compact,
                ),
                Text(
                  version.label.toUpperCase(),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const Spacer(),
                if (isExpanded) ...[
                  if (isEditing) ...[
                    IconButton(
                      icon: const Icon(Icons.check, size: 16),
                      tooltip: 'Save',
                      visualDensity: VisualDensity.compact,
                      onPressed: onSave,
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 16),
                      tooltip: 'Cancel',
                      visualDensity: VisualDensity.compact,
                      onPressed: onCancel,
                    ),
                  ] else
                    IconButton(
                      icon: const Icon(Icons.edit, size: 16),
                      tooltip: 'Edit',
                      visualDensity: VisualDensity.compact,
                      onPressed: onEdit,
                    ),
                  IconButton(
                    icon: Icon(Icons.delete_outline,
                        size: 16, color: scheme.error),
                    tooltip: 'Delete version',
                    visualDensity: VisualDensity.compact,
                    onPressed: onDelete,
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline, size: 16),
                    tooltip: 'New version',
                    visualDensity: VisualDensity.compact,
                    onPressed: onNew,
                  ),
                ],
                Icon(
                  isExpanded ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
        if (isExpanded)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: isEditing
                ? TextField(
                    controller: controller,
                    maxLines: null,
                    autofocus: true,
                    decoration:
                        const InputDecoration(border: OutlineInputBorder()),
                  )
                : Text(version.text),
          ),
      ],
    );
  }
}

// ── Audio row ──────────────────────────────────────────────────────────────────

class _AudioRow extends StatelessWidget {
  const _AudioRow({
    required this.audioPath,
    required this.durationLabel,
    required this.isExpanded,
    required this.isChecked,
    required this.onToggle,
    required this.onChecked,
    required this.onDelete,
  });

  final String audioPath;
  final String durationLabel;
  final bool isExpanded;
  final bool isChecked;
  final VoidCallback onToggle;
  final ValueChanged<bool?> onChecked;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 8, 2),
            child: Row(
              children: [
                Checkbox(
                  value: isChecked,
                  onChanged: onChecked,
                  visualDensity: VisualDensity.compact,
                ),
                Icon(Icons.mic_none,
                    size: 16, color: scheme.onSurfaceVariant),
                const Spacer(),
                if (isExpanded)
                  IconButton(
                    icon: Icon(Icons.delete_outline,
                        size: 16, color: scheme.error),
                    tooltip: 'Delete audio',
                    visualDensity: VisualDensity.compact,
                    onPressed: onDelete,
                  ),
                Icon(
                  isExpanded ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
        if (isExpanded)
          AudioPlayerWidget(audioPath: audioPath, duration: durationLabel),
      ],
    );
  }
}
