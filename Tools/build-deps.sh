#!/bin/zsh
# Compiles the local workspace libraries in ../ as pure Embedded Swift into .build/embedded/<platform>
# Usage: Tools/build-deps.sh [macos|ios]
set -euo pipefail
setopt extendedglob

target_os=${1:-macos}
root=${0:A:h:h}
ws=${root:h}

TC_DEFAULT="/Users/typealias/Library/Developer/Toolchains/swift-DEVELOPMENT-SNAPSHOT-2026-08-21-a.xctoolchain/usr"
if [[ -x "$TC_DEFAULT/bin/swiftc" ]]; then
    TC="$TC_DEFAULT"
else
    TC="$(dirname "$(dirname "$(which swiftc)")")"
fi
swiftc="$TC/bin/swiftc"
clang="$TC/bin/clang"

if [[ "$target_os" == "ios" ]]; then
    export SDKROOT="/Applications/Xcode.app/Contents/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk"
    triple="arm64-apple-ios27.0"
    cpu_flags=(-Xfrontend -target-cpu -Xfrontend apple-a15)
    clang_target=(-target arm64-apple-ios27.0 -mcpu=apple-a15 -isysroot "$SDKROOT")
else
    export SDKROOT="/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
    triple="arm64-apple-macos27.0"
    cpu_flags=()
    clang_target=(-target arm64-apple-macos27.0 -isysroot "$SDKROOT")
fi

out="$root/.build/embedded/$target_os"
mkdir -p "$out"

flags=(
    -target "$triple"
    "${cpu_flags[@]}"
    -sdk "$SDKROOT"
    -O -wmo
    -swift-version 6
    -enable-experimental-feature Embedded
    -enable-experimental-feature Lifetimes
    -enable-experimental-feature SafeInteropWrappers
    -strict-memory-safety
    -Xfrontend -sil-verify-none
    -I "$out"
    -I "$ws/swift-simd/Sources/CMatrix"
    -I "$ws/swift-parallel/Sources/CParallel"
)

# C helper for LoomSystem (needed only for host/system runtime)
if [[ ! -f "$out/CLoomSystem.o" || "$ws/loom/Sources/CLoomSystem/sound.c" -nt "$out/CLoomSystem.o" ]]; then
    "$clang" "${clang_target[@]}" -O2 -Wall -Werror -I "$ws/loom/Sources/CLoomSystem/include" \
        -c "$ws/loom/Sources/CLoomSystem/sound.c" -o "$out/CLoomSystem.o"
    print "CLoomSystem ($target_os): ok"
fi

# Ordered list of local workspace modules (strictly from ../ in this workspace)
packages=(
    "swift-simd:SIMDKit"
    "swift-simd:MatrixKit"
    "swift-parallel:Parallel"
    "swift-color:ColorKit"
    "swift-curves:CurveKit"
    "swift-locale:LocaleKit"
    "swift-gpu:GPU"
    "swift-cg:Raster"
    "swift-cg:CG"
    "swift-cg:PackedBits"
    "swift-cg:ByteCodecs"
    "swift-cg:ImageCodecs"
    "swift-media:MediaBits"
    "swift-media:Movies"
    "swift-media:Film"
    "swift-media:Sound"
    "swift-font:FontCore"
    "swift-font:FontUnicode"
    "swift-font:FontPhrases"
    "swift-font:FontParser"
    "swift-font:FontShaper"
    "swift-font:FontHinting"
    "swift-font:FontGraphics"
    "swift-font:FontLayout"
    "swift-font:FontDrawing"
    "swift-symbols:VectorSymbols"
    "swift-ca:Timing"
)

