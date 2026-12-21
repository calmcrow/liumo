// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_android/shared_preferences_android.dart';

import '../models/models.dart';

/// 全部本地持久化：收藏、历史、集字作品、临帖时长。无账号、无云同步。
class LocalStore {
  LocalStore(this._prefs);

  final SharedPreferencesWithCache _prefs;

  static const _favorites = 'local.favorites';
  static const _history = 'local.searchHistory';
  static const _works = 'local.jiziWorks';
  static const _studySeconds = 'local.studySeconds';

  static Future<LocalStore> create() async => LocalStore(
    await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(),
      // Keep using the legacy Android store so existing favorites and
      // browsing data remain available after upgrading the app.
      sharedPreferencesOptions: const SharedPreferencesAsyncAndroidOptions(
        backend: SharedPreferencesAndroidBackendLibrary.SharedPreferences,
      ),
    ),
  );

  Set<String> favorites() =>
      _prefs.getStringList(_favorites)?.toSet() ?? <String>{};

  Future<void> setFavorite(String id, {required bool favorite}) async {
    final set = favorites();
    favorite ? set.add(id) : set.remove(id);
    await _prefs.setStringList(_favorites, set.toList()..sort());
  }

  /// Persist the id and its offline metadata before exposing the new state.
  Future<void> setFavoriteRubbing(
    int id,
    Map<String, dynamic> info, {
    required bool favorite,
  }) async {
    final key = 'rubbing:$id';
    final previous = favoriteRubbings();
    final metadata = Map<String, Map<String, dynamic>>.from(previous);
    if (favorite) {
      metadata['$id'] = info;
    } else {
      metadata.remove('$id');
    }
    await setFavorite(key, favorite: favorite);
    try {
      await _prefs.setString('local.favoriteRubbings', jsonEncode(metadata));
    } catch (_) {
      await setFavorite(key, favorite: !favorite);
      rethrow;
    }
  }

  List<String> searchHistory() => _prefs.getStringList(_history) ?? <String>[];

  Future<void> addSearchHistory(String word) async {
    final normalized = word.trim();
    if (normalized.isEmpty) return;
    final list = searchHistory()..remove(normalized);
    list.insert(0, normalized);
    await _prefs.setStringList(_history, list.take(30).toList());
  }

  Future<void> clearSearchHistory() async => _prefs.remove(_history);

  Future<void> removeSearchHistory(String word) async {
    final list = searchHistory()..remove(word);
    await _prefs.setStringList(_history, list);
  }

  List<JiziWork> works() {
    final raw = _prefs.getStringList(_works) ?? const [];
    return raw
        .map((s) {
          try {
            return JiziWork.fromJson(
              Map<String, dynamic>.from(jsonDecode(s) as Map),
            );
          } catch (_) {
            return null;
          }
        })
        .whereType<JiziWork>()
        .toList();
  }

  Future<void> saveWork(JiziWork work) async {
    final list =
        works()
            .where((saved) => saved.id != work.id)
            .map((saved) => saved.toJson())
            .toList()
          ..add(work.toJson());
    await _prefs.setStringList(_works, list.map(jsonEncode).toList());
  }

  Future<void> deleteWork(String id) async {
    final list = works()
        .where((w) => w.id != id)
        .map((w) => jsonEncode(w.toJson()))
        .toList();
    await _prefs.setStringList(_works, list);
  }

  int studySeconds() => _prefs.getInt(_studySeconds) ?? 0;

  // ==== 首页搜索模式缓存（字典 / 碑帖）====
  String searchMode() => _prefs.getString('local.searchMode') ?? 'stele';

  Future<void> saveSearchMode(String mode) async =>
      _prefs.setString('local.searchMode', mode);

  // ==== 搜索缓存（上次搜什么、结果是什么）====
  String lastSearchQuery() => _prefs.getString('local.lastSearchQuery') ?? '';

  Future<void> saveLastSearchQuery(String q) async =>
      _prefs.setString('local.lastSearchQuery', q);

  List<Map<String, dynamic>> searchCache(String query) {
    final raw = _prefs.getString(
      'local.searchCache.v2.rubbing.${query.trim()}',
    );
    if (raw == null || raw.isEmpty) return const <Map<String, dynamic>>[];
    try {
      final list = jsonDecode(raw) as List;
      return list.cast<Map<String, dynamic>>();
    } catch (_) {
      return const <Map<String, dynamic>>[];
    }
  }

  Future<void> saveSearchCache(
    String query,
    List<Map<String, dynamic>> items,
  ) async {
    if (query.trim().isEmpty) return;
    await _prefs.setString(
      'local.searchCache.v2.rubbing.${query.trim()}',
      jsonEncode(items),
    );
  }

  // ==== 收藏的碑帖展示信息（id -> {title, pic}）====
  Map<String, Map<String, dynamic>> favoriteRubbings() {
    final raw = _prefs.getString('local.favoriteRubbings');
    if (raw == null || raw.isEmpty) {
      return const <String, Map<String, dynamic>>{};
    }
    try {
      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      return map.map(
        (k, v) => MapEntry(k, Map<String, dynamic>.from(v as Map)),
      );
    } catch (_) {
      return const <String, Map<String, dynamic>>{};
    }
  }

  Future<void> saveFavoriteRubbing(String id, Map<String, dynamic> info) async {
    final map = Map<String, Map<String, dynamic>>.from(favoriteRubbings());
    map[id] = info;
    await _prefs.setString('local.favoriteRubbings', jsonEncode(map));
  }

  Future<void> removeFavoriteRubbing(String id) async {
    final map = Map<String, Map<String, dynamic>>.from(favoriteRubbings());
    map.remove(id);
    await _prefs.setString('local.favoriteRubbings', jsonEncode(map));
  }

  // ==== 浏览历史（看过的碑帖，首页展示）====
  static const _browseHistory = 'local.browseHistory';

  /// Newest-first list of visited rubbings: {id, title, pic}.
  List<Map<String, dynamic>> browseHistory() {
    final raw = _prefs.getString(_browseHistory);
    if (raw == null || raw.isEmpty) return const <Map<String, dynamic>>[];
    try {
      final list = jsonDecode(raw) as List;
      return list.cast<Map<String, dynamic>>();
    } catch (_) {
      return const <Map<String, dynamic>>[];
    }
  }

  Future<void> addBrowseHistory(int rubbingId, String title, String pic) async {
    final list = browseHistory()
      ..removeWhere((e) => '${e['id']}' == '$rubbingId');
    list.insert(0, <String, dynamic>{
      'id': rubbingId,
      'title': title,
      'pic': pic,
      'ts': DateTime.now().millisecondsSinceEpoch,
    });
    await _prefs.setString(_browseHistory, jsonEncode(list.take(30).toList()));
  }

  Future<void> clearBrowseHistory() async => _prefs.remove(_browseHistory);

  // ==== 单字页上次打开的字（按碑帖缓存）====
  int lastWordId(int rubbingId) =>
      _prefs.getInt('local.lastWord.$rubbingId') ?? 0;

  Future<void> saveLastWordId(int rubbingId, int wordId) async =>
      _prefs.setInt('local.lastWord.$rubbingId', wordId);

  // ==== 整帖浏览位置缓存（上次看到哪、缩放多少）====
  // key: "local.view.<rubbingId>" -> {"offset": double, "scale": double}

  Map<String, dynamic>? viewState(int rubbingId) {
    final raw = _prefs.getString('local.view.$rubbingId');
    if (raw == null || raw.isEmpty) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveViewState(int rubbingId, double offset, double scale) async {
    await _prefs.setString(
      'local.view.$rubbingId',
      jsonEncode(<String, dynamic>{'offset': offset, 'scale': scale}),
    );
  }

  Future<void> addStudySeconds(int seconds) async =>
      _prefs.setInt(_studySeconds, studySeconds() + seconds);
}
