# CRM Mobile

Native mobile client for a self-hosted CRM server: **Flutter UI + Rust core**.

The customer enters their own server address (for example `https://crm.example.com`),
signs in with the same email/password they use on the web app, and the app keeps
the returned API token in the device keychain. Nothing talks to a central
service: every request goes to the customer's server.

## Layout

```
mobile/
├── rust/                  Rust core (cdylib/staticlib)
│   └── src/
│       ├── lib.rs         C ABI exported to Dart (JSON envelopes)
│       ├── api.rs         HTTP session: login/logout/get/post, URL normalize
│       └── models.rs      Typed auth/profile payloads
└── app/                   Flutter app
    ├── lib/
    │   ├── main.dart      Entry point + splash/login/home gate
    │   ├── core/
    │   │   ├── bridge.dart     dart:ffi bindings for the C ABI
    │   │   ├── session.dart    RustCore (isolate-backed) + CoreApi interface
    │   │   ├── models.dart     Client/Invoice/Task/User/Page models
    │   │   ├── auth_store.dart Keychain persistence (memory store for tests)
    │   │   └── app_state.dart  Session state (restore/sign in/out, API calls)
    │   └── ui/            Login, dashboard, clients, invoices, tasks screens
    └── test/              Widget + unit tests against a fake core
```

## Architecture

- **Rust owns the network and the logic.** URL normalization, HTTP with rustls,
  bearer tokens, JSON parsing and error mapping all happen in `crm_core`.
  Requests are synchronous on the Rust side.
- **Flutter owns the pixels and storage.** The UI never builds HTTP requests;
  it calls `CoreApi` (implemented by `RustCore` over FFI) and stores the token
  with `flutter_secure_storage`.
- **FFI calls run off the UI isolate.** `RustCore` serializes calls per session
  and executes each one in a short-lived isolate (`Isolate.run`), so a slow
  server never freezes the UI. The bridge is JSON over a tiny C ABI, which keeps
  the ABI stable without a codegen step.
- **Offline cache.** GET responses for the dashboard, first pages of the
  registers and opened records are cached in secure storage (scoped per
  server+user, bounded FIFO). When the network fails, the last good response
  is served flagged *stale* (amber banner on dashboard/lists/details); auth
  errors never fall back. Any successful write or sign-out clears the cache.
- **Web preview.** Browsers have no `dart:ffi`, so on the web the app uses
  `session_web.dart` (plain `http` calls with the same JSON envelope) behind a
  conditional import. The Rust core remains the real path on Android, iOS and
  desktop; the preview exists to click through the UI in Chrome.

### Server side

