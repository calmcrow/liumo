// SPDX-License-Identifier: GPL-3.0-or-later

import '../core/remote_api.dart';
import '../models/models.dart';

/// 应用数据仓库：只访问无需账号的公开接口。
class Repository {
  Repository(this._api);

  final ApiClient _api;

  void dispose() => _api.dispose();

  /// 示范老师信息（index/home-page/teacher-detail，匿名可用）。
  Future<Teacher?> teacherDetail(int teacherId) async {
    if (teacherId <= 0) return null;
    try {
      final data = await _api.getData(
        ApiEndpoints.teacherDetail,
        <String, dynamic>{'id': teacherId},
      ) as List<dynamic>;
      if (data.isEmpty) return null;
      return Teacher.fromJson(data.first as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// Standard cover for a rubbing, taken from its detail record.
  /// This is the same image in every list, so home and author pages agree.
  Future<String> coverById(int rubbingId) async {
    final cached = DataCache.covers[rubbingId];
    if (cached != null) return cached;
    try {
      final detail = await rubbingDetail(rubbingId);
      final cover = detail.info.pic;
      if (cover.isNotEmpty) {
        DataCache.covers[rubbingId] = cover;
        return cover;
      }
    } catch (_) {}
    return '';
  }

  Future<Rubbing> rubbingMeta(int rubbingId) async {
    final cached = DataCache.meta[rubbingId];
    if (cached != null) return cached;
    final detail = await rubbingDetail(rubbingId);
    DataCache.meta[rubbingId] = detail.info;
    return detail.info;
  }

  Future<List<Rubbing>> featured({int page = 1, int limit = 20}) async {
    final data = await _api.postData(ApiEndpoints.featured, <String, dynamic>{
      'page': page,
      'limit': limit,
    }) as Map<String, dynamic>;
    final list = (data['list'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    // 服务端 featured 会混入 id 缺失、无封面的重复推荐位（如「真书千字文」广告位），
    // 这些条目没有可点开的碑帖，直接过滤掉。
    return list
        .map(Rubbing.fromJson)
        .where((r) => r.id > 0 && r.pic.isNotEmpty)
        .toList();
  }

  Future<List<SortCategory>> sortConfig() async {
    final data =
        await _api.getData(ApiEndpoints.sortConfig) as Map<String, dynamic>;
    final list = (data['list'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    return list.map(SortCategory.fromJson).toList();
  }

  /// 分类内容：type=1 精选、type=2 按 id 取专题；page_source=1 为原帖固定值。
  Future<RubbingPage> sortContent({
    int page = 1,
    int id = 0,
    int type = 1,
    int perPage = 18,
  }) async {
    final data = await _api.getData(ApiEndpoints.sortContent, <String, dynamic>{
      'page': page,
      'id': id,
      'type': type,
      'per_page': perPage,
      'page_source': '1',
    }) as Map<String, dynamic>;
    return RubbingPage.fromData(data);
  }

  /// 书家年代分组（匿名可用）。
  Future<List<AuthorGroup>> authorGroups() async {
    final data = await _api.getData(ApiEndpoints.authorGroups) as List<dynamic>;
    return data.cast<Map<String, dynamic>>().map(AuthorGroup.fromJson).toList();
  }

  Future<RubbingDetail> rubbingDetail(int rubbingId) async {
    final data = await _api.postData(
      ApiEndpoints.rubbingDetail,
      <String, dynamic>{'rubbing_id': rubbingId},
    ) as Map<String, dynamic>;
    return RubbingDetail.fromData(data);
  }

  Future<List<WordItem>> words(int rubbingId) async {
    final cached = DataCache.words[rubbingId];
    if (cached != null) return cached;
    final data = await _api.postData(ApiEndpoints.wordList, <String, dynamic>{
      'rubbing_id': rubbingId,
    }) as Map<String, dynamic>;
    final list = (data['words_list'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    final words = list
        .map(
          (j) =>
              WordItem.fromJson(j, domain: data['resource_domain']?.toString()),
        )
        .toList();
    DataCache.words[rubbingId] = words;
    return words;
  }

  /// 入驻名师（index/home-page/home-teacher，带大照片+头衔）。
  /// 印谱卷页图列表（index/work/page）：该卷全部页图。
  Future<List<String>> imprintRollPages(int rollId, {int page = 1}) async {
    final data = await _api.postData(
      ApiEndpoints.imprintRollPages,
      <String, dynamic>{'id': rollId, 'page': page},
    ) as Map<String, dynamic>;
    final list = (data['page'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    return list
        .map((e) => ApiImage.resolve(e['image']))
        .where((s) => s.isNotEmpty)
        .toList();
  }

  /// 按书家查碑帖（agetAutherRubbing，auther_id 必填）。
  /// 返回书家名 + 碑帖列表。
  Future<List<Rubbing>> authorRubbings(int autherId) async {
    final data = await _api.postData(
      ApiEndpoints.authorRubbings,
      <String, dynamic>{'auther_id': autherId, 'page': 1, 'limit': 200},
    ) as Map<String, dynamic>;
    final list = (data['auther_rubbing'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    return list.map(Rubbing.fromJson).toList();
  }

  /// 字典搜字（tabletWord/search），按字 + 书体。
  /// 返回 words 数组（字图 + 所属碑帖名 + 书家名）。
  Future<List<DictWord>> searchWord(
    String word, {
    int chirographyId = 6,
  }) async {
    final data = await _api.postForm(ApiEndpoints.dictSearch, <String, String>{
      'wordName': word,
      'chirographyId': '$chirographyId',
      'firstSearch': '1',
    }) as Map<String, dynamic>;
    final list = (data['words'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    return list.map(DictWord.fromJson).toList();
  }

  /// 搜索提示（searchService 的 rubbing/searchSuggest）。
  /// 返回 {书家名: [...], 碑帖名: [...]} 两组建议。
  Future<Map<String, List<String>>> searchSuggest(String keyword) async {
    final data = await _api.getData(
      ApiEndpoints.rubbingSearchSuggest,
      <String, dynamic>{'keyword': keyword},
    ) as Map<String, dynamic>;
    final out = <String, List<String>>{};
    for (final grp
        in (data['result'] as List? ?? const []).cast<Map<String, dynamic>>()) {
      final title = grp['title']?.toString() ?? '';
      final items = (grp['list'] as List? ?? const [])
          .cast<Map<String, dynamic>>()
          .map((e) => e['title']?.toString() ?? '')
          .where((t) => t.isNotEmpty)
          .take(10)
          .toList();
      if (items.isNotEmpty) out[title] = items;
    }
    return out;
  }

  /// 按条件查单字字图列表（bt/single/list）。
  /// [word] 按字搜索；[radical] 按部首名；[structure] 按结构名。
  Future<List<SingleWord>> singleList({
    String? word,
    String? radical,
    String? structure,
  }) async {
    final extra = <String, dynamic>{};
    if (word != null && word.isNotEmpty) extra['word_name'] = word;
    if (radical != null && radical.isNotEmpty) extra['radical'] = radical;
    if (structure != null && structure.isNotEmpty) {
      extra['structure'] = structure;
    }
    final data =
        await _api.getData(ApiEndpoints.singleList, extra) as List<dynamic>;
    return data.cast<Map<String, dynamic>>().map(SingleWord.fromJson).toList();
  }

  /// 字典部首列表（bt/radical/data，257 个，按笔画分组）。
  Future<List<String>> radicalNames() async {
    final data =
        await _api.getData(ApiEndpoints.radicalData) as Map<String, dynamic>;
    final groups = (data['radical'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    final names = <String>[];
    for (final g in groups) {
      for (final r in (g['radical_list'] as List? ?? const [])) {
        final n = (r as Map)['name']?.toString() ?? '';
        if (n.isNotEmpty) names.add(n);
      }
    }
    return names;
  }

  /// 字典结构列表（bt/structure/data，8 种）。
  Future<List<String>> structureNames() async {
    final data =
        await _api.getData(ApiEndpoints.structureData) as Map<String, dynamic>;
    final groups = (data['radical'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    return groups
        .map((g) => g['name']?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
  }

  Future<List<Teacher>> homeTeachers() async {
    final data = await _api.getData(ApiEndpoints.homeTeacher) as List<dynamic>;
    return data.cast<Map<String, dynamic>>().map(Teacher.fromJson).toList();
  }

  /// 老师示范视频列表（teacher-detail）。
  /// 合并两个来源：video 数组（按字播放）+ succinctly 数组（带直链的完整课程）。
  Future<List<TeacherVideoItem>> teacherVideos(int teacherId) async {
    final data = await _api.getData(
      ApiEndpoints.teacherDetail,
      <String, dynamic>{'id': teacherId},
    ) as List<dynamic>;
    if (data.isEmpty) return const <TeacherVideoItem>[];
    final first = data.first as Map<String, dynamic>;
    final items = <TeacherVideoItem>[];
    // 直链课程（succinctly）
    for (final j
        in (first['succinctly'] as List? ?? const [])
            .cast<Map<String, dynamic>>()) {
      final item = TeacherVideoItem.fromSuccinctly(j);
      if (item.videoUrl.isNotEmpty || item.pic.isNotEmpty) items.add(item);
    }
    // 按字播放的视频（video）
    for (final j
        in (first['video'] as List? ?? const []).cast<Map<String, dynamic>>()) {
      items.add(TeacherVideoItem.fromVideo(j));
    }
    return items;
  }

  /// 印谱列表（index/imprint/list）。
  Future<List<Imprint>> imprintList() async {
    final data = await _api.postData(
      ApiEndpoints.imprintList,
      <String, dynamic>{'page': 1, 'limit': 50},
    ) as Map<String, dynamic>;
    final list = (data['list'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    return list.map(Imprint.fromJson).toList();
  }

  /// 印谱详情（index/roll/list）：印谱信息 + 卷列表。
  Future<ImprintDetail> imprintDetail(int imprintId) async {
    final data = await _api.postData(
      ApiEndpoints.imprintRolls,
      <String, dynamic>{'id': imprintId},
    ) as Map<String, dynamic>;
    final imprint = Map<String, dynamic>.from(
      data['imprint'] as Map? ?? const {},
    );
    final rolls = (data['roll'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    return ImprintDetail(
      title: imprint['title']?.toString() ?? '',
      cover: ApiImage.resolve(imprint['detail_cover']),
      synopsis: imprint['synopsis']?.toString() ?? '',
      rolls: rolls
          .map(
            (r) => ImprintRoll(
              id: int.tryParse('${r['id'] ?? 0}') ?? 0,
              title: r['title']?.toString() ?? '',
              cover: ApiImage.resolve(r['cover']),
            ),
          )
          .toList(),
    );
  }

  Future<List<TeacherVideo>> homeVideos({int page = 1, int limit = 20}) async {
    final data = await _api.postData(ApiEndpoints.homeVideo, <String, dynamic>{
      'page': page,
      'limit': limit,
    }) as Map<String, dynamic>;
    final list = (data['list'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    return list.map(TeacherVideo.fromJson).toList();
  }

  Future<VideoResult> wordVideo(String rubbingId, String wordsId) async {
    final data = await _api.postData(ApiEndpoints.videoPlay, <String, dynamic>{
      'rubbing_id': rubbingId,
      'words_id': wordsId,
    }) as Map<String, dynamic>;
    return VideoResult.fromData(data);
  }

  Future<DictResult> dictionary(String word, {int chirographyId = 1}) async {
    final data = await _api.postForm(ApiEndpoints.dictSearch, <String, String>{
      'chirographyId': '$chirographyId',
      'wordName': word,
      'firstSearch': '1',
    }) as Map<String, dynamic>;
    return DictResult.fromData(data);
  }

  /// 碑帖搜索：合并两个已验证匿名可用的列表，按标题/作者本地过滤。
  /// 不依赖需要账号或缺失参数的 searchTopic 接口。
  Future<List<Rubbing>> searchRubbings(String query) async {
    final q = query.trim();
    if (q.isEmpty) return const <Rubbing>[];
    final data = await _api.getData(
      ApiEndpoints.rubbingSearch,
      <String, dynamic>{'keyword': q, 'page': 1, 'limit': 50},
    ) as Map<String, dynamic>;
    final result = <Rubbing>[];
    for (final group
        in (data['result'] as List? ?? const []).cast<Map<String, dynamic>>()) {
      for (final item
          in (group['rubbing_list'] as List? ?? const [])
              .cast<Map<String, dynamic>>()) {
        result.add(Rubbing.fromJson(item));
      }
    }
    return result;
  }

  /// 单字大字详情（拼音/异体/释义）。
  Future<DictResult> wordDetail(String word) => dictionary(word);

  /// Pinyin for several characters, used for sorting a rubbing's word grid.
  /// Requests run a few at a time and results are cached per character.
  Future<Map<String, String>> pinyinFor(Iterable<String> words) async {
    final unique = words.toSet().where((w) => w.isNotEmpty);
    final out = <String, String>{};
    final pending = <String>[];
    for (final w in unique) {
      final cached = DataCache.pinyin[w];
      if (cached != null) {
        out[w] = cached;
      } else {
        pending.add(w);
      }
    }
    const concurrency = 4;
    var index = 0;
    Future<void> worker() async {
      while (index < pending.length) {
        final w = pending[index++];
        try {
          final d = await dictionary(w);
          final py = d.pinyin.split(RegExp(r'[、,，\s]+')).first;
          if (py.isNotEmpty) {
            DataCache.pinyin[w] = py;
            out[w] = py;
          }
        } catch (_) {
          // Leave this character unsorted; the grid stays usable.
        }
      }
    }

    await Future.wait(<Future<void>>[
      for (var i = 0; i < concurrency; i++) worker(),
    ]);
    return out;
  }

  /// 整帖多页图：aenterRubbings（需 uid=1、equipment=1，匿名可用）。
  /// 返回 pData 里的每一页（sort 从 1 开始）。
  Future<List<RubbingPageImage>> rubbingPages(int rubbingId) async {
    final cached = DataCache.pages[rubbingId];
    if (cached != null) return cached;
    final data = await _api.postData(
      ApiEndpoints.rubbingPages,
      <String, dynamic>{'rubbing_id': rubbingId, 'equipment': '1', 'uid': '1'},
    ) as Map<String, dynamic>;
    final rl = Map<String, dynamic>.from(
      data['rubbing_list'] as Map? ?? const {},
    );
    final domain =
        data['resource_domain']?.toString() ??
        rl['resource_domain']?.toString();
    DataCache.text[rubbingId] = <String, String>{
      'original': stripHtml((rl['original'] ?? '').toString()),
      'introduce': stripHtml((rl['introduce'] ?? '').toString()),
    };
    final list = (rl['pData'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    final pages =
        list.map((j) => RubbingPageImage.fromJson(j, domain: domain)).toList()
          ..sort((a, b) => a.sort.compareTo(b.sort));
    DataCache.pages[rubbingId] = pages;
    return pages;
  }

  /// 每页字坐标（agetWordCoords，匿名可用，需 uid=1）。
  /// 用于在整帖页图上叠加每个字的印刷体对照（释文开关）。
  Future<List<PageWords>> wordCoords(int rubbingId) async {
    final cached = DataCache.coords[rubbingId];
    if (cached != null) return cached;
    final data = await _api.postData(ApiEndpoints.wordCoords, <String, dynamic>{
      'rubbing_id': rubbingId,
      'uid': '1',
    }) as List<dynamic>;
    final list = data
        .cast<Map<String, dynamic>>()
        .map(PageWords.fromJson)
        .toList();
    DataCache.coords[rubbingId] = list;
    return list;
  }

  /// 整帖页图 URL：featured 接口返回的是「页图」（带批注的整帖页），
  /// 若找不到则退回 detail 的封面原图。
  Future<String> pageImage(int rubbingId) async {
    final cached = DataCache.pageImage[rubbingId];
    if (cached != null) return cached;
    try {
      final list = await featured(page: 1, limit: 100);
      for (final r in list) {
        if (r.id == rubbingId && r.pic.isNotEmpty) {
          final url = ApiClient.imageUrl(r.pic).split('?').first;
          DataCache.pageImage[rubbingId] = url;
          return url;
        }
      }
    } catch (_) {}
    final detail = await rubbingDetail(rubbingId);
    return ApiClient.imageUrl(detail.info.pic).split('?').first;
  }

  /// 释文：原文 + 简介。
  Future<Map<String, String>> rubbingText(int rubbingId) async {
    final cached = DataCache.text[rubbingId];
    if (cached != null) return cached;
    try {
      final data = await _api.postData(
        ApiEndpoints.rubbingDetail,
        <String, dynamic>{'rubbing_id': rubbingId},
      ) as Map<String, dynamic>;
      final info = Map<String, dynamic>.from(
        data['rubbing_info'] as Map? ?? const {},
      );
      final result = <String, String>{
        'original': stripHtml((info['original'] ?? '').toString()),
        'introduce': stripHtml((info['introduce'] ?? '').toString()),
      };
      if (result['original']!.isNotEmpty || result['introduce']!.isNotEmpty) {
        DataCache.text[rubbingId] = result;
      }
      return result;
    } catch (_) {
      // Do not cache a failed request; the caller may retry later.
      return <String, String>{'original': '', 'introduce': ''};
    }
  }

  Future<List<String>> hotWords({int type = 2}) async {
    final data = await _api.postData(
      ApiEndpoints.dictSearchTop(type),
    ) as Map<String, dynamic>;
    return (data['top'] as List? ?? const []).map((e) => e.toString()).toList();
  }
}

/// 进程内数据缓存：整帖页图 / 单字 / 字坐标在本次 App 运行期间只拉一次。
/// 只要不离开 App 就不会再重复请求（用户要求：留在界面内不要再重载）。
class DataCache {
  static final Map<int, List<RubbingPageImage>> pages =
      <int, List<RubbingPageImage>>{};
  static final Map<int, List<WordItem>> words = <int, List<WordItem>>{};
  static final Map<int, List<PageWords>> coords = <int, List<PageWords>>{};
  static final Map<int, Map<String, String>> text =
      <int, Map<String, String>>{};
  static final Map<int, String> pageImage = <int, String>{};
  static final Map<int, String> covers = <int, String>{};
  static final Map<int, Rubbing> meta = <int, Rubbing>{};
  static final Map<String, String> pinyin = <String, String>{};
}
