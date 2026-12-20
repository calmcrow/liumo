// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/foundation.dart';
import '../core/remote_api.dart';
import '../data/local_store.dart';
import '../data/repository.dart';

/// 全局依赖与状态（无账号）。
class AppState extends ChangeNotifier {
  AppState({required this.repo, required this.store});

  late final Repository repo;
  late final LocalStore store;

  static Future<AppState> create() async {
    final api = ApiClient();
    return AppState(repo: Repository(api), store: await LocalStore.create());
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

  void loadFavorites() {
    _favorites
      ..clear()
      ..addAll(store.favorites());
    notifyListeners();
  }

  Future<void> toggleFavorite(String id) async {
    if (!_favorites.add(id)) _favorites.remove(id);
    await store.toggleFavorite(id);
    notifyListeners();
  }

  bool isFavorite(String id) => _favorites.contains(id);
}