The app signs in through `POST /api/v1/login` (added to the CRM's `routes/api.php`):

| Endpoint | Auth | Purpose |
| --- | --- | --- |
| `GET /api/v1/server` | public | Handshake: product marker, name, version |
| `POST /api/v1/login` | public (throttled) | Email + password (+ 2FA code) → Sanctum token |
| `GET /api/v1/me` | token | Current user + module levels |
| `POST /api/v1/logout` | token | Revokes this device's token |

Two-factor accounts must send `code` (authenticator code or a recovery code).
The token is a normal Sanctum token, so it can be revoked from the CRM's
settings like any other API token.

## Building

### Rust core

```powershell
cd rust
cargo test
cargo build --release
```

Windows note: this project builds with the GNU Rust toolchain
(`rustup default stable-x86_64-pc-windows-gnu`) plus MinGW-w64 (`gcc` on PATH),
because no MSVC build tools were available.

- Windows desktop: copy `target/release/crm_core.dll` next to the app executable.
- Android: cross-compile for the device ABIs and drop the `.so` files into
  `app/android/app/src/main/jniLibs/<abi>/libcrm_core.so`, e.g.
  ```powershell
  rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android
  # with the Android NDK toolchain set up:
  cargo build --release --target aarch64-linux-android
  ```
- iOS/macOS: build the static library (`libcrm_core.a`) for the target
  architectures and link it from the Xcode project; `DynamicLibrary.process()`
  resolves the symbols at runtime.

### Android build (verified on Windows, user-scope, no admin)

Everything lives under `%USERPROFILE%\tools` (JDK + SDK/NDK) so no installer
or admin rights are needed:

```powershell
# 1. JDK and Android SDK (once)
#    JDK 17 zip from Adoptium -> ~\tools\jdk
#    commandline-tools  -> ~\tools\android-sdk\cmdline-tools\latest
#    sdkmanager "platform-tools" "platforms;android-36" "build-tools;36.0.0" "ndk;28.2.13676358"

# 2. Rust core for the phone (arm64)
rustup target add aarch64-linux-android
cd rust
.\build_android.ps1          # compiles + copies libcrm_core.so into jniLibs

# 3. The APK
$env:JAVA_HOME    = "$env:USERPROFILE\tools\jdk"
$env:ANDROID_HOME = "$env:USERPROFILE\tools\android-sdk"
cd app
flutter build apk --release   # -> build\app\outputs\flutter-apk\app-release.apk
```

`build_android.ps1` uses the NDK's clang wrapper as the Rust linker and
requires MinGW `gcc` on PATH for host build scripts (see Rust section above).
Only `arm64-v8a` is built; add `armv7-linux-androideabi`/`x86_64-linux-android`
targets and repeat for older or emulated devices.

### iOS on a Mac

The Dart side already picks `DynamicLibrary.process()` on iOS, so the Rust core
just has to be linked into the Runner binary.

1. **Get the project on the Mac**: `git clone https://github.com/syedshaishad/crm.git`
   (or `scp -r` from this machine), then `cd mobile`.
2. **Toolchain**: run `./setup_macos.sh` - it installs Flutter, Rust (with the
   iOS targets) and CocoaPods via Homebrew where missing. Xcode itself comes
   from the App Store (+ `xcode-select --install`), opened once to accept.
3. **Build the Rust core**: `cd rust && ./build_ios.sh` - creates
   `app/ios/Runner/libcrm_core_device.a` and `libcrm_core_sim.a`.
4. **Link it in Xcode** (`ios/Runner.xcworkspace`, target Runner):
   - Build Phases → + → New Run Script Phase (before "Embed Frameworks"),
     with:
     ```bash
     if [[ "$SDK_NAME" == *simulator* ]]; then
       cp "${SRCROOT}/Runner/libcrm_core_sim.a" "${BUILT_PRODUCTS_DIR}/libcrm_core.a"
     else
       cp "${SRCROOT}/Runner/libcrm_core_device.a" "${BUILT_PRODUCTS_DIR}/libcrm_core.a"
     fi
     ```
   - Build Settings → Other Linker Flags → add
     `-force_load $(BUILT_PRODUCTS_DIR)/libcrm_core.a`
     (required: nothing references the Rust symbols at link time, Dart resolves
     them at runtime, so the linker would otherwise strip them).
   - Signing & Capabilities → pick your Team for device builds
     (the simulator needs no signing).
5. **Run**: `cd app && flutter run -d ios` (or `flutter build ipa` for a
   distributable).

### Driving the Mac from this Windows machine (optional)

I can work on the Mac over SSH if you enable it:

1. On the Mac: System Settings → General → Sharing → **Remote Login** on.
2. Paste this public key into `~/.ssh/authorized_keys` on the Mac (create the
   folder with `mkdir -p ~/.ssh && chmod 700 ~/.ssh`):

   ```
   ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHz5gA/4Qht1jNbV2M3QCQnHOfDbb+KrsPSsbhYmS80q opencode-windows-to-mac
   ```

3. Tell me the Mac's username and IP/hostname (e.g. `ssh syed@192.168.1.120`).

Then I can install the toolchain, build and verify iOS from here - though Xcode
itself still has to be installed/interactively signed in by you.

### Flutter app

```powershell
cd app
flutter pub get
flutter test
flutter run -d windows      # or an Android/iOS device
```

## What the first version covers

- Server login (address + credentials, 2FA prompt, error messages), session
  restore from the keychain, sign out.
- Dashboard: user/server card, register counts, recent invoices.
- Clients: searchable register, client detail with money summary and invoices.
- Invoices: status filter, invoice detail with items and totals.
- Tasks: status filter, task detail with "move to next status"/"mark done"
  when the user has full Work permission.
