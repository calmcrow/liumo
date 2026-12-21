// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/foundation.dart';

import '../core/remote_api.dart';
import '../data/local_store.dart';
import '../data/repository.dart';

/// 全局依赖与状态（无账号）。
class AppState extends ChangeNotifier {
  AppState({required this.repo, required this.store}) {
    _favorites.addAll(store.favorites());
  }

  final Repository repo;
  final LocalStore store;

  static Future<AppState> create() async {
    final api = ApiClient();
    try {
      return AppState(repo: Repository(api), store: await LocalStore.create());
    } catch (_) {
      api.dispose();
      rethrow;
    }
  }

  int _tab = 0;
  int get tab => _tab;
  set tab(int value) {
    if (value == _tab) return;
    _tab = value;
    notifyListeners();
  }

  final Set<String> _favorites = <String>{};
  Set<String> get favorites => Set.unmodifiable(_favorites);

  Future<void> toggleFavorite(String id) async {
    final wasFavorite = _favorites.contains(id);
    if (wasFavorite) {
      _favorites.remove(id);
    } else {
      _favorites.add(id);
    }
    notifyListeners();
    try {
      await store.setFavorite(id, favorite: !wasFavorite);
    } catch (_) {
      if (wasFavorite) {
        _favorites.add(id);
      } else {
        _favorites.remove(id);
      }
      notifyListeners();
      rethrow;
    }
  }

  bool isFavorite(String id) => _favorites.contains(id);

  Future<void> toggleFavoriteRubbing(
    int id, {
    required String title,
    required String pic,
  }) async {
    final key = 'rubbing:$id';
    final favorite = !isFavorite(key);
    await store.setFavoriteRubbing(id, <String, dynamic>{
      'title': title,
      'pic': pic,
    }, favorite: favorite);
    favorite ? _favorites.add(key) : _favorites.remove(key);
    notifyListeners();
  }

  @override
  void dispose() {
    repo.dispose();
    super.dispose();
  }
}
