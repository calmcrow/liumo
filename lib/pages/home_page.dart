// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/remote_api.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'all_videos_page.dart';
import 'dictionary_page.dart';
import 'rubbing_browse_page.dart';
import 'rubbing_search_page.dart';
import 'teacher_videos_page.dart';
import 'word_detail_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<List<Rubbing>> _featured;
  late Future<List<TeacherVideo>> _videos;
  late Future<List<Teacher>> _teachers;
  final TextEditingController _search = TextEditingController();
  String _searchMode = 'stele'; // stele=搜碑帖 (default), dict=查字

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    _searchMode = state.store.searchMode();
    _featured = state.repo.featured(page: 1, limit: 20);
    _videos = state.repo.homeVideos(page: 1, limit: 20);
    _teachers = state.repo.homeTeachers().catchError((_) => <Teacher>[]);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _doSearch() {
    final q = _search.text.trim();
    if (q.isEmpty) return;
    if (_searchMode == 'stele') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RubbingSearchPage(initialQuery: q),
        ),
      );
    } else {
      final repo = context.read<AppState>().repo;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DictionaryPage(initialQuery: q, repo: repo),
        ),
      );
    }
  }

  void _goStele() => context.read<AppState>().tab = 2;

  void _showVideoHint() => _showTeacherVideos();

  /// Open the 大字页面 of the demonstrated rubbing; the video plays from there.
  Future<void> _playVideo(TeacherVideo v) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: AppLoadingIndicator()),
    );
    try {
      final repo = context.read<AppState>().repo;
      final words = await repo
          .words(v.rubbingId)
          .catchError((_) => <WordItem>[]);
      if (!mounted) return;
      Navigator.of(context).pop();
      if (words.isEmpty) {
        _showHint('该碑帖暂无示范单字');
        return;
      }
      final w = words.first;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => WordDetailPage(
            word: w.word,
            hdPic: w.hdPic,
            emptyPic: w.emptyPic,
            repo: repo,
            rubbingId: v.rubbingId.toString(),
            wordsId: w.wid.toString(),
            allWords: words,
            rubbingTitle: v.name,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      Navigator.of(context).pop();
      _showHint('加载失败');
    }
  }

  void _showHint(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// 「示范视频」更多：打开全部示范视频列表。
  void _showTeacherVideos() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => AllVideosPage(videos: _videos)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        final repo = context.read<AppState>().repo;
        // RefreshIndicator stays active until all three requests have completed.
        final requests = <Future<Object?>>[
          repo.featured(page: 1, limit: 20),
          repo.homeVideos(page: 1, limit: 20),
          repo.homeTeachers(),
        ];
        setState(() {
          _featured = requests[0] as Future<List<Rubbing>>;
          _videos = requests[1] as Future<List<TeacherVideo>>;
          _teachers = requests[2] as Future<List<Teacher>>;
        });
        final messenger = ScaffoldMessenger.of(context);
        await Future.wait(requests);
        if (mounted) {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('首页内容已刷新'),
              duration: Duration(seconds: 1),
            ),
          );
        }
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: <Widget>[
          _searchBar(),
          const SizedBox(height: 10),
          const SectionTitle(title: '我的碑帖'),
          _myStele(),
          const SectionTitle(title: '我的单字收藏'),
          _myWords(),
          const SectionTitle(title: '最近浏览'),
          _browseHistoryRow(),
          SectionTitle(title: '热门碑帖', onMore: _goStele),
          _featuredRow(),
          SectionTitle(title: '示范视频', onMore: _showVideoHint),
          _videoRow(),
          const SectionTitle(title: '入驻名师'),
          _teacherRow(),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _searchBar() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
    child: Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: <Widget>[
          PopupMenuButton<String>(
            padding: EdgeInsets.zero,
            onSelected: (value) {
              setState(() => _searchMode = value);
              context.read<AppState>().store.saveSearchMode(value);
            },
            itemBuilder: (_) => const <PopupMenuEntry<String>>[
              PopupMenuItem<String>(value: 'dict', child: Text('字典')),
              PopupMenuItem<String>(value: 'stele', child: Text('碑帖')),
            ],
            child: Padding(
              padding: const EdgeInsets.only(left: 20, right: 6),
              child: Text(
                '${_searchMode == 'dict' ? '字典' : '碑帖'} ⌄',
                style: const TextStyle(color: AppTheme.goldDark, fontSize: 13),
              ),
            ),
          ),
          const VerticalDivider(width: 20, indent: 10, endIndent: 10),
          Expanded(
            child: TextField(
              controller: _search,
              decoration: InputDecoration(
                hintText: _searchMode == 'dict' ? '请输入想要查询的汉字' : '搜索帖名、书法家',
                border: InputBorder.none,
                isDense: true,
              ),
              onSubmitted: (_) => _doSearch(),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.search, color: AppTheme.goldDark),
            onPressed: _doSearch,
          ),
        ],
      ),
    ),
  );

  Widget _myWords() {
    final state = context.watch<AppState>();
    final wordIds = state.favorites
        .where((id) => id.startsWith('word:'))
        .toList();
    if (wordIds.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(
          '还没有收藏的单字，在单字页点☆收藏',
          style: TextStyle(fontSize: 13, color: AppTheme.inkLight),
        ),
      );
    }
    // 展示为文字方块（也可从缓存取字图，这里用文字节省请求）
    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: wordIds.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final parts = wordIds[i].split(':');
          final rid = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
          final wid = int.tryParse(parts.length > 2 ? parts[2] : '') ?? 0;
          return InkWell(
            onTap: () => _openFavWord(rid, wid),
            child: Container(
              width: 72,
              decoration: BoxDecoration(
                color: const Color(0xFFF0E6D2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade200),
              ),
              alignment: Alignment.center,
              child: FutureBuilder<WordItem?>(
                future: _wordOf(rid, wid),
                builder: (context, snap) {
                  final w = snap.data;
                  if (w == null) {
                    return const Icon(
                      Icons.help_outline,
                      size: 28,
                      color: AppTheme.inkLight,
                    );
                  }
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      RubbingImage(
                        url: w.pic,
                        width: 48,
                        height: 48,
                        radius: 6,
                      ),
                      Text(
                        w.word,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.ink,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  Future<WordItem?> _wordOf(int rid, int wid) async {
    try {
      final list = await context.read<AppState>().repo.words(rid);
      for (final w in list) {
        if (w.wid == wid) return w;
      }
    } catch (_) {}
    return null;
  }

  Future<void> _openFavWord(int rid, int wid) async {
    final list = await context.read<AppState>().repo.words(rid);
    WordItem? item;
    for (final w in list) {
      if (w.wid == wid) {
        item = w;
        break;
      }
    }
    if (item == null || !mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WordDetailPage(
          word: item!.word,
          hdPic: item.hdPic,
          emptyPic: item.emptyPic,
          repo: context.read<AppState>().repo,
          rubbingId: rid.toString(),
          wordsId: wid.toString(),
          allWords: list,
        ),
      ),
    );
  }

  /// 我的碑帖：展示本地收藏的碑帖（收藏时记录标题+封面，离线可显示）。
  Widget _myStele() {
    final state = context.watch<AppState>();
    final favIds = state.favorites
        .where((id) => id.startsWith('rubbing:'))
        .toList();
    final infos = state.store.favoriteRubbings();
    // 按收藏顺序展示
    final items = favIds
        .map(
          (id) => MapEntry(
            id.replaceFirst('rubbing:', ''),
            infos[id.replaceFirst('rubbing:', '')],
          ),
        )
        .where((e) => e.value != null)
        .toList();
    if (items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(
          '还没有收藏的碑帖，在碑帖详情页点☆收藏',
          style: TextStyle(fontSize: 13, color: AppTheme.inkLight),
        ),
      );
    }
    return SizedBox(
      height: 205,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final id = int.tryParse(items[i].key) ?? 0;
          final info = items[i].value!;
          final title = (info['title'] ?? '').toString();
          return SizedBox(
            width: 140,
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      RubbingBrowsePage(rubbingId: id, title: title),
                ),
              ),
              child: FutureBuilder<String>(
                future: state.repo.coverById(id),
                builder: (context, snap) {
                  final pic = snap.data ?? '';
                  // 与「热门碑帖」卡片样式统一：图片铺满 + 底部渐变黑条标题
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        RubbingImage(url: ApiClient.imageUrl(pic), radius: 10),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: <Color>[
                                  Colors.transparent,
                                  Colors.black54,
                                ],
                              ),
                            ),
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  /// Recently browsed rubbings (from local history). Same card style as the
  /// featured row; empty state collapses silently.
  Widget _browseHistoryRow() {
    final history = context.watch<AppState>().store.browseHistory();
    if (history.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(
          '还没有浏览记录',
          style: TextStyle(fontSize: 13, color: AppTheme.inkLight),
        ),
      );
    }
    return SizedBox(
      height: 205,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: history.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final item = history[i];
          final id = int.tryParse('${item['id']}') ?? 0;
          final title = (item['title'] ?? '').toString();
          final pic = (item['pic'] ?? '').toString();
          return SizedBox(
            width: 140,
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      RubbingBrowsePage(rubbingId: id, title: title),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    RubbingImage(url: ApiClient.imageUrl(pic), radius: 10),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: <Color>[Colors.transparent, Colors.black54],
                          ),
                        ),
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _featuredRow() => AsyncView<List<Rubbing>>(
    future: _featured,
    builder: (list) => SizedBox(
      height: 205,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final r = list[i];
          return SizedBox(
            width: 140,
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      RubbingBrowsePage(rubbingId: r.id, title: r.title),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    FutureBuilder<String>(
                      future: context.read<AppState>().repo.coverById(r.id),
                      initialData: r.pic,
                      builder: (context, snap) => RubbingImage(
                        url: ApiClient.imageUrl(snap.data ?? r.pic),
                        radius: 10,
                      ),
                    ),
                    // 底部渐变 + 标题
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: <Color>[Colors.transparent, Colors.black54],
                          ),
                        ),
                        child: Text(
                          r.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _videoRow() => AsyncView<List<TeacherVideo>>(
    future: _videos,
    builder: (list) => SizedBox(
      height: 205,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final v = list[i];
          return SizedBox(
            width: 210,
            child: InkWell(
              // A demonstration video plays directly; the teacher row is
              // the entry that opens the teacher's video list.
              onTap: () => _playVideo(v),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                // 封面图本身已印着碑帖标题和讲师信息，只加播放按钮，不再重复文字
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    RubbingImage(url: ApiClient.imageUrl(v.pic), radius: 10),
                    const Icon(
                      Icons.play_circle_fill,
                      color: Colors.white70,
                      size: 48,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _teacherRow() => AsyncView<List<Teacher>>(
    future: _teachers,
    builder: (list) => SizedBox(
      height: 170,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final t = list[i];
          return SizedBox(
            width: 120,
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TeacherVideosPage(
                    teacherId: t.id,
                    teacherName: t.name,
                    teacherTitle: t.title,
                    avatar: t.avatar,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: (t.avatar.isNotEmpty)
                        ? RubbingImage(
                            url: ApiClient.imageUrl(t.avatar),
                            width: 120,
                            height: 110,
                            radius: 8,
                          )
                        : Container(
                            width: 120,
                            height: 110,
                            color: const Color(0xFFEFEAE1),
                            alignment: Alignment.center,
                            child: Text(
                              t.name.isNotEmpty ? t.name.substring(0, 1) : '师',
                              style: const TextStyle(
                                fontSize: 40,
                                color: AppTheme.goldDark,
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.ink,
                    ),
                  ),
                  Text(
                    t.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppTheme.inkLight,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}
