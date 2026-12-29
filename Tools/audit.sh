#!/bin/zsh
# Pure Embedded Swift audit & verification for LinearLab:
# 1. Enforces ZERO Apple framework imports and ZERO unsafe code across all LinearLab sources.
# 2. Compiles local workspace dependencies + LinearAlgebraEngine + LinearLabUI as pure Embedded Swift
#    with -strict-memory-safety and -warnings-as-errors for BOTH macOS host AND iOS (arm64-apple-ios27.0).
# 3. Links and runs the pure Embedded Swift verification binary exercising all math + iPhone/iPad UI flows.
set -euo pipefail
setopt extendedglob

root=${0:A:h:h}
ws=${root:h}

TC_DEFAULT="/Users/typealias/Library/Developer/Toolchains/swift-DEVELOPMENT-SNAPSHOT-2026-08-21-a.xctoolchain/usr"
if [[ -x "$TC_DEFAULT/bin/swiftc" ]]; then
    TC="$TC_DEFAULT"
else
    TC="$(dirname "$(dirname "$(which swiftc)")")"
fi
swiftc="$TC/bin/swiftc"

print "=== 1. Auditing LinearLab sources (zero Apple frameworks, zero unsafe) ==="
apple_imports='^\s*(public\s+|internal\s+|private\s+|fileprivate\s+|package\s+)?import\s+(Foundation|UIKit|AppKit|SwiftUI|CoreGraphics|QuartzCore|Metal|Accelerate|CoreText|CoreFoundation|AVFoundation|AVFAudio|Darwin|simd|Combine|Observation|CoreAnimation|CoreImage|CoreMedia|Security|Network|Dispatch)\b'
if grep -rnE "$apple_imports" "$root/Sources"; then
    print "ERROR: Found forbidden Apple framework import!"
    exit 1
fi
print "Zero Apple framework imports: OK"

if sed 's,//.*,,' "$root"/Sources/**/*.swift | grep -nE '(^|[^a-zA-Z])(unsafe|@safe|@unchecked)([^a-zA-Z]|$)|Unsafe[A-Z][a-zA-Z]*Pointer'; then
    print "ERROR: Found forbidden unsafe construct!"
    exit 1
fi
print "Zero unsafe code: OK"

