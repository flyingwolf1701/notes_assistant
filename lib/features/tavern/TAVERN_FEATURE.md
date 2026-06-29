# Tavern Feature — Handoff Doc

## What is this?

A character-based roleplay chat system added as a new tab ("Tavern") in the app's action bar. Users create AI characters with custom names, personas, avatars, and background images, then have conversations with them powered by the same LLM already used for note refinement.

---

## What was the initial idea?

Add a "fun" counterpart to the serious notes/transcription workflow — a place to chat with fictional characters, personas, or assistants. The name "Tavern" evokes a fantasy RPG setting where you meet NPCs.

---

## Current state (branched off main ~June 2026)

**Working / complete:**
- Character creation and editing (name, description, persona/system prompt, greeting)
- Avatar and background image support (pick from gallery or AI-generate via SiliconFlow)
- Chat UI with character voice (system prompt keeps them in character)
- Chat history persisted locally per character (SharedPreferences)
- "Tavern" button added to the action bar (5th tab, `Icons.auto_stories`)
- Clear chat history without deleting the character
- Image generation via SiliconFlow API (FLUX, SD 3.5, Kolors models)
- Video background support (pick from gallery, preview before use)

**Not done / known gaps:**
- Background videos don't loop visually (looping is set in code but needs verification)
- No chat history pruning — long conversations will grow indefinitely
- No cloud sync — everything is local only
- No character templates to get started quickly
- SiliconFlow API key must be configured separately (Settings → API Keys)

---

## How it fits into the app

The Tavern button was added to `lib/features/transcription/ui/widgets/action_bar.dart` as a 5th tab. Tapping it pushes `TavernScreen`. The character chat reuses `refineServiceProvider` (from `transcription_provider.dart`) — the same OpenAI-compatible API already wired up for note refinement — so no new LLM config is needed beyond what the user already has set.

---

## Key files

| File | Purpose |
|------|---------|
| `lib/features/tavern/models/character.dart` | `Character` + `TavernMessage` data models |
| `lib/features/tavern/repositories/character_repository.dart` | SharedPreferences persistence (key: `tavern_characters_v1`) |
| `lib/features/tavern/providers/character_provider.dart` | Riverpod state: character list, chat state, image gen |
| `lib/features/tavern/services/image_gen_service.dart` | SiliconFlow HTTP client for AI image generation |
| `lib/features/tavern/ui/screens/tavern_screen.dart` | Character grid home screen |
| `lib/features/tavern/ui/screens/character_chat_screen.dart` | Chat UI |
| `lib/features/tavern/ui/screens/character_edit_screen.dart` | Create/edit character form |
| `lib/features/tavern/ui/screens/media_picker_screen.dart` | Gallery picker + AI image generator |

---

## New dependencies added

```yaml
video_player: ^2.9.1   # video backgrounds in chat
image_picker: 1.0.7    # gallery access for avatars/backgrounds
```

---

## How the chat API works

When a user sends a message, `tavernChatProvider.sendMessage()`:
1. Appends the user message optimistically (shows immediately)
2. Builds a message array: system prompt (`"You are [name]. [persona]. Stay in character."`) + greeting as first assistant message + full history
3. Calls the existing `refineServiceProvider` (Groq / OpenAI-compatible)
4. Appends the response and saves to SharedPreferences

---

## Where to pick up

Good first tasks if returning to this:
1. Test the full flow on device — create a character, chat, clear history, delete
2. Verify video looping works in `character_chat_screen.dart`
3. Add message history pruning (keep last N messages to avoid token bloat)
4. Consider surfacing a "configure SiliconFlow key" prompt inside `MediaPickerScreen` if the key is missing, rather than failing silently
