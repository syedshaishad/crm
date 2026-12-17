/// Entry point for the CRM core: picks the Rust/FFI implementation on native
/// platforms and the HTTP implementation on the web (dart:ffi does not exist
/// in browsers), and re-exports the shared contract.
library;

import 'core_api.dart';
import 'session_io.dart' if (dart.library.js_interop) 'session_web.dart' as impl;

export 'core_api.dart';

/// Open a session against [baseUrl] (normalized by the implementation).
/// Throws [StateError] when the address is unusable.
CoreApi openCore(String baseUrl) => impl.openCore(baseUrl);
