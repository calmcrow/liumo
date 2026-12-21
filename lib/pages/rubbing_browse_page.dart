// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import '../data/repository.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'single_list_page.dart';
import 'word_detail_page.dart';

/// 整帖浏览：整帖多页图连成一条横向长卷（左右滑动连续观看，划到哪加载到哪）。
/// 古帖从右往左读：第 1 页在最右边，向左依次翻到最后一页。
/// 底部功能栏：整帖 / 单字 / 释文（开关，显示字旁印刷体对照）/ 目录（缩略图）。
/// 数据来自 aenterRubbings（页图）+ agetWordCoords（字坐标），均匿名可用（uid=1）。
class RubbingBrowsePage extends StatefulWidget {
  const RubbingBrowsePage({
    super.key,
    required this.rubbingId,
    required this.title,
    this.initialView = 0,
    this.highlightWordId = 0,
  });
  final int rubbingId;
  final String title;

  /// 0=整帖长卷, 1=单字网格
  final int initialView;

  /// 打开后要高亮的字 id（去原帖用）
  final int highlightWordId;

  @override
  State<RubbingBrowsePage> createState() => _RubbingBrowsePageState();
}

class _RubbingBrowsePageState extends State<RubbingBrowsePage> {
  late final Repository _repo;
  late final Future<List<RubbingPageImage>> _pagesFuture;

  final TransformationController _tc = TransformationController();

  /// 当前缩放（用于放大时切换高清图）
  final ValueNotifier<double> _scale = ValueNotifier<double>(1.0);
  final int _currentPage = 0;

  // 整帖视图尺寸与内容宽度
  double _viewHeight = 0;
  double _viewWidth = 0;
  double _contentWidth = 0;
  bool _viewInited = false;
  // 可视范围（content 坐标，px）；用于懒渲染附近页
  // 整帖页的位置缓存（上次看到哪）
  double _savedOffsetX = 0;
  double _savedScale = 1.0;

  // 去原帖高亮：字 id + 显示到何时
  int? _highlightWordId;
  Timer? _highlightTimer;

  List<WordItem> _all = const <WordItem>[];
  List<RubbingPageImage> _pages = const <RubbingPageImage>[];
  List<RubbingPageImage> _orderedPages = const <RubbingPageImage>[];
  int _lastFirst = -1;
  int _lastLast = -1;

  /// Bumped to rebuild only the page strip, never the InteractiveViewer.
  final ValueNotifier<int> _stripVersion = ValueNotifier<int>(0);

  /// 每页字坐标（pageId → words）
  Map<int, List<WordCoord>> _coords = const <int, List<WordCoord>>{};
  Map<int, PageCoordBounds> _coordBounds = const <int, PageCoordBounds>{};

  /// 释文开关：开=显示字旁印刷体对照，关=纯净字图
  bool _showAnnotations = true;

  int _view = 0; // 0=整帖长卷, 1=单字网格

  // 单字视图：搜索/查词/排序
  final TextEditingController _wordSearch = TextEditingController();
  String _wordQuery = '';

  /// Sort mode of the word grid: original order, strokes (unsupported) or pinyin.
  String _wordSort = 'original';
  Map<String, String> _pinyin = const <String, String>{};

  /// 整帖数据(含页图)是否已全部加载好；未好时只显示中间一个加载卡片。
  bool _ready = false;

  /// 待执行的高亮字（等页图与字坐标都就绪后触发一次）
  bool _pendingHighlight = false;

  // 查词面板真实数据（从接口加载）
  List<String> _radicals = const <String>[];
  List<String> _structures = const <String>[];

