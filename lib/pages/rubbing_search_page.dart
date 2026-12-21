// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/remote_api.dart';
import '../core/theme.dart';
import '../data/repository.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'rubbing_browse_page.dart';
import 'video_player_page.dart';

/// 碑帖搜索页：像普通软件一样搜索碑帖，点开看整帖/单字大字。
/// 搜索基于匿名可用的列表接口做本地过滤，不依赖账号。
class RubbingSearchPage extends StatefulWidget {
  const RubbingSearchPage({super.key, this.initialQuery = ''});
  final String initialQuery;

  @override
  State<RubbingSearchPage> createState() => _RubbingSearchPageState();
}

class _RubbingSearchPageState extends State<RubbingSearchPage> {
  final _controller = TextEditingController();
  late final Repository _repo;
  Future<List<Rubbing>>? _result;
  List<Rubbing> _cachedResult = const <Rubbing>[];
  bool _showCached = false;
  Object? _searchError;
  String _searched = '';
  List<String> _history = const <String>[];

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    _repo = state.repo;
    _history = state.store.searchHistory();
    final q = widget.initialQuery.isNotEmpty
        ? widget.initialQuery
        : state.store.lastSearchQuery();
    _controller.text = q;
    // 只有从外部带明确关键词进来（如首页搜索栏）才直接出结果；
    // 否则先展示搜索历史，由用户点击/输入触发。
    if (widget.initialQuery.isNotEmpty) _doSearch(widget.initialQuery);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _doSearch(String q) {
    final query = q.trim();
    if (query.isEmpty) return;
    final state = context.read<AppState>();
    final cached = state.store.searchCache(query);
    state.store.saveLastSearchQuery(query);
    state.store.addSearchHistory(query);
    setState(() {
      _history = state.store.searchHistory();
      _searched = query;
      // 有缓存先用缓存，避免重复麻烦；同时后台刷新
      _cachedResult = cached.map(Rubbing.fromJson).toList();
      _showCached = cached.isNotEmpty;
      _searchError = null;
      _result = Future<List<Rubbing>>.value(_cachedResult);
    });
    final request = _repo.searchRubbings(query);
    if (cached.isEmpty) _result = request;
    request
        .then((list) {
          if (!mounted || _searched != query) return;
          setState(() {
            _cachedResult = list;
            _showCached = false;
            _result = Future<List<Rubbing>>.value(list);
          });
          state.store.saveSearchCache(
            query,
            list.map((r) => r.toJson()).toList(),
          );
        })
        .catchError((Object error) {
          if (mounted && _searched != query) return;
          if (mounted && !_showCached) {
            setState(() => _searchError = error);
          }
        });
  }

  void _removeHistory(String q) {
    final state = context.read<AppState>();
    state.store.removeSearchHistory(q);
    setState(() => _history = state.store.searchHistory());
  }

  void _clearHistory() {
    context.read<AppState>().store.clearSearchHistory();
    setState(() => _history = const <String>[]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('搜索碑帖')),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: InputDecoration(
                      hintText: '搜索帖名、书法家',
                      prefixIcon: const Icon(
                        Icons.search,
                        color: AppTheme.inkLight,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      isDense: true,
                    ),
                    onSubmitted: _doSearch,
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () => _doSearch(_controller.text),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.gold,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                      horizontal: 18,
                    ),
                  ),
                  child: const Text('搜索'),
                ),
              ],
            ),
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    final result = _result;
    if (_showCached) return _results(_cachedResult);
    if (_searchError != null) {
      return Center(child: Text('搜索失败：$_searchError'));
    }
    if (result == null) {
      if (_history.isEmpty) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.search, size: 48, color: AppTheme.inkLight),
              const SizedBox(height: 12),
              const Text(
                '输入帖名或书法家开始搜索',
                style: TextStyle(fontSize: 14, color: AppTheme.inkLight),
              ),
            ],
          ),
        );
      }
      return ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Row(
            children: <Widget>[
              const Text(
                '搜索历史',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: _clearHistory,
                child: const Text('清空', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _history.map((h) {
              return InputChip(
                label: Text(h),
                onPressed: () {
                  _controller.text = h;
                  _doSearch(h);
                },
                onDeleted: () => _removeHistory(h),
                deleteIcon: const Icon(Icons.close, size: 16),
              );
            }).toList(),
          ),
        ],
      );
    }
    return AsyncView<List<Rubbing>>(future: result, builder: _results);
  }

  Widget _results(List<Rubbing> list) {
    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.search_off, size: 48, color: AppTheme.inkLight),
            const SizedBox(height: 12),
            Text(
              '没有找到与「$_searched」相关的碑帖',
              style: const TextStyle(fontSize: 14, color: AppTheme.inkLight),
            ),
          ],
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final r = list[i];
        return InkWell(
          onTap: () => _openWholeImage(r),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            padding: const EdgeInsets.all(10),
            child: Row(
              children: <Widget>[
                RubbingImage(
                  url: ApiClient.imageUrl(r.pic),
                  width: 78,
                  height: 92,
                  radius: 8,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        r.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        r.author.isEmpty ? '佚名' : r.author,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.inkLight,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          // Show only the actions this rubbing actually supports.
                          if (r.wordCount > 0)
                            Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: RoundAction(
                                label: '单字',
                                onTap: () => _openBrowse(r),
                              ),
                            ),
                          if (r.hasVideo > 0)
                            Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: RoundAction(
                                label: '示范',
                                onTap: () => _openVideo(r),
                              ),
                            ),
                          if (r.wordCount == 0 && r.hasVideo == 0)
                            const Text(
                              '暂无单字和示范',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.inkLight,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 点卡片本身：打开整帖浏览（整帖页图 + 单字 + 释文 + 视频）。
  void _openWholeImage(Rubbing r) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RubbingBrowsePage(rubbingId: r.id, title: r.title),
      ),
    );
  }

  void _openBrowse(Rubbing r) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            RubbingBrowsePage(rubbingId: r.id, title: r.title, initialView: 1),
      ),
    );
  }

  void _openVideo(Rubbing r) {
    // 示范视频按字返回：取该碑帖第一个字，直接进入视频页
    late final BuildContext dialogContext;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        dialogContext = context;
        return const Center(child: AppLoadingIndicator());
      },
    );
    final repo = context.read<AppState>().repo;
    void closeLoading() {
      if (dialogContext.mounted &&
          ModalRoute.of(dialogContext)?.isCurrent == true) {
        Navigator.of(dialogContext).pop();
      }
    }

    repo
        .words(r.id)
        .then((list) {
          if (!mounted) return;
          closeLoading();
          if (list.isEmpty) {
            ScaffoldMessenger.of(context)
                .showSnackBar(const SnackBar(content: Text('该碑帖暂无单字')));
            return;
          }
          final w = list.first;
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => VideoPlayerPage(
                rubbingId: r.id.toString(),
                wordsId: w.wid.toString(),
                word: w.word,
                repo: _repo,
              ),
            ),
          );
        })
        .catchError((_) {
          if (!mounted) return;
          closeLoading();
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('加载失败，请重试')));
        });
  }
}
