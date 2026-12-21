// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math' as math;

import '../core/api_client.dart' show ApiImage;

/// 碑帖列表项（featured / sort/content / collection 通用）
class Rubbing {
  Rubbing({
    required this.id,
    required this.title,
    this.pic = '',
    this.author = '',
    this.dynasty,
    this.chirography,
    this.wordCount = 0,
    this.hasVideo = 0,
  });

  final int id;
  final String title;
  final String pic;
  final String author;
  final int? dynasty;
  final int? chirography;

  /// 单字数（agetAutherRubbing 返回；0=无单字数据）
  final int wordCount;

  /// 是否有示范视频（1=有）
  final int hasVideo;

  factory Rubbing.fromJson(Map<String, dynamic> j) {
    return Rubbing(
      id: (j['id'] ?? j['rubbing_id'] ?? 0) is int
          ? (j['id'] ?? j['rubbing_id']) as int
          : int.tryParse('${j['id'] ?? j['rubbing_id'] ?? 0}') ?? 0,
      // Search API uses camelCase ruTitle; list APIs use ru_title.
      title:
          (j['ruTitle'] ??
                  j['ru_title'] ??
                  j['title'] ??
                  appTitleFallback(j) ??
                  '未命名')
              .toString(),
      // Preserve each endpoint's own image and author fields.
      pic: ApiImage.resolve(
        j['ruPic'] ?? j['pic'] ?? j['ru_pic'] ?? j['ruPageOnePic'] ?? '',
      ),
      // `ahthor_name` is a category label (e.g. "简牍 帛书 盟书"), not the
      // calligrapher's name, so it must never be used as the author.
      author:
          (j['ruAutherName'] ??
                  j['author'] ??
                  j['ru_auther_name'] ??
                  j['ru_auther'] ??
                  j['uname'] ??
                  '')
              .toString(),
      dynasty: j['ru_dynasty'] is int ? j['ru_dynasty'] as int : null,
      chirography: j['chirography'] is int ? j['chirography'] as int : null,
      wordCount: j['hasSingleWord'] == true
          ? 1
          : int.tryParse('${j['word_one_count'] ?? 0}') ?? 0,
      hasVideo: j['hasVideo'] == true
          ? 1
          : int.tryParse('${j['is_one_video'] ?? 0}') ?? 0,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'ru_title': title,
    'pic': pic,
    'author': author,
    'ru_dynasty': dynasty,
    'chirography': chirography,
  };
}

/// 碑帖详情
class RubbingDetail {
  RubbingDetail({required this.info, this.introduce = '', this.tag});

  final Rubbing info;
  final String introduce;
  final String? tag;

  factory RubbingDetail.fromData(Map<String, dynamic> data) {
    final infoMap = Map<String, dynamic>.from(
      data['rubbing_info'] as Map? ?? const {},
    );
    return RubbingDetail(
      info: Rubbing.fromJson(infoMap),
      introduce: (infoMap['introduce'] ?? '').toString(),
      tag: infoMap['rubbing_tag']?.toString(),
    );
  }
}

/// 单字（word_list）
class WordItem {
  WordItem({
    required this.wid,
    required this.word,
    this.pic = '',
    this.hdPic = '',
    this.emptyPic = '',
    this.sort = 0,
  });

  final int wid;
  final String word;

  /// 缩略图（20p），用于网格列表，省流量。
  final String pic;

  /// 原图大图，用于单字大字浏览。
  final String hdPic;
  final String emptyPic;
  final int sort;

  factory WordItem.fromJson(Map<String, dynamic> j, {String? domain}) {
    return WordItem(
      wid: int.tryParse('${j['wid'] ?? 0}') ?? 0,
      word: (j['word_name'] ?? '').toString(),
      pic: ApiImage.resolve(j['pic'] ?? j['hd_pic'], domain: domain),
      hdPic: ApiImage.resolve(j['hd_pic'] ?? j['pic'], domain: domain),
      emptyPic: ApiImage.resolve(
        j['hd_empty_pic'] ?? j['empty_pic'],
        domain: domain,
      ),
      sort: int.tryParse('${j['wsort'] ?? 0}') ?? 0,
    );
  }
}

/// 名师视频（home_video）
class TeacherVideo {
  TeacherVideo({
    required this.id,
    required this.rubbingId,
    required this.name,
    required this.title,
    this.pic = '',
    this.avatar = '',
    this.teacherId = 0,
  });

