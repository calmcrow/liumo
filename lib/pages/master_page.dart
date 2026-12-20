// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/remote_api.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'author_rubbings_page.dart';
import 'rubbing_browse_page.dart';
import 'video_player_page.dart';

/// 书家页：真实接口 bt/dynasty/auther 的年代分组；点书家展示其代表碑帖。
/// 说明：原帖按书家取碑帖的接口参数在缺失字符串区，无法静态还原；
/// 这里用 sort/content 的公开数据按作者名过滤，保证不编造接口。
class MasterPage extends StatefulWidget {
  const MasterPage({super.key, this.initialName = ''});
  final String initialName;

  @override
  State<MasterPage> createState() => _MasterPageState();
}

class _MasterPageState extends State<MasterPage> {
  Future<List<AuthorGroup>>? _groups;
  Future<RubbingPage>? _all;
  MasterAuthor? _selected;

  /// 重新加载（网络抖动/失败后点重试）。
  void _reload() {
    final repo = context.read<AppState>().repo;
    setState(() {
      _groups = repo.authorGroups();
      _all = repo.sortContent(type: 1, perPage: 100);
    });
  }

  @override
  void initState() {
    super.initState();
    final repo = context.read<AppState>().repo;
    _groups = repo.authorGroups();
    _all = repo.sortContent(type: 1, perPage: 100);
    if (widget.initialName.isNotEmpty) {
      _selected = MasterAuthor(id: 0, name: widget.initialName);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('书法名家')),
      body: AsyncView<List<AuthorGroup>>(
        future: _groups!,
        onRetry: _reload,
        builder: (groups) => DefaultTabController(
          length: groups.isEmpty ? 1 : groups.length,
          child: Column(
            children: <Widget>[
              TabBar(
                isScrollable: true,
                labelColor: AppTheme.goldDark,
                unselectedLabelColor: AppTheme.ink,
                indicatorColor: AppTheme.goldDark,
                tabs: groups.isEmpty
                    ? const <Widget>[Tab(text: '书家')]
                    : groups.map((g) => Tab(text: g.title)).toList(),
              ),
              Expanded(
                child: groups.isEmpty
                    ? const Center(child: Text('暂无书家数据'))
                    : TabBarView(
                        children: groups.map((g) => _authorGrid(g.authors)).toList(),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _authorGrid(List<MasterAuthor> authors) {
    return ListView(
      children: <Widget>[
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisExtent: 110,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          itemCount: authors.length,
          itemBuilder: (context, i) {
            final a = authors[i];
            final active = _selected?.id == a.id && _selected?.name == a.name;
            return InkWell(
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => AuthorRubbingsPage(authorName: a.name, authorId: a.id),
              )),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: active ? AppTheme.goldDark : Colors.grey.shade200,
                    width: active ? 2 : 1,
                  ),
                ),
                alignment: Alignment.center,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: const Color(0xFFEFE8DA),
                      child: Text(a.name.substring(0, 1),
                          style: const TextStyle(color: AppTheme.goldDark, fontSize: 20)),
                    ),
                    const SizedBox(height: 6),
                    Text(a.name, style: const TextStyle(fontSize: 12, color: AppTheme.ink)),
                  ],
                ),
              ),
            );
          },
        ),
        const SectionTitle(title: '代表碑帖'),
        _rubbingsOfSelected(),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _rubbingsOfSelected() {
    final selected = _selected;
    if (selected == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Text('请先在上方选择一位书家',
            style: TextStyle(color: AppTheme.inkLight, fontSize: 13)),
      );
    }
    return AsyncView<RubbingPage>(
      future: _all!,
      onRetry: _reload,
      builder: (page) {
        // 按作者名匹配；原帖字段偶有 ahthor_name 拼写，模型已兼容。
        final matched = page.items
            .where((r) => r.author == selected.name || r.author.contains(selected.name))
            .toList();
        if (matched.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            child: Text('精选列表中暂无「${selected.name}」的碑帖，可在碑帖 Tab 继续浏览。',
                style: const TextStyle(color: AppTheme.inkLight, fontSize: 13)),
          );
        }
        return _masterRubbingList(matched, selected.name);
      },
    );
  }

  Widget _masterRubbingList(List<Rubbing> list, String authorName) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final r = list[i];
        return InkWell(
          onTap: () => _openBrowse(r),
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
              RubbingImage(url: ApiClient.imageUrl(r.pic), width: 78, height: 92, radius: 8),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(r.title,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.ink)),
                    const SizedBox(height: 4),
                    Text(r.author.isEmpty ? authorName : r.author,
                        style: const TextStyle(fontSize: 13, color: AppTheme.inkLight)),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        if (r.wordCount > 0)
                          _round('单字', () => _openBrowse(r)),
                        if (r.hasVideo > 0)
                          _round('示范', () => _openVideo(r)),
                        if (r.wordCount == 0 && r.hasVideo == 0)
                          const Text('暂无单字和示范',
                              style: TextStyle(
                                  fontSize: 12, color: AppTheme.inkLight)),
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

  Widget _round(String label, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 10),
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.gold.withOpacity(0.6)),
              color: Colors.white,
            ),
            child: Text(label, style: const TextStyle(fontSize: 13, color: AppTheme.ink)),
          ),
        ),
      );

  void _openBrowse(Rubbing r) {
    // A card click always opens the whole rubbing, never the word grid.
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => RubbingBrowsePage(rubbingId: r.id, title: r.title),
    ));
  }

  void _openVideo(Rubbing r) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: LoadingIndicator()),
    );
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final repo = context.read<AppState>().repo;
    repo.words(r.id).then((list) {
      navigator.pop();
      if (list.isEmpty) {
        messenger.showSnackBar(
          const SnackBar(content: Text('该碑帖暂无单字')),
        );
        return;
      }
      final w = list.first;
      if (!mounted) return;
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => VideoPlayerPage(
          rubbingId: r.id.toString(),
          wordsId: w.wid.toString(),
          word: w.word,
          repo: repo,
        ),
      ));
    }).catchError((_) {
      navigator.pop();
    });
  }
}
