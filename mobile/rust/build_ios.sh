#!/usr/bin/env bash
# Builds the Rust core for iOS and drops static libraries next to the Xcode
# project. Run on macOS (Xcode command line tools installed).
#
# Outputs (linked into Runner, see README "iOS on a Mac"):
#   ios/Runner/libcrm_core_device.a   arm64 device
#   ios/Runner/libcrm_core_sim.a      universal simulator (arm64 + x86_64)
set -euo pipefail
cd "$(dirname "$0")"

rustup target add aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios

cargo build --release --target aarch64-apple-ios
cargo build --release --target aarch64-apple-ios-sim
cargo build --release --target x86_64-apple-ios

DEVICE=target/aarch64-apple-ios/release/libcrm_core.a
SIM_ARM=target/aarch64-apple-ios-sim/release/libcrm_core.a
SIM_X64=target/x86_64-apple-ios/release/libcrm_core.a

DEST="../app/ios/Runner"
mkdir -p "$DEST"
lipo -create -output "$DEST/libcrm_core_device.a" "$DEVICE"
lipo -create -output "$DEST/libcrm_core_sim.a" "$SIM_ARM" "$SIM_X64"

echo "Built:"
echo "  $DEST/libcrm_core_device.a"
echo "  $DEST/libcrm_core_sim.a"
