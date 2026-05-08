import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api_keys_screen.dart';
import 'models_config_screen.dart';
import 'prompts_screen.dart';
import '../../transcription/ui/widgets/action_bar.dart';
import '../../transcription/providers/transcription_provider.dart';
import '../../../core/widgets/notes_app_bar.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: const NotesAppBar(),
      bottomNavigationBar: const SafeArea(top: false, child: ActionBar()),
      body: ListView(
        children: [
          const _SectionHeader('AI'),
          ListTile(
            leading: const Icon(Icons.key),
            title: const Text('API Keys'),
            subtitle: const Text('Groq and OpenRouter keys'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ApiKeysScreen()),
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.smart_toy_outlined),
            title: const Text('Configure Models'),
            subtitle: const Text('Transcription, refinement, vision, and model downloads'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ModelsConfigScreen()),
            ),
          ),
          const _SectionHeader('Workflow'),
          ListTile(
            leading: const Icon(Icons.tune),
            title: const Text('Refinement Prompts'),
            subtitle: const Text('Prompts used to polish transcriptions'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PromptsScreen()),
            ),
          ),
          const Divider(height: 1),
          _PolishThresholdTile(),
          const _SectionHeader('Integrations'),
          _ObsidianVaultTile(),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
      child: Text(
        title.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.primary,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _PolishThresholdTile extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final threshold = ref.watch(polishThresholdSecondsProvider);

    return ListTile(
      leading: const Icon(Icons.auto_fix_high),
      title: const Text('Auto-polish threshold'),
      subtitle: Text(
        threshold == 0
            ? 'Always auto-polish'
            : 'Auto-polish recordings over $threshold seconds',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _showThresholdDialog(context, ref, threshold),
    );
  }

  Future<void> _showThresholdDialog(
      BuildContext context, WidgetRef ref, int current) async {
    int value = current;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Auto-polish threshold'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value == 0
                    ? 'Always auto-polish'
                    : 'Polish recordings over $value seconds',
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
              Slider(
                value: value.toDouble(),
                min: 0,
                max: 180,
                divisions: 18,
                label: value == 0 ? 'Always' : '${value}s',
                onChanged: (v) => setState(() => value = v.round()),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await ref
                    .read(sharedPreferencesProvider)
                    .setInt('polish_threshold_seconds', value);
                ref.invalidate(polishThresholdSecondsProvider);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ObsidianVaultTile extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vault = ref.watch(obsidianVaultProvider);

    return ListTile(
      leading: const Icon(Icons.book_outlined),
      title: const Text('Obsidian vault name'),
      subtitle: Text(vault.isEmpty ? 'Not set — uses default vault' : vault),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _showVaultDialog(context, ref, vault),
    );
  }

  Future<void> _showVaultDialog(
      BuildContext context, WidgetRef ref, String current) async {
    final ctrl = TextEditingController(text: current);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Obsidian vault name'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            hintText: 'Leave blank for default vault',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = ctrl.text.trim();
              Navigator.pop(ctx);
              ref.read(obsidianVaultProvider.notifier).state = value;
              ref.read(sharedPreferencesProvider).setString('obsidian_vault', value);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }
}
