// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/remote_api.dart';
import '../core/theme.dart';
import '../data/repository.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'rubbing_browse_page.dart';
import 'same_word_page.dart';
import 'video_player_page.dart';

/// 辅助线样式：田字格 / 米字格 / 九宫格
enum GuideStyle {
  none,
  tian, // 田字格（外框 + 十字）
  mi, // 米字格（外框 + 十字 + 双对角线）
  jiuGong, // 九宫格（外框 + 3x3 虚线）
}

/// 单字详情：大字图 + 老师示范卡片 + 功能栏 + 拼音/异体 + 同帖字条。
/// 「辅助线」为可配置面板（透明/颜色/样式），「黑白」显示云端抠图（hd_empty_pic）。
/// 「去原帖」返回整帖页并用红框高亮这个字。
class WordDetailPage extends StatefulWidget {
  const WordDetailPage({
    super.key,
    required this.word,
    required this.hdPic,
    required this.repo,
    this.rubbingId = '',
    this.wordsId = '',
    this.allWords = const <WordItem>[],
    this.emptyPic = '',
    this.rubbingTitle = '',
    this.onGoOriginal,
  });
  final String word;
  final String hdPic;
  final String emptyPic;
  final Repository repo;
  final String rubbingId;
  final String wordsId;

  /// 碑帖标题（去原帖时整帖页标题）
  final String rubbingTitle;
  final List<WordItem> allWords;

  /// 去原帖回调：由整帖页传入（返回并高亮该字）
  final void Function(int wordId)? onGoOriginal;

  @override
  State<WordDetailPage> createState() => _WordDetailPageState();
}

class _WordDetailPageState extends State<WordDetailPage> {
  late Future<DictResult> _detail;
  Future<VideoResult>? _videoFuture;
  Future<Teacher?>? _teacherFuture;

  late String _word;
  late String _hdPic;
  late String _emptyPic;
  late String _wordsId;
  int _currentIndex = 0;

  // 辅助线：面板 + 参数
  bool _guideOpen = false;
  // 辅助线默认关闭：开启后使用上次选的样式（默认米字）
  bool _guideOn = false;
  GuideStyle _guideStyle = GuideStyle.mi;
  Color _guideColor = AppTheme.seal;
  double _guideOpacity = 1.0;

  bool _blackWhite = false;

  /// Key of the current word tile, plus a controller for the horizontal strip.
  final GlobalKey _currentTileKey = GlobalKey();
  ScrollController? _stripController;

