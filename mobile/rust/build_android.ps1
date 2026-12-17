# Cross-compiles the Rust core for Android (arm64) and copies the .so into
# the Flutter Android project, where gradle packages it into the APK.
#
# Requirements (all user-scope, no admin):
#   - rustup target add aarch64-linux-android
#   - Android SDK + NDK under $env:ANDROID_HOME (or ~\tools\android-sdk)
#   - MinGW gcc on PATH (host linker for build scripts; see README)
$ErrorActionPreference = 'Stop'
$api = 24 # minSdk of the Flutter project

$sdk = $env:ANDROID_HOME
if (-not $sdk) { $sdk = "$env:USERPROFILE\tools\android-sdk" }
$ndk = Get-ChildItem (Join-Path $sdk 'ndk') -Directory | Sort-Object Name -Descending | Select-Object -First 1
if (-not $ndk) { throw "Android NDK not found under $sdk\ndk - install it with sdkmanager" }
$bin = Join-Path $ndk.FullName 'toolchains\llvm\prebuilt\windows-x86_64\bin'
$clang = Join-Path $bin "aarch64-linux-android$api-clang.cmd"
if (-not (Test-Path $clang)) { throw "NDK clang wrapper not found: $clang" }

# Host toolchain for build scripts (ring compiles C).
$mingw = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter gcc.exe -ErrorAction SilentlyContinue | Select-Object -First 1
if ($mingw) { $env:Path = "$($mingw.Directory.FullName);$env:Path" }
$env:Path = "$env:USERPROFILE\.cargo\bin;$env:Path"

$env:CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER = $clang
$env:CC_aarch64_linux_android = $clang
$env:AR_aarch64_linux_android = Join-Path $bin 'llvm-ar.exe'

Write-Host "Using NDK $($ndk.Name), linker $clang"
cargo build --release --target aarch64-linux-android
if ($LASTEXITCODE -ne 0) { throw "cargo build failed" }

$dest = Join-Path $PSScriptRoot '..\app\android\app\src\main\jniLibs\arm64-v8a'
New-Item -ItemType Directory -Force $dest | Out-Null
Copy-Item (Join-Path $PSScriptRoot 'target\aarch64-linux-android\release\libcrm_core.so') $dest -Force
Write-Host "Copied libcrm_core.so to $dest"
