import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/character.dart';

const _kKey = 'tavern_characters_v1';

class CharacterRepository {
  CharacterRepository(this._prefs);
  final SharedPreferences _prefs;

  List<Character> loadAll() {
    final raw = _prefs.getString(_kKey);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => Character.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> save(Character character) async {
    final all = loadAll();
    all.insert(0, character);
    await _persist(all);
  }

  Future<void> update(Character character) async {
    final all = loadAll();
    final idx = all.indexWhere((c) => c.id == character.id);
    if (idx != -1) all[idx] = character;
    await _persist(all);
  }

  Future<void> delete(String id) async {
    final all = loadAll()..removeWhere((c) => c.id == id);
    await _persist(all);
  }

  Future<void> _persist(List<Character> all) async {
    await _prefs.setString(
        _kKey, jsonEncode(all.map((c) => c.toJson()).toList()));
  }
}
