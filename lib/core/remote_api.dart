// SPDX-License-Identifier: GPL-3.0-or-later
//
// Single entry point for every third-party endpoint used by this app.
// No other file should hardcode a host, token algorithm, or endpoint path:
// import this file and use [ApiEndpoints] / [ApiClient] instead.

import 'native_config.dart' show NativeConfig;

export 'api_client.dart' show ApiClient, ApiException, ApiImage;

/// All remote endpoint paths, collected in one place.
/// Base host and CDN live in ApiClient; only relative paths are listed here.
abstract final class ApiEndpoints {
  // Index / discovery
  static String get featured => NativeConfig.instance.endpoint('featured');
  static String get homeVideo => NativeConfig.instance.endpoint('homeVideo');
  static String get homeTeacher =>
      NativeConfig.instance.endpoint('homeTeacher');
  static String get teacherDetail =>
      NativeConfig.instance.endpoint('teacherDetail');
  static String get rubbingDetail =>
      NativeConfig.instance.endpoint('rubbingDetail');
  static String get wordList => NativeConfig.instance.endpoint('wordList');
  static String get sortConfig => NativeConfig.instance.endpoint('sortConfig');
  static String get sortContent =>
      NativeConfig.instance.endpoint('sortContent');

  // Whole rubbing: pages + word coordinates
  static String get rubbingPages =>
      NativeConfig.instance.endpoint('rubbingPages');
  static String get wordCoords => NativeConfig.instance.endpoint('wordCoords');

  // Imprint (印谱)
  static String get imprintList =>
      NativeConfig.instance.endpoint('imprintList');
  static String get imprintRolls =>
      NativeConfig.instance.endpoint('imprintRolls');
  static String get imprintRollPages =>
      NativeConfig.instance.endpoint('imprintRollPages');

  // Author / dictionary metadata
  static String get authorGroups =>
      NativeConfig.instance.endpoint('authorGroups');
  static String get authorRubbings =>
      NativeConfig.instance.endpoint('authorRubbings');
  static String get radicalData =>
      NativeConfig.instance.endpoint('radicalData');
  static String get structureData =>
      NativeConfig.instance.endpoint('structureData');
  static String get singleList => NativeConfig.instance.endpoint('singleList');
  static String get videoPlay => NativeConfig.instance.endpoint('videoPlay');

  // Dictionary search service (different host path namespace)
  static String get dictSearch => NativeConfig.instance.endpoint('dictSearch');
  static String dictSearchTop(int type) => '$dictSearch/searchTop/$type';
  static String get rubbingSearch =>
      NativeConfig.instance.endpoint('rubbingSearch');
  static String get rubbingSearchSuggest =>
      NativeConfig.instance.endpoint('rubbingSearchSuggest');
}
