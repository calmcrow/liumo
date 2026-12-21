// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:ffi';
import 'dart:io' show Platform;

import 'package:ffi/ffi.dart';

import 'api_ids.dart';

/// Dart FFI binding to the XOR-obfuscated native config store.
/// This hides readable literals from casual string scans, not from static
/// analysis. The class is the only bridge to the native configuration table.
class NativeConfig {
  NativeConfig._() {
    // The obfuscated config lives in neutrally-named native code: baked into
    // the Linux executable (CMake) and shipped as libf0.so on Android. No
    // readable plaintext literals are not embedded in either binary.
    try {
      if (Platform.isAndroid) {
        _lib = DynamicLibrary.open('libf0.so');
      } else {
        _lib = DynamicLibrary.process();
      }
      _get = _lib!
          .lookupFunction<
            Pointer<Utf8> Function(Int32),
            Pointer<Utf8> Function(int)
          >('f0a1');
      _free = _lib!
          .lookupFunction<
            Void Function(Pointer<Void>),
            void Function(Pointer<Void>)
          >('f0b2');
    } catch (_) {
      _lib = null;
    }
  }

  static final NativeConfig instance = NativeConfig._();

  DynamicLibrary? _lib;
  late final Pointer<Utf8> Function(int) _get;
  late final void Function(Pointer<Void>) _free;

  /// Look up a config value by numeric id. Returns '' when unavailable.
  String get(int id) {
    if (_lib == null) return '';
    final value = _get(id);
    if (value == nullptr) return '';
    try {
      return value.toDartString();
    } finally {
      _free(value.cast<Void>());
    }
  }

  // Convenience getters keyed by generated ids.
  String get baseUrl => get(ApiIds.baseUrl);
  String get cdn => get(ApiIds.cdn);
  String get signSecret => get(ApiIds.signSecret);
  String endpoint(String name) => get(_endpointIds[name] ?? -1);

  static const Map<String, int> _endpointIds = <String, int>{
    'featured': ApiIds.epFeatured,
    'homeVideo': ApiIds.epHomeVideo,
    'homeTeacher': ApiIds.epHomeTeacher,
    'teacherDetail': ApiIds.epTeacherDetail,
    'rubbingDetail': ApiIds.epRubbingDetail,
    'wordList': ApiIds.epWordList,
    'sortConfig': ApiIds.epSortConfig,
    'sortContent': ApiIds.epSortContent,
    'rubbingPages': ApiIds.epRubbingPages,
    'wordCoords': ApiIds.epWordCoords,
    'imprintList': ApiIds.epImprintList,
    'imprintRolls': ApiIds.epImprintRolls,
    'imprintRollPages': ApiIds.epImprintPages,
    'authorGroups': ApiIds.epAuthorGroups,
    'authorRubbings': ApiIds.epAuthorRubbings,
    'radicalData': ApiIds.epRadicalData,
    'structureData': ApiIds.epStructureData,
    'singleList': ApiIds.epSingleList,
    'videoPlay': ApiIds.epVideoPlay,
    'dictSearch': ApiIds.epDictSearch,
    'rubbingSearch': ApiIds.epRubbingSearch,
    'rubbingSuggest': ApiIds.epRubbingSuggest,
  };
}