  @override
  void initState() {
    super.initState();
    _view = widget.initialView.clamp(0, 1);
    _repo = context.read<AppState>().repo;
    // Precache the first page; the provider is captured up front so no
    // BuildContext crosses the async gap.
    _pagesFuture = _repo.rubbingPages(widget.rubbingId).then((pages) async {
      _pages = pages;
      if (pages.isNotEmpty && pages.first.pic.isNotEmpty) {
        // precacheImage's context param is unused at runtime; pass the
        // captured State's context captured before the async gap.
        if (!mounted) return pages;
        await precacheImage(
          Image.network(pages.first.pic).image,
          context,
          onError: (_, _) {},
        );
      }
      if (mounted) {
        setState(() => _ready = true);
        _tryApplyPendingHighlight();
      }
      // Remaining pages are loaded lazily as the viewer scrolls.
      return pages;
    });
    // Record a browse-history entry (home page shows recent rubbings).
    _repo
        .rubbingMeta(widget.rubbingId)
        .then((meta) {
          if (!mounted) return;
          context
              .read<AppState>()
              .store
              .addBrowseHistory(widget.rubbingId, meta.title, meta.pic)
              .then((_) {
                if (mounted) setState(() {});
              });
        })
        .catchError((_) {});
    _repo
        .words(widget.rubbingId)
        .then((list) {
          if (mounted) setState(() => _all = list);
        })
        .catchError((_) {});
    // 字坐标：用于释文开关叠加
    _repo
        .wordCoords(widget.rubbingId)
        .then((pages) {
          if (!mounted) return;
          setState(() {
            _coords = <int, List<WordCoord>>{
              for (final p in pages) p.pageId: p.words,
            };
            _coordBounds = _buildCoordBounds(pages);
          });
          _tryApplyPendingHighlight();
        })
        .catchError((_) {});
    // 限制图片缓存条目数，防止单次会话 fd/内存累积导致崩溃
    PaintingBinding.instance.imageCache.maximumSizeBytes = 200 << 20; // 200MB
    PaintingBinding.instance.imageCache.maximumSize = 100;
    _restoreViewState();
    _pendingHighlight = widget.highlightWordId > 0;
    _repo
        .radicalNames()
        .then((v) {
          if (mounted) setState(() => _radicals = v);
        })
        .catchError((_) {});
    _repo
        .structureNames()
        .then((v) {
          if (mounted) setState(() => _structures = v);
        })
        .catchError((_) {});
  }

  /// Build per-page coordinate bounds using the midpoint between neighbouring
  /// pages' glyph extents. Pages are stored right-to-left (sort ascending).
  Map<int, PageCoordBounds> _buildCoordBounds(List<PageWords> pages) {
    final out = <int, PageCoordBounds>{};
    for (var i = 0; i < pages.length; i++) {
      final words = pages[i].words;
      if (words.isEmpty) continue;
      var minX = double.infinity;
      var maxX = 0.0;
      for (final w in words) {
        minX = math.min(minX, w.x1);
        maxX = math.max(maxX, w.x2);
      }
      // Right boundary: midpoint between this page's max and the previous page's min.
      double? right = maxX;
      if (i > 0 && pages[i - 1].words.isNotEmpty) {
        var prevMin = double.infinity;
        for (final w in pages[i - 1].words) {
          prevMin = math.min(prevMin, w.x1);
        }
        right = (maxX + prevMin) / 2;
      }
      // Left boundary: midpoint between this page's min and the next page's max.
      double? left = minX;
      if (i < pages.length - 1 && pages[i + 1].words.isNotEmpty) {
        var nextMax = 0.0;
        for (final w in pages[i + 1].words) {
          nextMax = math.max(nextMax, w.x2);
        }
        left = (minX + nextMax) / 2;
      }
      out[pages[i].pageId] = PageCoordBounds.fromWords(
        words,
        leftBoundary: left,
        rightBoundary: right,
      );
    }
    return out;
  }

