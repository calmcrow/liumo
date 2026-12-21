// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../data/repository.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'rubbing_search_page.dart';
import 'single_list_page.dart';
import 'word_detail_page.dart';

/// 字典搜索页：真实字搜索 + 本地历史 + 静态部首/结构索引 + 热搜。
class DictionaryPage extends StatefulWidget {
  const DictionaryPage({super.key, this.initialQuery = '', Repository? repo})
    : _repoOverride = repo;

  final String initialQuery;
  final Repository? _repoOverride;

  @override
  State<DictionaryPage> createState() => _DictionaryPageState();
}

class _DictionaryPageState extends State<DictionaryPage> {
  final _controller = TextEditingController();
  late final Repository _repo;
  Future<DictResult>? _result;
  Future<List<String>>? _hot;
  List<String> _history = const <String>[];
  // 输入提示（书家名/碑帖名）
  Map<String, List<String>> _suggests = const <String, List<String>>{};
  bool _showSuggests = false;
  Timer? _suggestDebounce;

  @override
  void initState() {
    super.initState();
    _repo = widget._repoOverride ?? context.read<AppState>().repo;
    _controller.text = widget.initialQuery;
    _history = context.read<AppState>().store.searchHistory();
    _hot = _repo.hotWords(type: 2).catchError((_) => const <String>[]);
    if (widget.initialQuery.isNotEmpty) _search(widget.initialQuery);
  }