  final int id;
  final int rubbingId;

  /// Teacher id from home_video; 0 when the record has none.
  final int teacherId;
  final String name;
  final String title;
  final String pic;
  final String avatar;

  factory TeacherVideo.fromJson(Map<String, dynamic> j) {
    return TeacherVideo(
      id: (j['id'] ?? 0) is int
          ? j['id'] as int
          : int.tryParse('${j['id']}') ?? 0,
      rubbingId: (j['rubbing_id'] ?? 0) is int
          ? j['rubbing_id'] as int
          : int.tryParse('${j['rubbing_id']}') ?? 0,
      name: (j['name'] ?? '').toString(),
      title: (j['title'] ?? '').toString(),
      pic: (j['pic'] ?? '').toString(),
      avatar: (j['avatar'] ?? '').toString(),
      teacherId: int.tryParse('${j['teacher_id'] ?? 0}') ?? 0,
    );
  }
}

/// 单字示范视频结果
class VideoResult {
  VideoResult({
    required this.url,
    this.teacher = '',
    this.teacherId = 0,
    this.teacherTitle = '',
    this.price = '',
    this.isBuy = false,
    this.videoPic = '',
  });
  final String url;
  final String teacher;
  final int teacherId;
  final String teacherTitle;
  final String price;
  final bool isBuy;
  final String videoPic;

  bool get available => url.isNotEmpty;

  factory VideoResult.fromData(Map<String, dynamic> data) {
    return VideoResult(
      url: (data['video'] ?? '').toString(),
      teacher: (data['video_teacher_name'] ?? '').toString(),
      teacherId: int.tryParse('${data['video_teacher_id'] ?? 0}') ?? 0,
      teacherTitle: (data['teacher_title'] ?? '').toString(),
      price: (data['video_price'] ?? '').toString(),
      isBuy: '${data['is_buy'] ?? 0}' == '1',
      videoPic: (data['video_pic'] ?? '').toString(),
    );
  }
}

/// 示范老师（index/home-page/teacher-detail）
class Teacher {
  Teacher({
    required this.id,
    this.name = '',
    this.avatar = '',
    this.title = '',
  });
  final int id;
  final String name;
  final String avatar;
  final String title;

  factory Teacher.fromJson(Map<String, dynamic> j) => Teacher(
    id: int.tryParse('${j['id'] ?? 0}') ?? 0,
    name: (j['name'] ?? '').toString(),
    avatar: (j['avatar'] ?? '').toString(),
    title: (j['title'] ?? '').toString(),
  );
}

/// 字典搜索结果
class DictResult {
  DictResult({
    required this.word,
    this.pinyin = '',
    this.explain = '',
    this.variant = '',
    this.images = const <String>[],
  });

  final String word;
  final String pinyin;
  final String explain;
  final String variant;
  final List<String> images;