  /// 页图与字坐标就绪后，若有待高亮字则触发一次。
  void _tryApplyPendingHighlight() {
    if (!_pendingHighlight || !_ready || _coords.isEmpty) return;
    final id = widget.highlightWordId;
    if (id <= 0) return;
    _pendingHighlight = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _highlightWord(id);
    });
  }

  /// 恢复上次浏览位置与缩放。
  void _restoreViewState() {
    final st = context.read<AppState>().store.viewState(widget.rubbingId);
    if (st != null) {
      _savedOffsetX = (st['offset'] as num?)?.toDouble() ?? 0;
      _savedScale = (st['scale'] as num?)?.toDouble() ?? 1.0;
      _scale.value = _savedScale;
    }
  }

  /// 保存当前平移与缩放。offset 存的是 content 坐标下的左偏移（= -tx / scale）。
  void _saveViewState() {
    final m = _tc.value;
    final scale = m.getMaxScaleOnAxis();
    final tx = m.getTranslation().x;
    // content 坐标下的可视左边缘 = -tx / scale
    final leftContent = scale == 0 ? 0.0 : -tx / scale;
    context.read<AppState>().store.saveViewState(
      widget.rubbingId,
      leftContent,
      scale,
    );
  }

  /// Compute which pages are near the current viewport. ordered = left-to-right
  /// (sort descending). Returns inclusive indexes in the ordered list.
  (int, int) _visiblePageRange(List<RubbingPageImage> ordered) {
    if (ordered.isEmpty) return (0, -1);
    if (_viewWidth <= 0 || _contentWidth <= 0) return (0, ordered.length - 1);
    final m = _tc.value;
    final scale = m.getMaxScaleOnAxis().clamp(1.0, 4.0);
    final leftContent = scale == 0 ? 0.0 : -m.getTranslation().x / scale;
    // Decide from the content-space width of each page.
    final heights = _viewHeight <= 0 ? 1.0 : _viewHeight;
    var acc = 0.0;
    var first = ordered.length - 1;
    var last = 0;
    for (var i = 0; i < ordered.length; i++) {
      final pw =
          heights *
          (ordered[i].high == 0 ? 1.0 : ordered[i].wide / ordered[i].high);
      final pageLeft = acc;
      final pageRight = acc + pw;
      // Current viewport in content coords: [leftContent, leftContent + viewWidth/scale]
      final vLeft = leftContent - pw * 1.5; // two pages of preload on each side
      final vRight = leftContent + _viewWidth / scale + pw * 1.5;
      if (pageRight >= vLeft && pageLeft <= vRight) {
        if (i < first) first = i;
        if (i > last) last = i;
      }
      acc += pw;
    }
    if (first > last) return (0, 0);
    return (first, last);
  }

  /// 初始化（或恢复）整帖视图变换：默认显示最右（页 1），或恢复上次的位置。
  void _initViewTransform() {
    if (_viewInited || !mounted) return;
    if (_contentWidth <= 0 || _viewWidth <= 0) return;
    _viewInited = true;
    final scale = _savedScale.clamp(1.0, 4.0);
    double leftContent = _savedOffsetX;
    if (leftContent <= 0 && scale <= 1.001) {
      // 默认：显示最右侧（页 1）
      leftContent = (_contentWidth - _viewWidth).clamp(0.0, double.infinity);
    }
    final tx = -(leftContent * scale);
    _tc.value = Matrix4.identity()
      ..translateByDouble(tx, 0.0, 0.0, 1.0)
      ..scaleByDouble(scale, scale, scale, 1.0);
    // The transform changed the visible window; rebuild the lazy page slots.
    _stripVersion.value++;
  }

  /// Calculate word position in content coordinates using its page's local mapper.
  (double, double)? _wordContentX(int wordId) {
    final found = _findPageAndWord(wordId);
    if (found == null) return null;
    final (i, w) = found;
    final p = _pages[i];
    final rect = _wordRect(p, w, _viewHeight);
    if (rect == null) return null;
    var left = 0.0;
    for (var j = i + 1; j < _pages.length; j++) {
      final page = _pages[j];
      left += _viewHeight * (page.high == 0 ? 1.0 : page.wide / page.high);
    }
    return (left + rect.left, rect.width);
  }

  /// Map word coordinates into a page using per-page inferred coordinate bounds.
  Rect? _wordRect(RubbingPageImage page, WordCoord w, double height) {
    final bounds = _coordBounds[page.id];
    if (bounds == null || page.high <= 0) return null;
    final pageWidth = height * page.wide / page.high;
    final span = math.max(bounds.maxX - bounds.minX, 1.0);
    final left = (w.x1 - bounds.minX) / span * pageWidth;
    final right = (w.x2 - bounds.minX) / span * pageWidth;
    return Rect.fromLTRB(
      left,
      w.y1 / bounds.maxY * height,
      right,
      w.y2 / bounds.maxY * height,
    );
  }

  /// 去原帖后让该字进入可视范围（已可见则不动；否则调整变换包含它）。
  void _ensureWordVisible(int wordId) {
    if (_viewHeight <= 0) return;
    final found = _wordContentX(wordId);
    if (found == null) return;
    final (cx, cw) = found;
    final m = _tc.value;
    final scale = m.getMaxScaleOnAxis().clamp(1.0, 4.0);
    final tx = m.getTranslation().x;
    const margin = 24.0;
    final screenLeft = cx * scale + tx;
    final screenRight = (cx + cw) * scale + tx;
    if (screenLeft >= margin && screenRight <= _viewWidth - margin) {
      return; // 已可见
    }
    // 把该字放到可视区中间
    final center = (cx + cw / 2) * scale;
    var newTx = _viewWidth / 2 - center;
    final minTx = _viewWidth - _contentWidth * scale;
    if (newTx > 0) newTx = 0;
    if (newTx < minTx) newTx = minTx;
    _tc.value = Matrix4.identity()
      ..translateByDouble(newTx, m.getTranslation().y, 0.0, 1.0)
      ..scaleByDouble(scale, scale, scale, 1.0);
    _saveViewState();
  }

  /// 去原帖：高亮这个字几秒，并确保它出现在可视范围里。
  void _highlightWord(int wordId) {
    final found = _findPageAndWord(wordId);
    if (found == null) return;
    setState(() => _highlightWordId = wordId);
    _highlightTimer?.cancel();
    _highlightTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _highlightWordId = null);
    });
    // 若该字不在当前可视范围内，平移到包含它
    _ensureWordVisible(wordId);
    _stripVersion.value++;
  }

  (int, WordCoord)? _findPageAndWord(int wordId) {
    for (var i = 0; i < _pages.length; i++) {
      final words = _coords[_pages[i].id] ?? const <WordCoord>[];
      for (final w in words) {
        if (w.id == wordId) return (i, w);
      }
    }
    return null;
  }

  @override
  void dispose() {
    _stripVersion.dispose();
    _highlightTimer?.cancel();
    _wordSearch.dispose();
    _scale.dispose();
    _tc.dispose();
    super.dispose();
  }

  /// 把指定页滚动/平移到可视区（InteractiveViewer 变换）。
  void _centerPage(int pageIdx) {
    if (_viewHeight <= 0 || _viewWidth <= 0) return;
    // 内容里页顺序是 sort 降序：content 索引 = pages.length-1 - pageIdx（pageIdx 是 pData 索引，sort = pageIdx+1）
    var left = 0.0;
    for (var j = pageIdx + 1; j < _pages.length; j++) {
      final p = _pages[j];
      left += _viewHeight * (p.high == 0 ? 1.0 : p.wide / p.high);
    }
    final p = _pages[pageIdx];
    final pageW = _viewHeight * (p.high == 0 ? 1.0 : p.wide / p.high);
    final m = _tc.value;
    final scale = m.getMaxScaleOnAxis().clamp(1.0, 4.0);
    // 让该页居中
    var tx = _viewWidth / 2 - (left + pageW / 2) * scale;
    final minTx = _viewWidth - _contentWidth * scale;
    if (tx > 0) tx = 0;
    if (tx < minTx) tx = minTx;
    _tc.value = Matrix4.identity()
      ..translateByDouble(tx, m.getTranslation().y, 0.0, 1.0)
      ..scaleByDouble(scale, scale, scale, 1.0);
    _saveViewState();
    _stripVersion.value++;
  }

  /// Open a word detail by word id, with the go-to-original callback.
  void _openWordById(int wordId) {
    WordItem? w;
    for (final item in _all) {
      if (item.wid == wordId) {
        w = item;
        break;
      }
    }
    if (w == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WordDetailPage(
          word: w!.word,
          hdPic: w.hdPic,
          emptyPic: w.emptyPic,
          repo: _repo,
          rubbingId: widget.rubbingId.toString(),
          wordsId: w.wid.toString(),
          rubbingTitle: widget.title,
          allWords: _all,
          onGoOriginal: (id) {
            setState(() => _view = 0);
            _highlightWord(id);
          },
        ),
      ),
    );
  }

  /// 目录：底部弹出多页缩略图，点击后把长卷平移到对应页。
  void _showCatalog(List<RubbingPageImage> pages) {
    if (pages.isEmpty) {
      _showHint('整帖页图还在加载');
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFFEDE6D8),
      builder: (context) => SafeArea(
        child: Container(
          padding: const EdgeInsets.all(12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List<Widget>.generate(pages.length, (i) {
                final p = pages[i];
                final active = i == _currentPage;
                return GestureDetector(
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => _view = 0);
                    _centerPage(i);
                  },
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: active ? AppTheme.seal : Colors.transparent,
                        width: 2,
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        SizedBox(
                          width: 78,
                          height: 96,
                          child: RubbingImage(
                            url: p.thumbPic.isNotEmpty ? p.thumbPic : p.pic,
                            radius: 4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${p.sort}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _fullScreen = false;

  void _showHint(String msg) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 1)),
    );
  }

  /// 全屏：隐藏 AppBar 与底部导航（并关闭释文）；切换后按新布局重算变换。
  void _toggleFullScreen() {
    setState(() {
      _fullScreen = !_fullScreen;
      if (_fullScreen) _view = 0;
    });
    // 布局高度变了，旧变换会失效导致内容跑出屏幕 → 重置并按可视区重算
    _viewInited = false;
    WidgetsBinding.instance.addPostFrameCallback((_) => _initViewTransform());
  }

  /// 下载整帖：把各页按顺序拼成一张长图保存为 PNG。
  /// 文件名用碑帖名 + .png。
  Future<void> _downloadWhole() async {
    if (_pages.isEmpty) return;
    final progress = ValueNotifier<String>('准备下载…');
    late final BuildContext dialogContext;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        dialogContext = context;
        return AlertDialog(
          content: ValueListenableBuilder<String>(
            valueListenable: progress,
            builder: (context, v, _) => Row(
              children: <Widget>[
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 16),
                Expanded(child: Text(v, style: const TextStyle(fontSize: 13))),
              ],
            ),
          ),
        );
      },
    );
    final client = http.Client();
    final images = <ui.Image>[];
    ui.Image? big;
    ui.Picture? picture;
    try {
      // 按 sort 降序拼（左→右：页1在最右 → 内容从左到右是 sort 大→小）
      final ordered = List<RubbingPageImage>.from(_pages)
        ..sort((a, b) => b.sort.compareTo(a.sort));
      final ratio = ordered.fold<double>(
        0,
        (sum, page) => sum + (page.high <= 0 ? 1 : page.wide / page.high),
      );
      // Keep the canvas below roughly 64 MP. This avoids retaining several
      // full-resolution images and then allocating another unbounded bitmap.
      final targetHeight = math.min(
        2048,
        math.max(256, math.sqrt(64 * 1024 * 1024 / ratio).floor()),
      );
      for (var i = 0; i < ordered.length; i++) {
        progress.value = '下载中 ${i + 1}/${ordered.length}…';
        final resp = await client
            .get(Uri.parse(ordered[i].pic))
            .timeout(const Duration(seconds: 30));
        if (resp.statusCode == 200) {
          final codec = await ui.instantiateImageCodec(
            resp.bodyBytes,
            targetHeight: targetHeight,
          );
          final frame = await codec.getNextFrame();
          images.add(frame.image);
          codec.dispose();
        }
      }
      if (images.isEmpty) {
        throw StateError('没有可用的页图');
      }
      progress.value = '合成大图…';
      // 目标高度统一为第一张图的高；宽度按各自比例累加
      final h = images.first.height;
      var totalW = 0;
      for (final im in images) {
        totalW += (im.width * h / im.height).round();
      }
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      var x = 0.0;
      for (final im in images) {
        final w = im.width * h / im.height;
        canvas.drawImageRect(
          im,
          Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()),
          Rect.fromLTWH(x, 0, w, h.toDouble()),
          Paint(),
        );
        x += w;
      }
      picture = recorder.endRecording();
      big = await picture.toImage(totalW, h);
      final bytes = await big.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) {
        throw StateError('无法编码长图');
      }
      final baseDir = await getApplicationDocumentsDirectory();
      final dir = Directory('${baseDir.path}/zsbt');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      // 文件名：碑帖名 + .png
      final safeTitle = widget.title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      final file = File('${dir.path}/$safeTitle.png');
      await file.writeAsBytes(bytes.buffer.asUint8List());
      progress.value = '下载完成';
      if (dialogContext.mounted && Navigator.of(dialogContext).canPop()) {
        Navigator.of(dialogContext).pop();
      }
      if (mounted) _showHint('已保存：${file.path}');
    } catch (e) {
      if (dialogContext.mounted && Navigator.of(dialogContext).canPop()) {
        Navigator.of(dialogContext).pop();
      }
      if (mounted) _showHint('下载失败：$e');
    } finally {
      client.close();
      for (final image in images) {
        image.dispose();
      }
      big?.dispose();
      picture?.dispose();
      progress.dispose();
    }
  }

  void _showIntro() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      builder: (context) => SafeArea(
        child: FutureBuilder<Map<String, String>>(
          future: _repo.rubbingText(widget.rubbingId),
          builder: (context, snap) {
            final intro = snap.data?['introduce'] ?? '';
            final original = snap.data?['original'] ?? '';
            final cover = _pages.isNotEmpty ? _pages.first.thumbPic : '';
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (cover.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          width: 72,
                          height: 96,
                          child: RubbingImage(url: cover, radius: 8),
                        ),
                      ),
                    if (cover.isNotEmpty) const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                          fontFamilyFallback: <String>[
                            'Noto Sans CJK SC',
                            'PingFang SC',
                            'sans-serif',
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  intro.isEmpty ? '暂无简介' : intro,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppTheme.ink,
                    height: 1.7,
                    fontFamilyFallback: <String>[
                      'Noto Sans CJK SC',
                      'PingFang SC',
                      'sans-serif',
                    ],
                  ),
                ),
                if (original.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 18),
                  const Text(
                    '碑帖原文',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    original,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppTheme.ink,
                      height: 1.9,
                      fontFamilyFallback: <String>[
                        'Noto Sans CJK SC',
                        'PingFang SC',
                        'sans-serif',
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _toggleFav() async {
    final state = context.read<AppState>();
    final id = 'rubbing:${widget.rubbingId}';
    final willAdd = !state.isFavorite(id);
    try {
      final cover = willAdd ? await _repo.coverById(widget.rubbingId) : '';
      await state.toggleFavoriteRubbing(
        widget.rubbingId,
        title: widget.title,
        pic: cover,
      );
      if (!mounted) return;
      _showHint(willAdd ? '已收藏' : '已取消收藏');
    } catch (_) {
      if (mounted) _showHint('保存收藏失败，请重试');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_fullScreen) {
      return Scaffold(
        key: _scaffoldKey,
        backgroundColor: Colors.black,
        body: Stack(
          children: <Widget>[
            _wholeImageView(),
            Positioned(
              top: 12,
              left: 12,
              child: IconButton(
                icon: const Icon(Icons.fullscreen_exit, color: Colors.white),
                onPressed: _toggleFullScreen,
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        // 右上角按钮只在「整帖」视图显示；单字/释文视图用各自的查词/工具栏
        actions: _view == 0
            ? <Widget>[
                IconButton(
                  icon: const Icon(Icons.fullscreen),
                  tooltip: '全屏',
                  onPressed: _toggleFullScreen,
                ),
                // 收藏按钮（从三点菜单移出，放 AppBar）
                IconButton(
                  icon: Icon(
                    context.watch<AppState>().isFavorite(
                          'rubbing:${widget.rubbingId}',
                        )
                        ? Icons.star
                        : Icons.star_border,
                    color:
                        context.watch<AppState>().isFavorite(
                          'rubbing:${widget.rubbingId}',
                        )
                        ? AppTheme.goldDark
                        : null,
                  ),
                  tooltip: '收藏',
                  onPressed: _toggleFav,
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_horiz),
                  tooltip: '更多',
                  onSelected: (v) {
                    if (v == 'download') _downloadWhole();
                    if (v == 'intro') _showIntro();
                  },
                  itemBuilder: (_) => const <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(value: 'download', child: Text('下载')),
                    PopupMenuItem<String>(value: 'intro', child: Text('简介')),
                  ],
                ),
              ]
            : null,
      ),
      body: IndexedStack(
        // 3 = catalog: opens a sheet; the whole rubbing stays visible.
        index: _view == 1 ? 1 : 0,
        children: <Widget>[
          _wholeImageView(),
          if (_all.isEmpty) const AppLoadingIndicator() else _wordGridView(),
        ],
      ),
      bottomNavigationBar: _bottomBar(),
    );
  }

  /// Official-style word browser: search, expandable radical/structure rows,
  /// and a responsive five-column grid on a phone.
  Widget _wordGridView() {
    var matches = _all
        .where((w) => _wordQuery.isEmpty || w.word.contains(_wordQuery))
        .toList();
    if (_wordSort == 'pinyin') {
      // Characters without pinyin keep their original relative order at the end.
      final indexed = <(int, WordItem)>[
        for (var i = 0; i < matches.length; i++) (i, matches[i]),
      ];
      indexed.sort((a, b) {
        final pa = _pinyin[a.$2.word];
        final pb = _pinyin[b.$2.word];
        if (pa == null && pb == null) return a.$1.compareTo(b.$1);
        if (pa == null) return 1;
        if (pb == null) return -1;
        return pa.compareTo(pb);
      });
      matches = [for (final e in indexed) e.$2];
    }
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _wordSearch,
            decoration: InputDecoration(
              hintText: '请输入你想要查找的单字',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
              suffixIcon: _wordQuery.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _wordSearch.clear();
                        setState(() => _wordQuery = '');
                      },
                    ),
            ),
            onChanged: (value) => setState(() => _wordQuery = value.trim()),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              _filterChip('部首', '', Icons.list, () async {
                final picked = await _pickFromList('选择部首', _radicals);
                if (picked != null && mounted) {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SingleListPage(
                        title: '部首「$picked」',
                        radical: picked,
                        repo: _repo,
                      ),
                    ),
                  );
                }
              }),
              _filterChip('结构', '', Icons.account_tree_outlined, () async {
                final picked = await _pickFromList('选择结构', _structures);
                if (picked != null && mounted) {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SingleListPage(
                        title: '结构「$picked」',
                        structure: picked,
                        repo: _repo,
                      ),
                    ),
                  );
                }
              }),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: <Widget>[
              _sortButton('原文正序', 'original'),
              const Spacer(),
              _sortButton('笔画', 'strokes'),
              const SizedBox(width: 32),
              _sortButton('拼音', 'pinyin'),
            ],
          ),
        ),
        Expanded(
          child: matches.isEmpty
              ? const Center(child: Text('本帖没有匹配的单字'))
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final count = (constraints.maxWidth / 86).floor().clamp(
                      4,
                      10,
                    );
                    return GridView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: count,
                        mainAxisExtent: 108,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 10,
                      ),
                      itemCount: matches.length,
                      itemBuilder: (context, index) {
                        final w = matches[index];
                        return InkWell(
                          onTap: () => _openWordById(w.wid),
                          child: Column(
                            children: <Widget>[
                              Expanded(
                                child: RubbingImage(
                                  url: w.pic,
                                  radius: 4,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '${_all.indexOf(w) + 1} ${w.word}',
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 12,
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
    );
  }

  /// Sort toggle for the word grid. Strokes have no data source on the server.
  Widget _sortButton(String label, String mode) {
    final active = _wordSort == mode;
    return InkWell(
      onTap: () {
        if (mode == 'strokes') {
          _showHint('服务端未提供笔画数据，暂不支持按笔画排序');
          return;
        }
        setState(() => _wordSort = mode);
        if (mode == 'pinyin' && _pinyin.isEmpty && _all.isNotEmpty) {
          _repo
              .pinyinFor(_all.map((word) => word.word))
              .then((map) {
                if (mounted && _wordSort == 'pinyin') {
                  setState(() => _pinyin = map);
                }
              })
              .catchError((_) {});
        }
      },
      child: Text(
        label,
        style: TextStyle(
          fontSize: 14,
          color: active ? AppTheme.goldDark : AppTheme.inkLight,
          fontWeight: active ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
    );
  }

  Widget _filterChip(
    String label,
    String value,
    IconData icon,
    VoidCallback onTap,
  ) {
    return ActionChip(
      avatar: Icon(icon, size: 16, color: AppTheme.inkLight),
      label: Text(value.isEmpty ? label : '$label：$value'),
      backgroundColor: Colors.white,
      side: BorderSide(color: Colors.grey.shade300),
      labelStyle: const TextStyle(fontSize: 13, color: AppTheme.ink),
      onPressed: onTap,
    );
  }

  /// Bottom-sheet picker shared by the radical and structure filters.
  Future<String?> _pickFromList(String title, List<String> values) {
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
              ),
            ),
            Flexible(
              child: values.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        '暂无数据',
                        style: TextStyle(color: AppTheme.inkLight),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: values.length,
                      itemBuilder: (context, i) => ListTile(
                        dense: true,
                        title: Text(values[i]),
                        onTap: () => Navigator.pop(context, values[i]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomBar() {
    final hasWords = _all.isNotEmpty;
    // Rubbings without word coordinates (server data missing, e.g. 灼艾帖)
    // get no transcription tab at all — following the rule: 有什么放什么.
    final hasTranscription = _coords.isNotEmpty;
    final hasWordsTab = hasWords;
    final tabs = <int>[0, if (hasWordsTab) 1, if (hasTranscription) 2, 3];
    // Selected index maps _view (0 whole, 1 words) onto the visible tabs.
    final selected = tabs.indexOf(_view == 1 && hasWordsTab ? 1 : 0);
    return NavigationBar(
      selectedIndex: selected < 0 ? 0 : selected,
      onDestinationSelected: (index) {
        final tab = tabs[index];
        switch (tab) {
          case 0:
            setState(() => _view = 0);
          case 1:
            setState(() => _view = 1);
          case 2:
            setState(() => _showAnnotations = !_showAnnotations);
            _showHint(_showAnnotations ? '已开启释文' : '已关闭释文');
          default:
            _showCatalog(_pages);
        }
      },
      destinations: <NavigationDestination>[
        const NavigationDestination(
          icon: Icon(Icons.auto_stories),
          label: '整帖',
        ),
        if (hasWordsTab)
          const NavigationDestination(icon: Icon(Icons.grid_view), label: '单字'),
        if (hasTranscription)
          NavigationDestination(
            icon: Icon(
              _showAnnotations ? Icons.notes : Icons.notes_outlined,
              color: _showAnnotations ? AppTheme.seal : null,
            ),
            label: '释文',
          ),
        const NavigationDestination(icon: Icon(Icons.list_alt), label: '目录'),
      ],
    );
  }

  /// 整帖长卷（InteractiveViewer）：加载完成后一次性淡入；
  /// 页图懒渲染，仅可视区附近页构建真实内容，防 fd/内存泄漏。
  Widget _wholeImageView() {
    return FutureBuilder<List<RubbingPageImage>>(
      future: _pagesFuture,
      builder: (context, snap) {
        if (!_ready || snap.connectionState == ConnectionState.waiting) {
          return const ColoredBox(
            color: Color(0xFFF7F5F0),
            child: AppLoadingIndicator(),
          );
        }
        if (snap.hasError || !snap.hasData || snap.data!.isEmpty) {
          return const Center(
            child: Text('暂无整帖图', style: TextStyle(color: AppTheme.inkLight)),
          );
        }
        final pages = snap.data!;
        return LayoutBuilder(
          builder: (context, constraints) {
            final height = constraints.maxHeight;
            final width = constraints.maxWidth;
            _viewHeight = height;
            _viewWidth = width;
            var total = 0.0;
            for (final p in pages) {
              total += height * (p.high == 0 ? 1.0 : p.wide / p.high);
            }
            _contentWidth = total;
            // 内容左→右为 sort 降序（页 1 在最右）
            final ordered = List<RubbingPageImage>.from(pages)
              ..sort((a, b) => b.sort.compareTo(a.sort));
            _orderedPages = ordered;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _initViewTransform();
            });
            return _FadeOnce(
              child: InteractiveViewer(
                transformationController: _tc,
                constrained: false,
                minScale: 1.0,
                maxScale: 4.0,
                boundaryMargin: const EdgeInsets.all(0),
                clipBehavior: Clip.hardEdge,
                onInteractionUpdate: (_) {
                  final sc = _tc.value.getMaxScaleOnAxis();
                  if ((sc - _scale.value).abs() > 0.05) _scale.value = sc;
                  // Update the page strip without rebuilding InteractiveViewer
                  // (rebuilding it mid-gesture breaks tap/drag recognition).
                  if (_orderedPages.isNotEmpty) {
                    final range = _visiblePageRange(_orderedPages);
                    if (range.$1 != _lastFirst || range.$2 != _lastLast) {
                      _lastFirst = range.$1;
                      _lastLast = range.$2;
                      _stripVersion.value++;
                    }
                  }
                },
                onInteractionEnd: (_) {
                  _scale.value = _tc.value.getMaxScaleOnAxis();
                  _saveViewState();
                  _stripVersion.value++;
                },
                child: ValueListenableBuilder<int>(
                  valueListenable: _stripVersion,
                  builder: (context, _, _) => SizedBox(
                    width: total,
                    height: height,
                    child: Row(
                      children: <Widget>[
                        for (var i = 0; i < ordered.length; i++)
                          _pageSlot(
                            ordered[i],
                            pages.indexOf(ordered[i]),
                            height,
                            i,
                            _lastFirst,
                            _lastLast,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Build a real page only when it is near the viewport; otherwise a cheap
  /// colored placeholder that preserves layout (prevents fd exhaustion).
  Widget _pageSlot(
    RubbingPageImage p,
    int index,
    double height,
    int orderedIndex,
    int first,
    int last,
  ) {
    final width = height * (p.high == 0 ? 1.0 : p.wide / p.high);
    final effectiveFirst = first < 0 ? 0 : first;
    final effectiveLast = last < 0 ? _orderedPages.length - 1 : last;
    if (orderedIndex < effectiveFirst || orderedIndex > effectiveLast) {
      return SizedBox(
        width: width,
        height: height,
        child: ColoredBox(color: const Color(0xFFF7F5F0)),
      );
    }
    return _pageWithOverlay(p, index, height);
  }

  /// Single page: image, transcription dots, tap targets, and original-word highlight.
  Widget _pageWithOverlay(RubbingPageImage p, int index, double height) {
    final words = _coords[p.id] ?? const <WordCoord>[];
    final pageWidth = height * (p.high == 0 ? 1.0 : p.wide / p.high);
    return SizedBox(
      width: pageWidth,
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.network(
            p.pic,
            fit: BoxFit.fill,
            errorBuilder: (_, _, _) => const Center(
              child: Icon(
                Icons.broken_image,
                size: 48,
                color: AppTheme.inkLight,
              ),
            ),
          ),
          for (final w in words)
            if (_wordRect(p, w, height) case final rect?)
              Positioned.fromRect(
                rect: rect,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _openWordById(w.id),
                  child: const ColoredBox(color: Colors.transparent),
                ),
              ),
          for (final w in words)
            if (w.id == _highlightWordId)
              if (_wordRect(p, w, height) case final rect?)
                Positioned.fromRect(
                  rect: rect,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: AppTheme.seal, width: 3),
                      ),
                    ),
                  ),
                ),
          if (_showAnnotations && !_fullScreen)
            for (final w in words)
              if (_wordRect(p, w, height) case final rect?)
                Positioned(
                  right: (pageWidth - rect.right).clamp(0.0, pageWidth),
                  top: rect.top.clamp(0.0, height),
                  child: IgnorePointer(
                    child: Container(
                      width: (height * .022).clamp(12.0, 26.0),
                      height: (height * .022).clamp(12.0, 26.0),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppTheme.seal.withValues(alpha: .65),
                        shape: BoxShape.circle,
                      ),
                      child: FittedBox(
                        child: Text(
                          w.name,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ),
        ],
      ),
    );
  }
}

/// One-shot fade-in used when the rubbing pages first become ready.
class _FadeOnce extends StatefulWidget {
  const _FadeOnce({required this.child});
  final Widget child;

  @override
  State<_FadeOnce> createState() => _FadeOnceState();
}

class _FadeOnceState extends State<_FadeOnce>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: CurvedAnimation(parent: _c, curve: Curves.easeOut),
      child: widget.child,
    );
  }
}
