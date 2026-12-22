import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// Hand-written bindings for the Rust core's C ABI (see rust/src/lib.rs).
/// Every call returns a heap JSON string we must free with `crm_string_free`.
class CoreBindings {
  final DynamicLibrary _lib;

  CoreBindings._(this._lib);

  /// Load the Rust core for the current platform. The native library ships
  /// with the app (jniLibs on Android, a framework on iOS, next to the exe
  /// on desktop).
  factory CoreBindings.open() => CoreBindings._(_open());

  static DynamicLibrary _open() {
    if (Platform.isAndroid) return DynamicLibrary.open('libcrm_core.so');
    if (Platform.isIOS) return DynamicLibrary.process();
    if (Platform.isMacOS) return DynamicLibrary.open('libcrm_core.dylib');
    if (Platform.isWindows) return DynamicLibrary.open('crm_core.dll');
    return DynamicLibrary.open('libcrm_core.so');
  }

  late final Pointer<Utf8> Function() coreVersion =
      _lib.lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>('crm_core_version');

  late final Pointer<Utf8> Function(Pointer<Utf8>) normalizeUrl =
      _lib.lookupFunction<Pointer<Utf8> Function(Pointer<Utf8>), Pointer<Utf8> Function(Pointer<Utf8>)>('crm_normalize_url');

  late final Pointer<Void> Function(Pointer<Utf8>) sessionNew =
      _lib.lookupFunction<Pointer<Void> Function(Pointer<Utf8>), Pointer<Void> Function(Pointer<Utf8>)>('crm_session_new');

  late final void Function(Pointer<Void>) sessionFree =
      _lib.lookupFunction<Void Function(Pointer<Void>), void Function(Pointer<Void>)>('crm_session_free');

  late final Pointer<Utf8> Function(Pointer<Void>) sessionBaseUrl =
      _lib.lookupFunction<Pointer<Utf8> Function(Pointer<Void>), Pointer<Utf8> Function(Pointer<Void>)>('crm_session_base_url');

  late final Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>) setToken =
      _lib.lookupFunction<Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>), Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>)>('crm_set_token');

  late final Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>) login =
      _lib.lookupFunction<Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>), Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>)>('crm_login');

  late final Pointer<Utf8> Function(Pointer<Void>) logout =
      _lib.lookupFunction<Pointer<Utf8> Function(Pointer<Void>), Pointer<Utf8> Function(Pointer<Void>)>('crm_logout');

  late final Pointer<Utf8> Function(Pointer<Void>) me =
      _lib.lookupFunction<Pointer<Utf8> Function(Pointer<Void>), Pointer<Utf8> Function(Pointer<Void>)>('crm_me');

  late final Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>) get =
      _lib.lookupFunction<Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>), Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>)>('crm_get');

  late final Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>) post =
      _lib.lookupFunction<Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>), Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>)>('crm_post');

  late final Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>) put =
      _lib.lookupFunction<Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>), Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>)>('crm_put');

  late final Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>) delete =
      _lib.lookupFunction<Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>), Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>)>('crm_delete');

  late final void Function(Pointer<Utf8>) stringFree =
      _lib.lookupFunction<Void Function(Pointer<Utf8>), void Function(Pointer<Utf8>)>('crm_string_free');

  /// Copy a returned C string into Dart and free the native side.
  String take(Pointer<Utf8> p) {
    if (p == nullptr) return '';
    final s = p.toDartString();
    stringFree(p);
    return s;
  }
}