  @override
  void initState() {
    super.initState();
    _word = widget.word;
    _hdPic = widget.hdPic;
    _emptyPic = widget.emptyPic;
    _wordsId = widget.wordsId;
    if (_stripWords.isNotEmpty && widget.wordsId.isNotEmpty) {
      final idx = _stripWords.indexWhere(
        (w) => w.wid.toString() == widget.wordsId,
      );
      if (idx >= 0) _currentIndex = idx;
    }
    _loadWordData();
    _precacheNeighbors();
    _stripController = ScrollController();
    // Fallback: when the parent passed no word list, load it to locate this word.
    if (_stripWords.isEmpty && widget.rubbingId.isNotEmpty) {
      widget.repo
          .words(int.tryParse(widget.rubbingId) ?? 0)
          .then((list) {
            if (!mounted || list.isEmpty) return;
            _loadedWords = list;
            final idx = list.indexWhere((w) => w.wid.toString() == _wordsId);
            setState(() => _currentIndex = idx >= 0 ? idx : 0);
            _precacheNeighbors();
            _scrollCurrentIntoView();
          })
          .catchError((_) {});
    }
    // Center the current word on first entry, whether the list came from the
    // parent or the fallback loader. The post-frame callback waits for layout.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scrollCurrentIntoView(),
    );
  }

  /// 兜底加载的字列表（父级未传 allWords 时使用）
  List<WordItem> _loadedWords = const <WordItem>[];

  /// 字条/相关切换用的统一字列表：优先父级传入的，否则用兜底加载的
  List<WordItem> get _stripWords =>
      widget.allWords.isNotEmpty ? widget.allWords : _loadedWords;

  void _precacheNeighbors() {
    if (_stripWords.isEmpty) return;
    for (var i = _currentIndex - 2; i <= _currentIndex + 2; i++) {
      if (i < 0 || i >= _stripWords.length) continue;
      final pic = _stripWords[i].pic;
      if (pic.isEmpty) continue;
      precacheImage(NetworkImage(pic), context, onError: (_, _) {});
    }
  }

  void _selectWord(int index) {
    if (index == _currentIndex) return;
    final w = _stripWords[index];
    setState(() {
      _currentIndex = index;
      _word = w.word;
      _hdPic = w.hdPic;
      _emptyPic = w.emptyPic;
      _wordsId = w.wid.toString();
      _loadWordData();
    });
    _precacheNeighbors();
    _scrollCurrentIntoView();
  }

  @override
  void dispose() {
    _stripController?.dispose();
    super.dispose();
  }

  /// Center the current word in the horizontal strip, with retries until the
  /// ListView has attached its controller.
  void _scrollCurrentIntoView() => _scrollStrip(retries: 6);

  void _scrollStrip({int retries = 0}) {
    final c = _stripController;
    if (c == null || !c.hasClients) {
      if (retries > 0) {
        Future.delayed(const Duration(milliseconds: 120), () {
          if (mounted) {
            _scrollStrip(retries: retries - 1);
          }
        });
      }
      return;
    }
    const itemW = 80.0;
    const gap = 8.0;
    final viewport = c.position.viewportDimension;
    final target = (_currentIndex * (itemW + gap) + itemW / 2 - viewport / 2)
        .clamp(0.0, c.position.maxScrollExtent);
    c.jumpTo(target);
  }

  void _loadWordData() {
    _detail = widget.repo.wordDetail(_word);
    _videoFuture = _wordsId.isEmpty
        ? null
        : widget.repo.wordVideo(widget.rubbingId, _wordsId);
    _teacherFuture = _wordsId.isEmpty
        ? null
        : _videoFuture!.then((v) => widget.repo.teacherDetail(v.teacherId));
  }

  void _openVideo() {
    if (widget.rubbingId.isEmpty || _wordsId.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('该字暂时无法播放示范视频')));
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoPlayerPage(
          rubbingId: widget.rubbingId,
          wordsId: _wordsId,
          word: _word,
          repo: widget.repo,
        ),
      ),
    );
  }

  /// 去原帖：返回整帖页并用红框高亮该字。
  void _goOriginal() {
    final wid = int.tryParse(_wordsId) ?? 0;
    if (widget.onGoOriginal != null) {
      widget.onGoOriginal!(wid);
      Navigator.of(context).pop();
      return;
    }
    // 没有父级回调（从字典/搜字页进来的）：替换当前页为该字所属碑帖的整帖页并高亮
    final rid = int.tryParse(widget.rubbingId) ?? 0;
    if (rid > 0) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => RubbingBrowsePage(
            rubbingId: rid,
            title: widget.rubbingTitle.isEmpty ? '原帖' : widget.rubbingTitle,
            highlightWordId: wid,
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('该字暂无所属碑帖信息')));
    }
  }

  /// 是否已收藏该单字（按碑帖+字 id 唯一）
  bool get _isFav =>
      context.read<AppState>().isFavorite('word:${widget.rubbingId}:$_wordsId');

  void _toggleFav() {
    final state = context.read<AppState>();
    state.toggleFavorite('word:${widget.rubbingId}:$_wordsId');
    setState(() {});
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(_isFav ? '已收藏' : '已取消收藏')));
  }

  /// 下载当前单字大图（hd_pic）到本地文档目录。
  Future<void> _downloadWord() async {
    final url = _blackWhite && _emptyPic.isNotEmpty ? _emptyPic : _hdPic;
    if (url.isEmpty) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: AppLoadingIndicator()),
    );
    try {
      final resp = await http.get(Uri.parse(url));
      if (resp.statusCode != 200) throw Exception('HTTP ${resp.statusCode}');
      // 扩展名：从 URL 推断（默认 jpg）
      String ext = '.jpg';
      final path = url.split('?').first.toLowerCase();
      if (path.endsWith('.png')) {
        ext = '.png';
      } else if (path.endsWith('.webp')) {
        ext = '.webp';
      }
      final baseDir = await getApplicationDocumentsDirectory();
      final dir = Directory('${baseDir.path}/zsbt/words');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final safe = _word.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      final file = File('${dir.path}/$safe$ext');
      await file.writeAsBytes(resp.bodyBytes);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('已保存：${file.path}')));
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('下载失败：$e')));
    }
  }

  /// 查字典：三个选项（相同字 / 同部首字 / 同结构字）。
  void _showDictionaryMenu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.search, color: AppTheme.goldDark),
              title: Text('查相同字「$_word」'),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SameWordPage(
                      word: _word,
                      repo: widget.repo,
                      rubbingId: widget.rubbingId,
                      wordsId: _wordsId,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.format_list_bulleted,
                color: AppTheme.goldDark,
              ),
              title: const Text('同部首字'),
              onTap: () {
                Navigator.pop(context);
                _showRelatedChars('部首');
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.account_tree_outlined,
                color: AppTheme.goldDark,
              ),
              title: const Text('同结构字'),
              onTap: () {
                Navigator.pop(context);
                _showRelatedChars('结构');
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 同部首/同结构字：用字典搜字接口（wordName=部首/结构名），展示字图网格。
  void _showRelatedChars(String label) {
    // 当前字的部首/结构名：部首 = wordName 直接是部首字的场合；这里用
    // StaticData 分组先找到同组名，再用接口搜（部首名本身可作 wordName）。
    String query = _word;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: 420,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  '$label「$_word」的同$label字',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              Expanded(
                child: FutureBuilder<List<DictWord>>(
                  future: widget.repo.searchWord(query, chirographyId: 6),
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(child: AppLoadingIndicator());
                    }
                    final list = snap.data ?? const <DictWord>[];
                    if (list.isEmpty) {
                      return Center(
                        child: Text(
                          '暂无同$label的字',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.inkLight,
                          ),
                        ),
                      );
                    }
                    return GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            childAspectRatio: 0.8,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                          ),
                      itemCount: list.length,
                      itemBuilder: (context, i) {
                        final w = list[i];
                        return InkWell(
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => SameWordPage(
                                  word: w.word,
                                  repo: widget.repo,
                                  rubbingId: w.rubbingId.toString(),
                                ),
                              ),
                            );
                          },
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: RubbingImage(
                                    url: ApiClient.imageUrl(w.pic),
                                    radius: 6,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                w.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.ink,
                                ),
                              ),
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
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 当前显示图：黑白用云端抠图（hd_empty_pic）
    final imgUrl = _blackWhite && _emptyPic.isNotEmpty ? _emptyPic : _hdPic;

    return Scaffold(
      appBar: AppBar(
        title: Text(_word),
        actions: <Widget>[
          IconButton(
            icon: Icon(
              _isFav ? Icons.star : Icons.star_border,
              color: _isFav ? AppTheme.goldDark : null,
            ),
            tooltip: '收藏',
            onPressed: _toggleFav,
          ),
          IconButton(
            icon: const Icon(Icons.download_outlined),
            tooltip: '下载单字图',
            onPressed: _downloadWord,
          ),
        ],
      ),
      body: ListView(
        children: <Widget>[
          // Big character image: square, tap for fullscreen (no zoom here).
          LayoutBuilder(
            builder: (context, constraints) {
              final side = constraints.maxWidth;
              return SizedBox(
                width: side,
                height: side,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    if (imgUrl.isNotEmpty)
                      FadeInNetworkImage(
                        url: imgUrl,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Center(
                          child: Icon(
                            Icons.help_outline,
                            size: 60,
                            color: AppTheme.inkLight,
                          ),
                        ),
                      )
                    else
                      const Center(
                        child: Icon(
                          Icons.help_outline,
                          size: 60,
                          color: AppTheme.inkLight,
                        ),
                      ),
                    if (_guideOn && _guideStyle != GuideStyle.none)
                      CustomPaint(
                        painter: _GuidePainter(
                          style: _guideStyle,
                          color: _guideColor.withValues(alpha: _guideOpacity),
                        ),
                      ),
                    // Tap layer: open fullscreen.
                    Positioned.fill(
                      child: GestureDetector(
                        onTap: _openFullScreen,
                        behavior: HitTestBehavior.translucent,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          // Current word: ordinal, character and pinyin (as in the official app).
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Row(
              children: <Widget>[
                Text(
                  '共：${_stripWords.length}个字',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.inkLight,
                  ),
                ),
                const Spacer(),
                Text(
                  _currentIndex > 0 ? '第 ${_currentIndex + 1} 字' : '',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.inkLight,
                  ),
                ),
              ],
            ),
          ),
          // 老师 + 播放
          _teacherCard(),
          // 功能栏
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: <Widget>[
                _funcBtn(Icons.undo, '去原帖', _goOriginal),
                _funcBtn(
                  Icons.grid_on,
                  '辅助线',
                  () => setState(() {
                    _guideOpen = true;
                    // First open: show the default style immediately.
                    if (!_guideOn && _guideStyle != GuideStyle.none) {
                      _guideOn = true;
                    }
                  }),
                ),
                if (_emptyPic.isNotEmpty)
                  _funcBtn(
                    Icons.contrast,
                    '黑白',
                    () => setState(() => _blackWhite = !_blackWhite),
                  ),
                _funcBtn(Icons.search, '查字典', _showDictionaryMenu),
              ],
            ),
          ),
          // 辅助线面板
          if (_guideOpen) _guidePanel(),
          const SizedBox(height: 12),
          // 拼音/异体
          FutureBuilder<DictResult>(
            future: _detail,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                  child: AppLoadingIndicator(),
                );
              }
              if (snap.hasError) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.cloud_off,
                        size: 18,
                        color: AppTheme.inkLight,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          '释义需要网络，当前无法获取',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.inkLight,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() => _loadWordData()),
                        child: const Text('重试', style: TextStyle(fontSize: 13)),
                      ),
                    ],
                  ),
                );
              }
              final data = snap.data!;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFEAE1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _word,
                        style: const TextStyle(
                          fontSize: 24,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          if (data.pinyin.isNotEmpty)
                            Text(
                              '拼音：${data.pinyin}',
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppTheme.ink,
                              ),
                            ),
                          if (data.variant.isNotEmpty)
                            Text(
                              '异体：${data.variant}',
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppTheme.ink,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          if (_stripWords.isNotEmpty) ...<Widget>[
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(
                '同帖单字',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
              ),
            ),
            _wordStrip(),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  /// 辅助线面板：透明滑块 / 颜色 / 样式
  Widget _guidePanel() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Text(
                '透明',
                style: TextStyle(fontSize: 13, color: AppTheme.ink),
              ),
              Expanded(
                child: Slider(
                  value: _guideOpacity,
                  min: 0.1,
                  max: 1.0,
                  onChanged: (v) => setState(() => _guideOpacity = v),
                ),
              ),
              Text(
                '${(_guideOpacity * 100).round()}',
                style: const TextStyle(fontSize: 12, color: AppTheme.inkLight),
              ),
              Switch(
                value: _guideOn,
                onChanged: (v) => setState(() => _guideOn = v),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => setState(() => _guideOpen = false),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              const Text(
                '颜色',
                style: TextStyle(fontSize: 13, color: AppTheme.ink),
              ),
              const SizedBox(width: 12),
              ...<Color>[
                Colors.black,
                AppTheme.seal,
                Colors.blue,
                Colors.green,
              ].map((c) {
                final active = c == _guideColor;
                return GestureDetector(
                  onTap: () => setState(() => _guideColor = c),
                  child: Container(
                    margin: const EdgeInsets.only(right: 10),
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: active ? AppTheme.seal : Colors.transparent,
                        width: active ? 2 : 0,
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 8),
          const Text('样式', style: TextStyle(fontSize: 13, color: AppTheme.ink)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: GuideStyle.values.map((s) {
              final active = s == _guideStyle;
              return GestureDetector(
                onTap: () => setState(() {
                  _guideStyle = s;
                  _guideOn = s != GuideStyle.none;
                }),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: active ? AppTheme.seal : Colors.grey.shade300,
                      width: active ? 2 : 1,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: CustomPaint(
                    painter: _GuidePainter(
                      style: s,
                      color: active ? AppTheme.seal : Colors.grey.shade400,
                      preview: true,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _teacherCard() {
    // 先看视频结果：无视频/加载失败时整卡显示「暂无示范视频」
    return Padding(
      padding: const EdgeInsets.all(12),
      child: FutureBuilder<VideoResult>(
        future: _videoFuture,
        builder: (context, vSnap) {
          // 加载中
          if (_videoFuture != null &&
              vSnap.connectionState == ConnectionState.waiting) {
            return _teacherCardShell(
              child: const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            );
          }
          // 无视频（接口返回空 url）或请求失败 → 显示「暂无示范视频」
          final hasVideo = vSnap.hasData && vSnap.data!.available;
          if (!hasVideo) {
            return _teacherCardShell(
              child: const Text(
                '暂无示范视频',
                style: TextStyle(fontSize: 14, color: AppTheme.inkLight),
              ),
            );
          }
          // 有视频：显示老师信息 + 播放
          final v = vSnap.data!;
          return FutureBuilder<Teacher?>(
            future: _teacherFuture,
            builder: (context, tSnap) {
              final teacher = tSnap.data;
              final name = teacher?.name.isNotEmpty == true
                  ? teacher!.name
                  : (v.teacher.isEmpty ? '示范老师' : v.teacher);
              final avatar = teacher?.avatar ?? '';
              return _teacherCardShell(
                child: Row(
                  children: <Widget>[
                    ClipOval(
                      child: avatar.isNotEmpty
                          ? Image.network(
                              avatar,
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => _avatarPlaceholder(),
                            )
                          : _avatarPlaceholder(),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        name,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: _openVideo,
                      icon: const Icon(Icons.play_arrow, size: 18),
                      label: const Text('播放'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1E2A38),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  /// 老师卡片外框（统一样式）
  Widget _teacherCardShell({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      alignment: Alignment.centerLeft,
      child: child,
    );
  }

  Widget _avatarPlaceholder() => Container(
    width: 44,
    height: 44,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: Color(0xFFEFEAE1),
    ),
    child: const Icon(Icons.person, color: AppTheme.goldDark),
  );

  /// Horizontal word strip: the current word is highlighted and auto-centered.
  Widget _wordStrip() {
    return SizedBox(
      height: 96,
      child: ListView.separated(
        controller: _stripController,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _stripWords.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final w = _stripWords[i];
          final active = i == _currentIndex;
          return GestureDetector(
            key: active ? _currentTileKey : null,
            onTap: () => _selectWord(i),
            child: Container(
              width: 80,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: active ? AppTheme.seal : Colors.grey.shade200,
                  width: active ? 2 : 1,
                ),
                color: const Color(0xFFF0E6D2),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: RubbingImage(url: w.pic, radius: 5),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Fullscreen view of the current word image, with guide lines applied.
  void _openFullScreen() {
    final url = _currentImageUrl;
    if (url.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text(_word),
            actions: <Widget>[
              IconButton(
                icon: const Icon(Icons.download_outlined),
                tooltip: '下载单字图',
                onPressed: _downloadWord,
              ),
            ],
          ),
          body: Center(
            child: InteractiveViewer(
              minScale: 1.0,
              maxScale: 6.0,
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  Image.network(
                    url,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.broken_image,
                      size: 64,
                      color: Colors.white54,
                    ),
                  ),
                  if (_guideOn && _guideStyle != GuideStyle.none)
                    AspectRatio(
                      aspectRatio: 1,
                      child: CustomPaint(
                        painter: _GuidePainter(
                          style: _guideStyle,
                          color: _guideColor.withValues(alpha: _guideOpacity),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String get _currentImageUrl =>
      _blackWhite && _emptyPic.isNotEmpty ? _emptyPic : _hdPic;

  Widget _funcBtn(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF1E2A38),
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: AppTheme.ink),
          ),
        ],
      ),
    );
  }
}

/// 辅助线绘制（与官方一致的几种格）。
class _GuidePainter extends CustomPainter {
  _GuidePainter({
    required this.style,
    required this.color,
    this.preview = false,
  });
  final GuideStyle style;
  final Color color;
  final bool preview;

  @override
  void paint(Canvas canvas, Size size) {
    if (style == GuideStyle.none) return;
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = preview ? 1.0 : 1.2;

    void dashLine(Offset a, Offset b) {
      const dash = 5.0, gap = 4.0;
      final dist = (b - a).distance;
      if (dist <= 0) return;
      final dir = (b - a) / dist;
      var t = 0.0;
      while (t < dist) {
        final e = (t + dash).clamp(0.0, dist);
        canvas.drawLine(a + dir * t, a + dir * e, paint);
        t += dash + gap;
      }
    }

    void cross() {
      dashLine(Offset(w / 2, 0), Offset(w / 2, h));
      dashLine(Offset(0, h / 2), Offset(w, h / 2));
    }

    void diagonals() {
      dashLine(Offset(0, 0), Offset(w, h));
      dashLine(Offset(w, 0), Offset(0, h));
    }

    void nineGrid() {
      for (var i = 1; i < 3; i++) {
        dashLine(Offset(w * i / 3, 0), Offset(w * i / 3, h));
        dashLine(Offset(0, h * i / 3), Offset(w, h * i / 3));
      }
    }

    // 外框（实线）
    canvas.drawRect(Rect.fromLTWH(0.5, 0.5, w - 1, h - 1), paint);

    switch (style) {
      case GuideStyle.none:
        break;
      case GuideStyle.tian:
        cross();
        break;
      case GuideStyle.mi:
        cross();
        diagonals();
        break;
      case GuideStyle.jiuGong:
        nineGrid();
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _GuidePainter oldDelegate) =>
      oldDelegate.style != style || oldDelegate.color != color;
}
