#!/usr/bin/env bash
# One-time developer setup for the CRM mobile app on macOS.
# Installs what is missing; safe to re-run. Xcode itself must come from the
# App Store (and be opened once to accept its license).
set -euo pipefail

echo "== Xcode =="
if ! xcode-select -p >/dev/null 2>&1; then
  xcode-select --install || true
fi
if [[ ! -d /Applications/Xcode.app ]]; then
  echo "!! Install Xcode from the App Store, open it once, then re-run this script."
fi

echo "== Homebrew =="
if ! command -v brew >/dev/null; then
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi

echo "== Flutter =="
if ! command -v flutter >/dev/null; then
  brew install --cask flutter
fi

echo "== Rust =="
if ! command -v cargo >/dev/null; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
  # shellcheck disable=SC1091
  source "$HOME/.cargo/env"
fi
rustup target add aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios

echo "== CocoaPods =="
if ! command -v pod >/dev/null; then
  brew install cocoapods
fi

echo "== flutter doctor =="
flutter doctor || true

cat <<'EOF'

Next:
  1. cd mobile/rust && ./build_ios.sh
  2. Link the library in Xcode (see mobile/README.md, "iOS on a Mac")
  3. cd mobile/app && flutter run -d ios
EOF