  factory DictResult.fromData(Map<String, dynamic> data) {
    final info = Map<String, dynamic>.from(
      data['wordInfo'] as Map? ?? const {},
    );
    final wordMaps = (data['words'] as List? ?? const []).cast<Map>();
    final words = wordMaps
        .map(
          (e) => ApiImage.resolve(
            e['pic'] ?? e['hd_pic'],
            domain: data['resource_domain']?.toString(),
          ),
        )
        .where((s) => s.isNotEmpty)
        .toList();
    return DictResult(
      word: (info['word_name'] ?? '').toString(),
      pinyin: (info['pinyin'] ?? '').toString(),
      explain: (info['explain_word'] ?? '').toString(),
      variant: (info['variant_word'] ?? '').toString(),
      images: words,
    );
  }
}

/// Last segment of appTitle (e.g. "唐 • 钟绍京 • 灵飞经" -> "灵飞经").
String? appTitleFallback(Map<String, dynamic> j) {
  final app = j['appTitle']?.toString();
  if (app == null || app.isEmpty) return null;
  final parts = app.split('•');
  return parts.isEmpty ? app : parts.last.trim();
}

String stripHtml(String input) => input
    .replaceAll(RegExp(r'<[^>]*>'), '')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&amp;', '&')
    .replaceAll('&quot;', '"')
    .trim();

/// 分类配置（分类列表接口）。
class SortCategory {
  const SortCategory({required this.title, required this.type, this.id = 0});
  final String title;
  final int type;
  final int id;

  factory SortCategory.fromJson(Map<String, dynamic> j) => SortCategory(
    title: j['title']?.toString() ?? '',
    type: int.tryParse('${j['type'] ?? 0}') ?? 0,
    id: int.tryParse('${j['id'] ?? 0}') ?? 0,
  );
}

/// 书家分组（按朝代分组接口）。
class AuthorGroup {
  AuthorGroup({required this.title, required this.authors});
  final String title;
  final List<MasterAuthor> authors;