  @override
  void dispose() {
    _suggestDebounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  /// 输入提示防抖：300ms 后请求 searchSuggest。
  void _onSearchChanged(String v) {
    _suggestDebounce?.cancel();
    if (v.trim().isEmpty) {
      setState(() => _showSuggests = false);
      return;
    }
    _suggestDebounce = Timer(const Duration(milliseconds: 300), () async {
      try {
        final s = await _repo.searchSuggest(v.trim());
        if (!mounted) return;
        setState(() {
          _suggests = s;
          _showSuggests = s.isNotEmpty;
        });
      } catch (_) {}
    });
  }

  /// 点击提示项：书家 → 搜字例；碑帖 → 跳碑帖搜索。
  void _onSuggestTap(String title, String value) {
    setState(() => _showSuggests = false);
    _controller.text = value;
    if (title == '书家名') {
      // 用书家名查其字例（bt/single/list 不支持书家；改用搜字接口没有书家字段）
      // 直接搜碑帖（搜索页支持 keyword）
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RubbingSearchPage(initialQuery: value),
        ),
      );
    } else {
      _search(value);
    }
  }

  void _search(String word) {
    final q = word.trim();
    if (q.isEmpty) return;
    setState(() {
      // 错误由 AsyncView 统一展示，避免跨 async gap 使用 context。
      _result = _repo.dictionary(q);
      context.read<AppState>().store.addSearchHistory(q);
      _history = context.read<AppState>().store.searchHistory();
    });
  }

  void _clearHistory() {
    context.read<AppState>().store.clearSearchHistory();
    setState(() => _history = const <String>[]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('字典')),
      body: Column(
        children: <Widget>[
          _searchBar(),
          Expanded(
            child: Stack(
              children: <Widget>[
                _dictionaryBody(),
                // 输入提示浮层
                if (_showSuggests) _suggestPanel(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchBar() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
    child: Row(
      children: <Widget>[
        Expanded(
          child: TextField(
            controller: _controller,
            decoration: InputDecoration(
              hintText: '搜字、搜碑帖、搜书家',
              prefixIcon: const Icon(Icons.search, color: AppTheme.inkLight),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              isDense: true,
            ),
            onChanged: _onSearchChanged,
            onSubmitted: (_) {
              setState(() => _showSuggests = false);
              _search(_controller.text);
            },
          ),
        ),
        const SizedBox(width: 8),
        ElevatedButton(
          onPressed: () => _search(_controller.text),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.gold,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
          ),
          child: const Text('搜索'),
        ),
      ],
    ),
  );

  /// 点字例进单字详情页（若该字有对应碑帖 id 可传）。
  void _openWordDetail(DictResult data) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WordDetailPage(
          word: data.word.isEmpty ? _controller.text.trim() : data.word,
          hdPic: data.images.isNotEmpty ? data.images.first : '',
          repo: _repo,
        ),
      ),
    );
  }

  /// 输入提示浮层：书家名 / 碑帖名两组。
  Widget _suggestPanel() {
    return Positioned(
      top: 0,
      left: 16,
      right: 16,
      child: Material(
        elevation: 4,
        borderRadius: BorderRadius.circular(12),
        color: Colors.white,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: _suggests.entries
                .expand(
                  (e) => <Widget>[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      child: Text(
                        e.key,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.goldDark,
                        ),
                      ),
                    ),
                    ...e.value.map(
                      (v) => InkWell(
                        onTap: () => _onSuggestTap(e.key, v),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          child: Text(
                            v,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppTheme.ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
                .toList(),
          ),
        ),
      ),
    );
  }

  Widget _dictionaryBody() {
    final result = _result;
    if (result != null) {
      return AsyncView<DictResult>(
        future: result,
        builder: (data) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              Text(
                '${data.word}  ${data.pinyin}',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 8),
              if (data.variant.isNotEmpty)
                Text(
                  '异体：${data.variant}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.inkLight,
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                data.explain.isEmpty ? '暂无释义' : data.explain,
                style: const TextStyle(
                  fontSize: 15,
                  color: AppTheme.ink,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                '各书体字例',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisExtent: 90,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: data.images.length,
                itemBuilder: (context, i) => InkWell(
                  onTap: () => _openWordDetail(data),
                  child: RubbingImage(url: data.images[i], radius: 6),
                ),
              ),
            ],
          );
        },
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _showRadicalPicker,
                icon: const Icon(Icons.format_list_bulleted),
                label: const Text('按部首查询'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _showStructurePicker,
                icon: const Icon(Icons.account_tree_outlined),
                label: const Text('按结构查询'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _historySection(),
        const SizedBox(height: 20),
        _hotSection(),
      ],
    );
  }

  Widget _historySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Text(
              '搜索历史',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            IconButton(
              icon: const Icon(
                Icons.delete_outline,
                size: 18,
                color: AppTheme.inkLight,
              ),
              onPressed: _clearHistory,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: _history
              .map(
                (h) => ActionChip(
                  label: Text(h),
                  onPressed: () {
                    _controller.text = h;
                    _search(h);
                  },
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _hotSection() {
    final hot = _hot;
    if (hot == null) return const SizedBox.shrink();
    return FutureBuilder<List<String>>(
      future: hot,
      builder: (context, snap) {
        final words = snap.data ?? const <String>['永', '书', '春', '福'];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              '大家在搜',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              children: words
                  .take(20)
                  .map(
                    (w) => InkWell(
                      onTap: () {
                        _controller.text = w;
                        _search(w);
                      },
                      child: Text(
                        w,
                        style: const TextStyle(
                          fontSize: 15,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        );
      },
    );
  }

  void _showRadicalPicker() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      builder: (_) => FutureBuilder<List<String>>(
        future: _repo.radicalNames(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const SizedBox(height: 200, child: AppLoadingIndicator());
          }
          final names = snap.data ?? const <String>[];
          return SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    '按部首查询',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: names
                          .map(
                            (n) => ActionChip(
                              label: Text(
                                n,
                                style: const TextStyle(fontSize: 14),
                              ),
                              onPressed: () {
                                Navigator.pop(context);
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => SingleListPage(
                                      title: '部首「$n」',
                                      radical: n,
                                      repo: _repo,
                                    ),
                                  ),
                                );
                              },
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// 结构选择面板（真实接口 8 种）。
  void _showStructurePicker() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      builder: (_) => FutureBuilder<List<String>>(
        future: _repo.structureNames(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const SizedBox(height: 200, child: AppLoadingIndicator());
          }
          final names = snap.data ?? const <String>[];
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    '按结构查询',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: names
                          .map(
                            (n) => ActionChip(
                              label: Text(
                                n,
                                style: const TextStyle(fontSize: 14),
                              ),
                              onPressed: () {
                                Navigator.pop(context);
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => SingleListPage(
                                      title: '结构「$n」',
                                      structure: n,
                                      repo: _repo,
                                    ),
                                  ),
                                );
                              },
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
