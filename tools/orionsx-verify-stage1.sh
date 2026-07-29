#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
LOCK_FILE="$REPO_ROOT/platforms/android/orionsx-toolchain.lock"
APK_PATH="${1:-}"

fail() {
    echo "FALHA: $*" >&2
    exit 1
}

pass() {
    echo "OK: $*"
}

lock_value() {
    local key="$1"
    awk -F= -v wanted="$key" '$1 == wanted { sub(/^[^=]*=/, ""); print; exit }' "$LOCK_FILE"
}

require_file() {
    [[ -f "$1" ]] || fail "arquivo ausente: $1"
}

require_contains() {
    local file="$1"
    local text="$2"
    grep -Fq "$text" "$file" || fail "$file não contém: $text"
}

require_file "$LOCK_FILE"

EXPECTED_COMMIT="$(lock_value UPSTREAM_COMMIT)"
CURRENT_COMMIT="$(git -C "$REPO_ROOT" rev-parse HEAD)"
git -C "$REPO_ROOT" cat-file -e "$EXPECTED_COMMIT^{commit}" 2>/dev/null ||
    fail "commit-base não existe no repositório: $EXPECTED_COMMIT"
git -C "$REPO_ROOT" merge-base --is-ancestor "$EXPECTED_COMMIT" "$CURRENT_COMMIT" ||
    fail "HEAD $CURRENT_COMMIT não deriva da base fixada $EXPECTED_COMMIT"
pass "histórico deriva do commit-base fixado $EXPECTED_COMMIT"

WRAPPER="$REPO_ROOT/platforms/android/gradle/wrapper/gradle-wrapper.properties"
VERSIONS="$REPO_ROOT/platforms/android/gradle/libs.versions.toml"
APP_GRADLE="$REPO_ROOT/platforms/android/app/build.gradle.kts"
DAEMON_JVM="$REPO_ROOT/platforms/android/gradle/gradle-daemon-jvm.properties"
RUST_TOOLCHAIN="$REPO_ROOT/platforms/android/rust-toolchain.toml"
WORKFLOW="$REPO_ROOT/.github/workflows/build-all.yml"
PREVIEW_WORKFLOW="$REPO_ROOT/.github/workflows/orionsx-android-preview.yml"
GITHUB_MANIFEST="$REPO_ROOT/platforms/android/app/src/github/AndroidManifest.xml"
APP_NAME="$REPO_ROOT/platforms/android/app/src/main/res/values/strings.xml"
ICON="$REPO_ROOT/platforms/android/app/src/main/res/drawable-nodpi/orionsx_icon_art.webp"

require_contains "$WRAPPER" "gradle-$(lock_value GRADLE)-bin.zip"
require_contains "$WRAPPER" "distributionSha256Sum=$(lock_value GRADLE_DISTRIBUTION_SHA256)"
require_contains "$VERSIONS" "kotlin = \"$(lock_value KOTLIN_PLUGIN)\""
require_contains "$VERSIONS" "agp = \"$(lock_value ANDROID_GRADLE_PLUGIN)\""
require_contains "$APP_GRADLE" "compileSdk = $(lock_value ANDROID_COMPILE_SDK)"
require_contains "$APP_GRADLE" "minSdk = $(lock_value ANDROID_MIN_SDK)"
require_contains "$APP_GRADLE" "targetSdk = $(lock_value ANDROID_TARGET_SDK)"
require_contains "$APP_GRADLE" "abiFilters.add(\"$(lock_value ANDROID_ABI)\")"
require_contains "$APP_GRADLE" "orElse(\"$(lock_value ORIONSX_PREVIEW_APPLICATION_ID)\")"
require_contains "$APP_GRADLE" "?: $(lock_value ORIONSX_PREVIEW_VERSION_CODE)"
require_contains "$APP_GRADLE" "?: \"$(lock_value ORIONSX_PREVIEW_VERSION_NAME)\""
require_contains "$APP_GRADLE" "$(lock_value UPSTREAM_COMMIT)"
require_contains "$APP_GRADLE" "version = \"$(lock_value ANDROID_CMAKE)\""
require_contains "$DAEMON_JVM" "toolchainVersion=21"
require_contains "$RUST_TOOLCHAIN" "channel = \"$(lock_value RUST)\""
require_contains "$RUST_TOOLCHAIN" "targets = [\"$(lock_value RUST_ANDROID_TARGET)\"]"
require_contains "$WORKFLOW" "\"ndk;$(lock_value ANDROID_NDK)\""
require_contains "$WORKFLOW" "\"cmake;$(lock_value ANDROID_CMAKE)\""
require_contains "$WORKFLOW" "rustup toolchain install $(lock_value RUST)"
require_contains "$PREVIEW_WORKFLOW" "ORIONSX_APPLICATION_ID: $(lock_value ORIONSX_PREVIEW_APPLICATION_ID)"
require_contains "$PREVIEW_WORKFLOW" "ORIONSX_VERSION_CODE: \"$(lock_value ORIONSX_PREVIEW_VERSION_CODE)\""
require_contains "$PREVIEW_WORKFLOW" "ORIONSX_VERSION_NAME: $(lock_value ORIONSX_PREVIEW_VERSION_NAME)"
require_contains "$PREVIEW_WORKFLOW" "ORIONSX_FLAVOR: $(lock_value ORIONSX_PREVIEW_FLAVOR)"
require_contains "$PREVIEW_WORKFLOW" "\"ndk;$(lock_value ANDROID_NDK)\""
require_contains "$PREVIEW_WORKFLOW" "\"cmake;$(lock_value ANDROID_CMAKE)\""
require_contains "$PREVIEW_WORKFLOW" "rustup toolchain install $(lock_value RUST)"
require_contains "$APP_NAME" "<string name=\"app_name\">OrionSX</string>"
if grep -Fq '<uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES"' "$GITHUB_MANIFEST"; then
    fail "manifesto GitHub ainda declara REQUEST_INSTALL_PACKAGES"