  factory AuthorGroup.fromJson(Map<String, dynamic> j) {
    final list = (j['auther'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    return AuthorGroup(
      title: j['title']?.toString() ?? '',
      authors: list.map(MasterAuthor.fromJson).toList(),
    );
  }
}

/// 书家
class MasterAuthor {
  const MasterAuthor({required this.id, required this.name});
  final int id;
  final String name;

  factory MasterAuthor.fromJson(Map<String, dynamic> j) => MasterAuthor(
    id: int.tryParse('${j['id'] ?? 0}') ?? 0,
    name: j['name']?.toString() ?? '',
  );
}

/// 分类内容分页结果。
class RubbingPage {
  RubbingPage({
    required this.items,
    required this.total,
    required this.currentPage,
  });
  final List<Rubbing> items;
  final int total;
  final int currentPage;

  factory RubbingPage.fromData(Map<String, dynamic> data) {
    final list = (data['data'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    return RubbingPage(
      items: list.map(Rubbing.fromJson).toList(),
      total: int.tryParse('${data['total'] ?? 0}') ?? 0,
      currentPage: int.tryParse('${data['current_page'] ?? 1}') ?? 1,
    );
  }
}

/// 本地集字作品
class JiziWork {
  JiziWork({
    required this.id,
    required this.text,
    required this.script,
    required this.imageUrls,
    required this.createdAt,
    this.title = '',
  });

  final String id;
  final String text;
  final String script;
  final List<String> imageUrls;
  final DateTime createdAt;
  final String title;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'text': text,
    'script': script,
    'imageUrls': imageUrls,
    'createdAt': createdAt.millisecondsSinceEpoch,
    'title': title,
  };

  factory JiziWork.fromJson(Map<String, dynamic> j) => JiziWork(
    id: j['id'].toString(),
    text: j['text'].toString(),
    script: j['script'].toString(),
    imageUrls: (j['imageUrls'] as List? ?? const [])
        .map((e) => e.toString())
        .toList(),
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      int.tryParse('${j['createdAt']}') ??
          DateTime.now().millisecondsSinceEpoch,
    ),
    title: (j['title'] ?? '').toString(),
  );
}

/// 整帖页图（aenterRubbings → rubbing_list.pData）
class RubbingPageImage {
  RubbingPageImage({
    this.id = 0,
    required this.sort,
    required this.pic,
    required this.picFull,
    required this.picFast,
    required this.thumbPic,
    this.wide = 0,
    this.high = 0,
  });

  /// 页 id（与 agetWordCoords 的 page id 对应）
  final int id;

  /// 页码（从 1 开始，对应 pData.sort）
  final int sort;

  /// 整页图（当前显示：进入时 750x，后台换 1500x）
  final String pic;

  /// 整页高清（1500x）
  final String picFull;

  /// 整页快速档（750x，仅预载第一页用）
  final String picFast;

  /// 目录缩略图
  final String thumbPic;
  final double wide;
  final double high;

  factory RubbingPageImage.fromJson(Map<String, dynamic> j, {String? domain}) {
    final picRaw = (j['pic'] ?? '').toString();
    final thumbRaw = (j['thumb_pic'] ?? '').toString();
    final base = picRaw.split('?').first;
    return RubbingPageImage(
      id: int.tryParse('${j['id'] ?? 0}') ?? 0,
      sort: int.tryParse('${j['sort'] ?? 0}') ?? 0,
      // 高清档 1500x
      pic: ApiImage.resolve('$base?imageMogr2/thumbnail/1500x', domain: domain),
      picFull: ApiImage.resolve(
        '$base?imageMogr2/thumbnail/1500x',
        domain: domain,
      ),
      picFast: ApiImage.resolve(
        '$base?imageMogr2/thumbnail/750x',
        domain: domain,
      ),
      thumbPic: ApiImage.resolve(thumbRaw, domain: domain),
      wide: double.tryParse('${j['wide'] ?? 0}') ?? 0,
      high: double.tryParse('${j['high'] ?? 0}') ?? 0,
    );
  }
}

/// 页字坐标（agetWordCoords → 每页 words_info）
class WordCoord {
  WordCoord({
    required this.id,
    required this.name,
    required this.x1,
    required this.x2,
    required this.y1,
    required this.y2,
  });

  final int id;
  final String name;
  final double x1;
  final double x2;
  final double y1;
  final double y2;

  factory WordCoord.fromJson(Map<String, dynamic> j) => WordCoord(
    id: int.tryParse('${j['id'] ?? 0}') ?? 0,
    name: (j['word_name'] ?? '').toString(),
    x1: double.tryParse('${j['x1'] ?? 0}') ?? 0,
    x2: double.tryParse('${j['x2'] ?? 0}') ?? 0,
    y1: double.tryParse('${j['y1'] ?? 0}') ?? 0,
    y2: double.tryParse('${j['y2'] ?? 0}') ?? 0,
  );
}

/// Page-local coordinate bounds inferred from the supplied word coordinates.
class PageCoordBounds {
  const PageCoordBounds(this.minX, this.maxX, this.maxY);
  final double minX;
  final double maxX;
  final double maxY;

  /// The measured minimum/maximum leave a normal paper margin around the glyphs.
  /// These margins are deliberately small; the old global maximum drifted badly.
  factory PageCoordBounds.fromWords(
    List<WordCoord> words, {
    double? rightBoundary,
    double? leftBoundary,
  }) {
    if (words.isEmpty) return const PageCoordBounds(0, 1, 1);
    var minX = double.infinity;
    var maxX = 0.0;
    var maxY = 0.0;
    for (final w in words) {
      minX = math.min(minX, w.x1);
      maxX = math.max(maxX, w.x2);
      maxY = math.max(maxY, w.y2);
    }
    // Page boundaries come from the midpoint of neighbouring pages' glyph
    // extents. This keeps the coordinate-to-pixel mapping consistent across
    // the whole scroll and makes the highlight box land on the right glyph.
    return PageCoordBounds(
      leftBoundary ?? minX,
      rightBoundary ?? maxX,
      maxY * 1.015,
    );
  }
}

/// 一页的字坐标集合
class PageWords {
  PageWords({required this.pageId, required this.words});
  final int pageId;
  final List<WordCoord> words;

  factory PageWords.fromJson(Map<String, dynamic> j) {
    final list = (j['words_info'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    return PageWords(
      pageId: int.tryParse('${j['id'] ?? 0}') ?? 0,
      words: list.map(WordCoord.fromJson).toList(),
    );
  }
}

/// 单字条目（bt/single/list 返回）
class SingleWord {
  SingleWord({
    required this.word,
    required this.pic,
    this.rubbingId = 0,
    this.title = '',
    this.author = '',
  });

  final String word;
  final String pic;
  final int rubbingId;
  final String title;
  final String author;

  factory SingleWord.fromJson(Map<String, dynamic> j, {String? domain}) =>
      SingleWord(
        word: (j['word_name'] ?? '').toString(),
        pic: ApiImage.resolve(j['pic'], domain: domain),
        rubbingId: int.tryParse('${j['rubbing_id'] ?? 0}') ?? 0,
        title: (j['title'] ?? '').toString(),
        author: (j['ru_auther_name'] ?? '').toString(),
      );
}

/// 字典搜字条目（tabletWord/search 的 words 数组）
class DictWord {
  DictWord({
    required this.word,
    required this.pic,
    this.rubbingId = 0,
    this.title = '',
    this.author = '',
  });

  final String word;
  final String pic;
  final int rubbingId;
  final String title;
  final String author;

  factory DictWord.fromJson(Map<String, dynamic> j, {String? domain}) =>
      DictWord(
        word: (j['word_name'] ?? '').toString(),
        pic: ApiImage.resolve(j['pic'] ?? j['hd_pic'], domain: domain),
        rubbingId: int.tryParse('${j['rubbing_id'] ?? 0}') ?? 0,
        title: (j['ru_title'] ?? j['title'] ?? '').toString(),
        author: (j['ru_auther_name'] ?? j['ru_auther'] ?? '').toString(),
      );
}

/// 老师示范视频条目。
/// 两个来源：video 数组（video_id + rubbing_id，播放时按字取直链）
/// 和 succinctly 数组（直接带 video_url 与视频名）。
class TeacherVideoItem {
  TeacherVideoItem({
    required this.videoId,
    required this.rubbingId,
    required this.pic,
    this.teacherId = 0,
    this.videoUrl = '',
    this.videoName = '',
  });
  final int videoId;
  final int rubbingId;
  final String pic;
  final int teacherId;

  /// 完整视频直链（succinctly 来源才有）
  final String videoUrl;
  final String videoName;

  /// 是否可直接播放（有直链）
  bool get direct => videoUrl.isNotEmpty;

  factory TeacherVideoItem.fromVideo(Map<String, dynamic> j) =>
      TeacherVideoItem(
        videoId: int.tryParse('${j['video_id'] ?? 0}') ?? 0,
        rubbingId: int.tryParse('${j['rubbing_id'] ?? 0}') ?? 0,
        pic: ApiImage.resolve(j['pic']),
        teacherId: int.tryParse('${j['teacher_id'] ?? 0}') ?? 0,
      );

  factory TeacherVideoItem.fromSuccinctly(Map<String, dynamic> j) =>
      TeacherVideoItem(
        videoId: 0,
        rubbingId: 0,
        pic: ApiImage.resolve(j['video_pic']),
        teacherId: int.tryParse('${j['teacher_id'] ?? 0}') ?? 0,
        videoUrl: (j['video_url'] ?? '').toString(),
        videoName: (j['video_name'] ?? '').toString(),
      );
}

/// 印谱条目（index/imprint/list）
class Imprint {
  Imprint({required this.id, required this.title, this.cover = ''});
  final int id;
  final String title;
  final String cover;

  factory Imprint.fromJson(Map<String, dynamic> j) => Imprint(
    id: int.tryParse('${j['id'] ?? 0}') ?? 0,
    title: j['title']?.toString() ?? '',
    cover: ApiImage.resolve(j['cover']),
  );
}

/// 印谱详情（index/roll/list）
class ImprintDetail {
  ImprintDetail({
    required this.title,
    required this.cover,
    required this.synopsis,
    required this.rolls,
  });
  final String title;
  final String cover;
  final String synopsis;
  final List<ImprintRoll> rolls;
}

/// 印谱卷（每卷一张封面页图）
class ImprintRoll {
  ImprintRoll({required this.id, required this.title, required this.cover});
  final int id;
  final String title;
  final String cover;
}