build_target() {
    local target_os=$1
    local triple sdk
    local -a cpu_flags
    if [[ "$target_os" == "ios" ]]; then
        sdk="/Applications/Xcode.app/Contents/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk"
        triple="arm64-apple-ios27.0"
        cpu_flags=(-Xfrontend -target-cpu -Xfrontend apple-a15)
    else
        sdk="/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
        triple="arm64-apple-macos27.0"
        cpu_flags=()
    fi

    zsh "$root/Tools/build-deps.sh" "$target_os"

    local out="$root/.build/embedded/$target_os"
    local flags=(
        -target "$triple"
        "${cpu_flags[@]}"
        -sdk "$sdk"
        -O -wmo
        -swift-version 6
        -enable-experimental-feature Embedded
        -enable-experimental-feature Lifetimes
        -enable-experimental-feature SafeInteropWrappers
        -strict-memory-safety
        -warnings-as-errors
        -Wwarning EmbeddedRestrictions
        -Xfrontend -sil-verify-none
        -enable-upcoming-feature InternalImportsByDefault
        -enable-upcoming-feature NonisolatedNonsendingByDefault
        -I "$out"
        -I "$ws/swift-simd/Sources/CMatrix"
        -I "$ws/swift-parallel/Sources/CParallel"
        -I "$ws/loom/Sources/CLoomSystem/include"
    )

    print "=== Building LinearAlgebraEngine ($target_os Embedded Swift) ==="
    local newest_eng=("$root"/Sources/LinearAlgebraEngine/*.swift(om[1]))
    if [[ ! -f "$out/LinearAlgebraEngine.o" || "$newest_eng" -nt "$out/LinearAlgebraEngine.o" ]]; then
        "$swiftc" "${flags[@]}" -parse-as-library \
            -module-name LinearAlgebraEngine \
            -emit-module -emit-module-path "$out/LinearAlgebraEngine.swiftmodule" \
            -emit-object -o "$out/LinearAlgebraEngine.o" \
            "$root"/Sources/LinearAlgebraEngine/*.swift
    fi
    print "LinearAlgebraEngine ($target_os): ok ($(stat -f %z "$out/LinearAlgebraEngine.o") bytes)"

    print "=== Building LinearLabUI ($target_os Embedded Swift) ==="
    local newest_ui=("$root"/Sources/LinearLabUI/*.swift(om[1]))
    if [[ ! -f "$out/LinearLabUI.o" || "$newest_ui" -nt "$out/LinearLabUI.o" || "$out/LinearAlgebraEngine.o" -nt "$out/LinearLabUI.o" ]]; then
        "$swiftc" "${flags[@]}" -default-isolation MainActor -parse-as-library \
            -module-name LinearLabUI \
            -emit-module -emit-module-path "$out/LinearLabUI.swiftmodule" \
            -emit-object -o "$out/LinearLabUI.o" \
            "$root"/Sources/LinearLabUI/*.swift
    fi
    print "LinearLabUI ($target_os): ok ($(stat -f %z "$out/LinearLabUI.o") bytes)"
}

mode=${1:-all}

if [[ "$mode" == "macos" || "$mode" == "all" ]]; then
    build_target macos
    out="$root/.build/embedded/macos"
    sdk="/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
    print "=== Compiling & Linking LinearLabEmbedded (pure Embedded Swift host verifier) ==="
    if [[ ! -f "$out/LinearLabEmbedded.o" || "$root/Sources/LinearLabEmbedded/Main.swift" -nt "$out/LinearLabEmbedded.o" || "$out/LinearLabUI.o" -nt "$out/LinearLabEmbedded.o" ]]; then
        "$swiftc" \
            -target arm64-apple-macos27.0 -sdk "$sdk" -Onone -wmo -swift-version 6 \
            -enable-experimental-feature Embedded -enable-experimental-feature Lifetimes -enable-experimental-feature SafeInteropWrappers \
            -strict-memory-safety -warnings-as-errors -Wwarning EmbeddedRestrictions -Xfrontend -sil-verify-none -default-isolation MainActor \
            -enable-upcoming-feature InternalImportsByDefault -enable-upcoming-feature NonisolatedNonsendingByDefault \
            -I "$out" -I "$ws/swift-simd/Sources/CMatrix" -I "$ws/swift-parallel/Sources/CParallel" -I "$ws/loom/Sources/CLoomSystem/include" \
            -parse-as-library -module-name LinearLabEmbedded \
            -emit-object -o "$out/LinearLabEmbedded.o" \
            "$root/Sources/LinearLabEmbedded/Main.swift"
    fi
    "$TC/bin/clang" \
        -target arm64-apple-macos27.0 -isysroot "$sdk" \
        -fuse-ld=/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/ld \
        "$out"/*.o \
        "$TC/lib/swift/embedded/arm64-apple-macos/libswift_Concurrency.a" \
        "$TC/lib/swift/embedded/arm64-apple-macos/libswift_ConcurrencyDefaultExecutor.a" \
        "$TC/lib/swift/embedded/arm64-apple-macos/libswiftEmbeddedPlatformMultiThreadedDarwin.a" \
        "$TC/lib/swift/embedded/arm64-apple-macos/libswiftUnicodeDataTables.a" \
        -Wl,-dead_strip -Wl,-dead_strip_dylibs \
        -lc++ \
        -framework AudioToolbox -framework CoreAudio \
        -o "$out/LinearLabEmbedded"

    print "=== Running LinearLabEmbedded ==="
    "$out/LinearLabEmbedded" /System/Library/Fonts/Supplemental/Arial.ttf
    print "LinearLabEmbedded binary size: $(stat -f %z "$out/LinearLabEmbedded") bytes"
    print "Linked dylibs:"
    "$TC/bin/llvm-objdump" --macho --dylibs-used "$out/LinearLabEmbedded"
fi

if [[ "$mode" == "ios" || "$mode" == "all" ]]; then
    build_target ios
fi

print "=== LinearLab Embedded Swift Audit Complete ==="
