// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:ffi';
import 'dart:io' show Platform;

import 'api_ids.dart';

/// Dart FFI binding to the obfuscated native config store (libzsbtapi.so).
/// The library contains only XOR-encrypted bytes; no host/path/token strings
/// are present in the binary. This class is the *only* bridge to it.
class NativeConfig {
  NativeConfig._() {
    // The obfuscated config lives in neutrally-named native code: baked into
    // the Linux executable (CMake) and shipped as libf0.so on Android. No
    // plaintext strings exist in either binary.
    try {
      if (Platform.isAndroid) {
        _lib = DynamicLibrary.open('libf0.so');
      } else {
        _lib = DynamicLibrary.process();
      }
      _get = _lib!.lookupFunction<
          Pointer<Int8> Function(Int32),
          Pointer<Int8> Function(int)>('f0a1');
      _free = _lib!.lookupFunction<Void Function(Pointer<Void>),
          void Function(Pointer<Void>)>('f0b2');
    } catch (_) {
      _lib = null;
    }
  }

  static final NativeConfig instance = NativeConfig._();

  DynamicLibrary? _lib;
  late final Pointer<Int8> Function(int) _get;
  late final void Function(Pointer<Void>) _free;

  /// Look up a config value by numeric id. Returns '' when unavailable.
  String get(int id) {
    if (_lib == null) return '';
    final p = _get(id);
    if (p == nullptr) return '';
    final bytes = <int>[];
    var cursor = p;
    while (cursor.value != 0) {
      bytes.add(cursor.value);
      cursor += 1;
    }
    _free(p.cast<Void>());
    return String.fromCharCodes(bytes);
  }

  // Convenience getters keyed by generated ids.
  String get baseUrl => get(ApiIds.base_url);
  String get cdn => get(ApiIds.cdn);
  String get signSecret => get(ApiIds.sign_secret);
  String endpoint(String name) => get(_endpointIds[name] ?? -1);

  static const Map<String, int> _endpointIds = <String, int>{
    'featured': ApiIds.ep_featured,
    'homeVideo': ApiIds.ep_home_video,
    'homeTeacher': ApiIds.ep_home_teacher,
    'teacherDetail': ApiIds.ep_teacher_detail,
    'rubbingDetail': ApiIds.ep_rubbing_detail,
    'wordList': ApiIds.ep_word_list,
    'sortConfig': ApiIds.ep_sort_config,
    'sortContent': ApiIds.ep_sort_content,
    'rubbingPages': ApiIds.ep_rubbing_pages,
    'wordCoords': ApiIds.ep_word_coords,
    'imprintList': ApiIds.ep_imprint_list,
    'imprintRolls': ApiIds.ep_imprint_rolls,
    'imprintRollPages': ApiIds.ep_imprint_pages,
    'authorGroups': ApiIds.ep_author_groups,
    'authorRubbings': ApiIds.ep_author_rubbings,
    'radicalData': ApiIds.ep_radical_data,
    'structureData': ApiIds.ep_structure_data,
    'singleList': ApiIds.ep_single_list,
    'videoPlay': ApiIds.ep_video_play,
    'dictSearch': ApiIds.ep_dict_search,
    'rubbingSearch': ApiIds.ep_rubbing_search,
    'rubbingSuggest': ApiIds.ep_rubbing_suggest,
  };
}