isOld=0
for entry in "${packages[@]}"; do
    pkg="${entry%%:*}"
    m="${entry#*:}"
    srcdir="$ws/$pkg/Sources/$m"
    files=("$srcdir"/**/*.swift)
    newest=("$srcdir"/**/*.swift(om[1]))
    if [[ $isOld == 0 && -f "$out/$m.o" && "$out/$m.o" -nt "$newest" && "$out/$m.o" -nt "$swiftc" ]]; then
        continue
    fi
    isOld=1
    extra=(-package-name "${pkg//-/_}")
    if [[ "$m" == "FontPhrases" ]]; then
        # Stage a build-local copy to avoid an upstream Swift 6.5-dev +assertions SILGen bug
        # when a nested closure captures a `borrowing InlineArray` generic parameter.
        local_patch="$out/patched_FontPhrases"
        mkdir -p "$local_patch"
        cp "$srcdir"/*.swift "$local_patch/"
        python3 - "$local_patch/PhraseModel.swift" << 'PY'
import sys
p = sys.argv[1]
s = open(p).read()
old = """            func letter(_ k: UInt64) -> UInt32 {
                let index = Int(truncatingIfNeeded: e &>> (16 &+ 14 &* k)) & 0x3FFF
                return index == 0 ? 0 : alphabet[index &- 1]
            }
            weights.append(Weight(Feature(rawValue: UInt8(truncatingIfNeeded: e &>> 58))!, SIMD3(letter(0), letter(1), letter(2)),"""
new = """            let i0 = Int(truncatingIfNeeded: e &>> 16) & 0x3FFF
            let i1 = Int(truncatingIfNeeded: e &>> 30) & 0x3FFF
            let i2 = Int(truncatingIfNeeded: e &>> 44) & 0x3FFF
            let l0: UInt32 = i0 == 0 ? 0 : alphabet[i0 &- 1]
            let l1: UInt32 = i1 == 0 ? 0 : alphabet[i1 &- 1]
            let l2: UInt32 = i2 == 0 ? 0 : alphabet[i2 &- 1]
            weights.append(Weight(Feature(rawValue: UInt8(truncatingIfNeeded: e &>> 58))!, SIMD3(l0, l1, l2),"""
if old in s:
    open(p, "w").write(s.replace(old, new, 1))
PY
        files=("$local_patch"/*.swift)
        extra+=(-Onone)
    fi
    if "$swiftc" "${flags[@]}" "${extra[@]}" -parse-as-library -suppress-warnings \
        -module-name "$m" -emit-module -emit-module-path "$out/$m.swiftmodule" \
        -emit-object -o "$out/$m.o" "${files[@]}" 2> "$out/log"; then
        print "$m ($target_os): ok"
    else
        print "$m ($target_os): FAILED"
        head -30 "$out/log"
        exit 1
    fi
done

loom_own=(
    -package-name Loom
    -enable-upcoming-feature InternalImportsByDefault
    -enable-upcoming-feature NonisolatedNonsendingByDefault
    -I "$ws/loom/Sources/CLoomSystem/include"
)

for m in LoomFoundation LoomFlow LoomLayout LoomLight Loom LoomGPU LoomAgents LoomViews LoomCharts LoomDocuments LoomSystem; do
    srcdir="$ws/loom/Sources/$m"
    files=("$srcdir"/**/*.swift)
    newest=("$srcdir"/**/*.swift(om[1]))
    if [[ $isOld == 0 && -f "$out/$m.o" && "$out/$m.o" -nt "$newest" && "$out/$m.o" -nt "$swiftc" ]]; then
        continue
    fi
    isOld=1
    mode=()
    if [[ $m == Loom(Views|Charts|Documents) ]]; then
        # The snapshot toolchain's embedded _Concurrency omits MainActor; Swift 5 mode preserves
        # Embedded Swift + strict memory safety while allowing LoomViews' main-thread Scope state.
        mode=(-swift-version 5)
    fi
    if "$swiftc" "${flags[@]}" "${loom_own[@]}" "${mode[@]}" -parse-as-library -suppress-warnings \
        -module-name "$m" -emit-module -emit-module-path "$out/$m.swiftmodule" \
        -emit-object -o "$out/$m.o" "${files[@]}" 2> "$out/log"; then
        print "$m ($target_os): ok"
    else
        print "$m ($target_os): FAILED"
        head -40 "$out/log"
        exit 1
    fi
done
print "All workspace Embedded Swift dependencies built for $target_os!"
