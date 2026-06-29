import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/character.dart';
import '../providers/character_provider.dart';
import 'media_picker_screen.dart';

class CharacterEditScreen extends ConsumerStatefulWidget {
  const CharacterEditScreen({super.key, this.character});
  final Character? character;

  @override
  ConsumerState<CharacterEditScreen> createState() =>
      _CharacterEditScreenState();
}

class _CharacterEditScreenState extends ConsumerState<CharacterEditScreen> {
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _personaCtrl = TextEditingController();
  final _greetingCtrl = TextEditingController();
  String? _avatarPath;
  String? _backgroundPath;
  bool _avatarIsVideo = false;
  bool _backgroundIsVideo = false;

  bool get _isEditing => widget.character != null;

  @override
  void initState() {
    super.initState();
    final c = widget.character;
    if (c != null) {
      _nameCtrl.text = c.name;
      _descCtrl.text = c.description;
      _personaCtrl.text = c.persona;
      _greetingCtrl.text = c.greeting;
      _avatarPath = c.avatarPath;
      _backgroundPath = c.backgroundPath;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _personaCtrl.dispose();
    _greetingCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickMedia({required bool isAvatar}) async {
    final result = await Navigator.push<MediaPickResult>(
      context,
      MaterialPageRoute(
        builder: (_) => MediaPickerScreen(
          title: isAvatar ? 'Pick Avatar' : 'Pick Background',
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        if (isAvatar) {
          _avatarPath = result.path;
          _avatarIsVideo = result.isVideo;
        } else {
          _backgroundPath = result.path;
          _backgroundIsVideo = result.isVideo;
        }
      });
    }
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Name is required.')),
      );
      return;
    }

    final notifier = ref.read(charactersProvider.notifier);
    if (_isEditing) {
      await notifier.update(widget.character!.copyWith(
        name: name,
        description: _descCtrl.text.trim(),
        persona: _personaCtrl.text.trim(),
        greeting: _greetingCtrl.text.trim(),
        avatarPath: _avatarPath,
        backgroundPath: _backgroundPath,
      ));
    } else {
      await notifier.add(Character(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: name,
        description: _descCtrl.text.trim(),
        persona: _personaCtrl.text.trim(),
        greeting: _greetingCtrl.text.trim(),
        avatarPath: _avatarPath,
        backgroundPath: _backgroundPath,
        createdAt: DateTime.now(),
      ));
    }

    if (mounted) Navigator.pop(context);
  }

  Widget _mediaPreview(String? path, bool isVideo, String placeholder) {
    final scheme = Theme.of(context).colorScheme;
    if (path == null) {
      return Container(
        height: 120,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheme.outline.withValues(alpha: 0.3)),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_photo_alternate_outlined,
                  size: 32, color: scheme.onSurfaceVariant),
              const SizedBox(height: 4),
              Text(placeholder,
                  style: TextStyle(color: scheme.onSurfaceVariant)),
            ],
          ),
        ),
      );
    }

    if (isVideo) {
      return Container(
        height: 120,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.videocam, size: 32),
              const SizedBox(height: 4),
              Text(
                path.split(Platform.pathSeparator).last,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      );
    }

    final isNetwork = path.startsWith('http');
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 120,
        width: double.infinity,
        child: isNetwork
            ? Image.network(path, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.broken_image, size: 40))
            : Image.file(File(path), fit: BoxFit.cover),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Character' : 'New Character'),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('Save'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Avatar
          Text('Avatar',
              style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => _pickMedia(isAvatar: true),
            child: _mediaPreview(_avatarPath, _avatarIsVideo, 'Tap to set avatar'),
          ),
          if (_avatarPath != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => setState(() {
                  _avatarPath = null;
                  _avatarIsVideo = false;
                }),
                child: const Text('Remove avatar'),
              ),
            ),
          const SizedBox(height: 16),

          // Background
          Text('Background',
              style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => _pickMedia(isAvatar: false),
            child: _mediaPreview(
                _backgroundPath, _backgroundIsVideo, 'Tap to set background'),
          ),
          if (_backgroundPath != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => setState(() {
                  _backgroundPath = null;
                  _backgroundIsVideo = false;
                }),
                child: const Text('Remove background'),
              ),
            ),
          const SizedBox(height: 24),

          // Fields
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(
              labelText: 'Name *',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Short description',
              hintText: 'Shown on the character card',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _personaCtrl,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Persona / system prompt',
              hintText:
                  'Describe how this character speaks, their backstory, personality…',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _greetingCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Greeting message',
              hintText: 'First thing the character says when chat opens',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 24),

          FilledButton(
            onPressed: _save,
            child: Text(_isEditing ? 'Save changes' : 'Create character'),
          ),
        ],
      ),
    );
  }
}
