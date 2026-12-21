// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/remote_api.dart';
import '../core/theme.dart';
import '../data/repository.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'author_rubbings_page.dart';
import 'imprint_detail_page.dart';
import 'rubbing_browse_page.dart';
import 'rubbing_list_page.dart';
import 'rubbing_search_page.dart';

/// 碑帖页（全面重写）：
/// - 碑帖 Tab：分类（sort/config 真实数据）分组展示，可分页
/// - 印谱 Tab：imprint/list 真实数据，点进印谱详情（卷页图）
/// - 书家 Tab：朝代分组（bt/dynasty/auther 真实数据），点书家进其碑帖列表
class StelePage extends StatefulWidget {
  const StelePage({super.key});
  @override
  State<StelePage> createState() => _StelePageState();
}

class _StelePageState extends State<StelePage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  TabController? _authorTabs; // 书家 Tab 的 controller（数据加载后创建）
  final TextEditingController _search = TextEditingController();
  late final Repository _repo;
  late final Future<List<SortCategory>> _categories;
  late final Future<RubbingPage> _featured;
  late final Future<List<Imprint>> _imprints;
  late final Future<List<AuthorGroup>> _authors;
  final Map<int, Future<RubbingPage>> _categoryContent =
      <int, Future<RubbingPage>>{};

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _repo = context.read<AppState>().repo;
    _categories = _repo.sortConfig();
    _featured = _repo.sortContent(type: 1, perPage: 9);
    _imprints = _repo.imprintList();
    _authors = _repo.authorGroups();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _authorTabs?.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        _searchBar(),
        TabBar(
          controller: _tabs,
          labelColor: AppTheme.goldDark,
          unselectedLabelColor: AppTheme.ink,
          indicatorColor: AppTheme.goldDark,
          tabs: const <Widget>[
            Tab(text: '碑帖'),
            Tab(text: '印谱'),
            Tab(text: '书家'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: <Widget>[_steleTab(), _imprintTab(), _authorTab()],
          ),
        ),
      ],
    );
  }

  Widget _searchBar() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
    child: Row(
      children: <Widget>[
        Expanded(
          child: TextField(
            controller: _search,
            decoration: InputDecoration(
              hintText: '搜索帖名、书法家',
              prefixIcon: const Icon(Icons.search, color: AppTheme.inkLight),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              isDense: true,
            ),
            onSubmitted: (_) => _goSearch(),
          ),
        ),
        const SizedBox(width: 8),
        ElevatedButton(
          onPressed: _goSearch,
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

  void _goSearch() {
    final q = _search.text.trim();
    if (q.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RubbingSearchPage(initialQuery: q),
      ),
    );
  }

  // ==================== 碑帖 Tab ====================

  Widget _steleTab() {
    return ListView(
      children: <Widget>[
        AsyncView<List<SortCategory>>(
          future: _categories,
          builder: (categories) => Column(
            children: <Widget>[
              // 精选（type=1）
              SectionTitle(
                title: '精选碑帖',
                onMore: () =>
                    _openCategory(categories.isEmpty ? null : categories.first),
              ),
              AsyncView<RubbingPage>(
                future: _featured,
                builder: (page) => _grid(page.items),
              ),
              // 各分类专题（type=2）
              ...categories
                  .where((c) => c.type == 2)
                  .map(
                    (c) => Column(
                      children: <Widget>[
                        SectionTitle(
                          title: c.title,
                          onMore: () => _openCategory(c),
                        ),
                        FutureBuilder<RubbingPage>(
                          future: _categoryContent.putIfAbsent(
                            c.id,
                            () => _repo.sortContent(
                              type: 2,
                              id: c.id,
                              perPage: 9,
                            ),
                          ),
                          builder: (context, snap) {
                            if (snap.connectionState ==
                                ConnectionState.waiting) {
                              return const SizedBox(
                                height: 150,
                                child: AppLoadingIndicator(),
                              );
                            }
                            return _grid(snap.data?.items ?? const <Rubbing>[]);
                          },
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  void _openCategory(SortCategory? category) {
    if (category == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RubbingListPage(
          title: category.title,
          type: category.type,
          id: category.id,
          repo: context.read<AppState>().repo,
        ),
      ),
    );
  }

  Widget _grid(List<Rubbing> list) {
    if (list.isEmpty) {
      return const SizedBox(height: 80);
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 150,
        mainAxisExtent: 160,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: list.length,
      itemBuilder: (context, i) {
        final r = list[i];
        return InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  RubbingBrowsePage(rubbingId: r.id, title: r.title),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: RubbingImage(url: ApiClient.imageUrl(r.pic), radius: 8),
              ),
              const SizedBox(height: 4),
              Text(
                r.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppTheme.ink),
              ),
            ],
          ),
        );
      },
    );
  }

  // ==================== 印谱 Tab ====================

  Widget _imprintTab() {
    return AsyncView<List<Imprint>>(
      future: _imprints,
      builder: (list) => GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 220,
          mainAxisExtent: 220,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: list.length,
        itemBuilder: (context, i) {
          final it = list[i];
          return InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    ImprintDetailPage(imprintId: it.id, title: it.title),
              ),
            ),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: RubbingImage(
                      url: ApiClient.imageUrl(it.cover),
                      radius: 0,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      it.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 13, color: AppTheme.ink),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ==================== 书家 Tab ====================

  Widget _authorTab() {
    return FutureBuilder<List<AuthorGroup>>(
      future: _authors,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const AppLoadingIndicator();
        }
        final groups = snap.data ?? const <AuthorGroup>[];
        if (groups.isEmpty) {
          return const Center(child: Text('暂无书家数据'));
        }
        // controller 只创建一次；数据不变时不重建，保持 tab 位置
        if (_authorTabs == null || _authorTabs!.length != groups.length) {
          _authorTabs?.dispose();
          _authorTabs = TabController(length: groups.length, vsync: this);
        }
        return Column(
          children: <Widget>[
            TabBar(
              controller: _authorTabs,
              isScrollable: true,
              labelColor: AppTheme.goldDark,
              unselectedLabelColor: AppTheme.ink,
              indicatorColor: AppTheme.goldDark,
              tabs: groups.map((g) => Tab(text: g.title)).toList(),
            ),
            Expanded(
              child: TabBarView(
                controller: _authorTabs,
                children: groups.map((g) => _authorGrid(g.authors)).toList(),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _authorGrid(List<MasterAuthor> authors) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 150,
        mainAxisExtent: 110,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: authors.length,
      itemBuilder: (context, i) {
        final a = authors[i];
        return InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  AuthorRubbingsPage(authorName: a.name, authorId: a.id),
            ),
          ),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            alignment: Alignment.center,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                CircleAvatar(
                  radius: 26,
                  backgroundColor: const Color(0xFFEFE8DA),
                  child: Text(
                    a.name.isEmpty ? '师' : a.name.substring(0, 1),
                    style: const TextStyle(
                      color: AppTheme.goldDark,
                      fontSize: 20,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  a.name,
                  style: const TextStyle(fontSize: 12, color: AppTheme.ink),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