fi
ICON_SHA256="$(sha256sum "$ICON" | awk '{print $1}')"
[[ "$ICON_SHA256" == "$(lock_value ORIONSX_ICON_SHA256)" ]] ||
    fail "ícone OrionSX difere do checksum fixado"
pass "contrato Gradle/Kotlin/SDK/NDK/CMake/identidade consistente"

if [[ -z "$APK_PATH" ]]; then
    echo "INFO: contrato de fonte validado; informe um APK como primeiro argumento para validar o pacote."
    exit 0
fi

[[ -f "$APK_PATH" ]] || fail "APK não encontrado: $APK_PATH"

SDK_ROOT="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-}}"
if [[ -z "$SDK_ROOT" ]]; then
    SDK_ROOT="$(cd "$REPO_ROOT/.." && pwd)/.toolchains/android-sdk"
fi

BUILD_TOOLS="$(lock_value ANDROID_BUILD_TOOLS)"
BT_ROOT="$SDK_ROOT/build-tools/$BUILD_TOOLS"
if [[ -x "$BT_ROOT/aapt2" ]]; then
    AAPT2="$BT_ROOT/aapt2"
    APKSIGNER="$BT_ROOT/apksigner"
    ZIPALIGN="$BT_ROOT/zipalign"
elif [[ -x "$BT_ROOT/android-37.0/aapt2" ]]; then
    # Android command-line tools 22 uses a versioned payload subdirectory.
    AAPT2="$BT_ROOT/android-37.0/aapt2"
    APKSIGNER="$BT_ROOT/android-37.0/apksigner"
    ZIPALIGN="$BT_ROOT/android-37.0/zipalign"
else
    fail "Build Tools $BUILD_TOOLS não encontrado em $BT_ROOT"
fi

"$APKSIGNER" verify --verbose "$APK_PATH" >/dev/null
"$ZIPALIGN" -c -P 16 4 "$APK_PATH" >/dev/null
BADGING="$("$AAPT2" dump badging "$APK_PATH")"

grep -Fq "minSdkVersion:'$(lock_value ANDROID_MIN_SDK)'" <<<"$BADGING" ||
    fail "minSdk inesperado"
grep -Fq "targetSdkVersion:'$(lock_value ANDROID_TARGET_SDK)'" <<<"$BADGING" ||
    fail "targetSdk inesperado"
grep -Fq "native-code: '$(lock_value ANDROID_ABI)'" <<<"$BADGING" ||
    fail "ABI ARM64 ausente ou APK contém ABI não esperada"
unzip -l "$APK_PATH" "lib/arm64-v8a/libemucore_4k.so" >/dev/null ||
    fail "núcleo nativo ARM64 4K ausente"

pass "assinatura APK válida"
pass "ZIP alinhado para páginas de 16 KiB"
pass "manifesto e núcleo nativo ARM64 válidos"
sha256sum "$APK_PATH"
