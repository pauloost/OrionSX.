#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GRADLE="$ROOT_DIR/gradlew"
OUTPUT_DIR="${1:-$ROOT_DIR/app/build/outputs/orionsx-cores}"

APPLICATION_ID="${ORIONSX_APPLICATION_ID:-com.orionsx.preview}"
VERSION_CODE="${ORIONSX_VERSION_CODE:-1001}"
VERSION_NAME="${ORIONSX_VERSION_NAME:-0.1.0-alpha.1}"
# The preview defaults to the scoped-storage flavor. It is sideloadable like any
# APK but does not request MANAGE_EXTERNAL_STORAGE; BIOS and game folders are
# selected through Android's document APIs. Set ORIONSX_FLAVOR=Github only for
# an explicit all-files QA build.
FLAVOR="${ORIONSX_FLAVOR:-Play}"
FLAVOR_LC="$(printf '%s' "$FLAVOR" | tr '[:upper:]' '[:lower:]')"
BUILT_APK="$ROOT_DIR/app/build/outputs/apk/$FLAVOR_LC/release/app-$FLAVOR_LC-release.apk"

fail() {
    echo "FALHA: $*" >&2
    exit 1
}

[[ -x "$GRADLE" ]] || fail "Gradle wrapper ausente: $GRADLE"
[[ "$APPLICATION_ID" =~ ^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z][a-zA-Z0-9_]*)+$ ]] ||
    fail "applicationId inválido: $APPLICATION_ID"
[[ "$VERSION_CODE" =~ ^[1-9][0-9]*$ ]] || fail "versionCode inválido: $VERSION_CODE"

for dep in \
    "$ROOT_DIR/app/src/main/cpp/3rdparty/shaderc/third_party/glslang" \
    "$ROOT_DIR/app/src/main/cpp/3rdparty/shaderc/third_party/spirv-tools"; do
    [[ -d "$dep" ]] || fail "dependência shaderc ausente; execute utils/git-sync-deps"
done

mkdir -p "$OUTPUT_DIR"

build_core() {
    local page_size="$1"
    local library_name="$2"
    local destination="$OUTPUT_DIR/orionsx-$library_name.apk"

    echo "== Compilando $library_name (página $page_size) =="
    "$GRADLE" -p "$ROOT_DIR" :app:cleanCxx
    "$GRADLE" -p "$ROOT_DIR" ":app:assemble${FLAVOR}Release" \
        -Parmsx2.applicationId="$APPLICATION_ID" \
        -Parmsx2.versionCode="$VERSION_CODE" \
        -Parmsx2.versionName="$VERSION_NAME" \
        -Parmsx2.hostPageSize="$page_size" \
        -Parmsx2.nativeLibName="$library_name" \
        -Parmsx2.pgo=none \
        --stacktrace

    [[ -f "$BUILT_APK" ]] || fail "Gradle não produziu $BUILT_APK"
    unzip -l "$BUILT_APK" "lib/arm64-v8a/lib${library_name}.so" >/dev/null ||
        fail "lib${library_name}.so ausente em $BUILT_APK"
    cp -f "$BUILT_APK" "$destination"
    sha256sum "$destination"
}

build_core 0x1000 emucore_4k
build_core 0x4000 emucore_16k

echo "Núcleos OrionSX prontos em: $OUTPUT_DIR"
