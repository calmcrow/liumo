// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/material.dart';
import '../core/remote_api.dart';
import '../core/theme.dart';
import '../data/repository.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'word_detail_page.dart';

/// 查同字结果页（对齐官方搜字页）：
/// 书体 Tab（楷行草隶篆）→ 书家筛选 chips → 当前字大字展示 → 三列字图网格。
class SameWordPage extends StatefulWidget {
  const SameWordPage({
    super.key,
    required this.word,
    required this.repo,
    this.rubbingId = '',
    this.wordsId = '',
  });
  final String word;
  final Repository repo;
  final String rubbingId;
  final String wordsId;

  @override
  State<SameWordPage> createState() => _SameWordPageState();
}

class _SameWordPageState extends State<SameWordPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  Future<List<DictWord>>? _future;
  int _chiroId = 6; // 楷
  String _authorFilter = '';
  static const List<Map<String, dynamic>> _chiro = <Map<String, dynamic>>[
    {'id': 6, 'title': '楷'},
    {'id': 5, 'title': '行'},
    {'id': 4, 'title': '草'},
    {'id': 3, 'title': '隶'},
    {'id': 1, 'title': '篆'},
  ];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 5, vsync: this);
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging) {
        setState(() => _chiroId = _chiro[_tabs.index]['id'] as int);
        _load();
      }
    });
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _load() {
    _future = widget.repo
        .searchWord(widget.word, chirographyId: _chiroId)
        .then((list) {
      if (_authorFilter.isEmpty) return list;
      return list
          .where((w) => w.author.contains(_authorFilter))
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.word)),
      body: Column(
        children: <Widget>[
          // 书体 Tab
          TabBar(
            controller: _tabs,
            labelColor: AppTheme.goldDark,
            unselectedLabelColor: AppTheme.inkLight,
            indicatorColor: AppTheme.goldDark,
            tabs: _chiro
                .map((c) => Tab(text: c['title'] as String))
                .toList(),
          ),
          // 书家筛选 chips
          SizedBox(
            height: 44,
            child: FutureBuilder<List<DictWord>>(
              future: _future,
              builder: (context, snap) {
                final authors = <String>{};
                for (final w in snap.data ?? const <DictWord>[]) {
                  if (w.author.isNotEmpty) authors.add(w.author);
                }
                final names = authors.take(12).toList();
                return ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: names.length + 1,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (context, i) {
                    final name = i == 0 ? '全部书家' : names[i - 1];
                    final active = _authorFilter == (i == 0 ? '' : names[i - 1]);
                    return ActionChip(
                      label: Text(name,
                          style: TextStyle(
                              fontSize: 12,
                              color: active ? Colors.white : AppTheme.ink)),
                      backgroundColor:
                          active ? AppTheme.goldDark : Colors.white,
                      onPressed: () {
                        setState(() {
                          _authorFilter = i == 0 ? '' : names[i - 1];
                          _load();
                        });
                      },
                    );
                  },
                );
              },
            ),
          ),
          Expanded(
            child: AsyncView<List<DictWord>>(
              future: _future,
              builder: (list) {
                if (list.isEmpty) {
                  return Center(
                    child: Text('暂无「${widget.word}」的字例',
                        style: const TextStyle(
                            color: AppTheme.inkLight, fontSize: 13)),
                  );
                }
                return GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    childAspectRatio: 0.78,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 16,
                  ),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final w = list[i];
                    return InkWell(
                      onTap: () {
                        Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => WordDetailPage(
                            word: w.word,
                            hdPic: w.pic,
                            repo: widget.repo,
                            rubbingId: w.rubbingId.toString(),
                            allWords: const <WordItem>[],
                          ),
                        ));
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: RubbingImage(
                                  url: ApiClient.imageUrl(w.pic), radius: 8),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(w.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 13, color: AppTheme.ink)),
                          Text(w.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 11, color: AppTheme.inkLight)),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
