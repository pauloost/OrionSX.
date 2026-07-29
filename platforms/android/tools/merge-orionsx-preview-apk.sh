#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APK_4K="${1:?uso: merge-orionsx-preview-apk.sh APK_4K APK_16K APK_SAIDA}"
APK_16K="${2:?uso: merge-orionsx-preview-apk.sh APK_4K APK_16K APK_SAIDA}"
OUTPUT_APK="${3:?uso: merge-orionsx-preview-apk.sh APK_4K APK_16K APK_SAIDA}"

EXPECTED_APPLICATION_ID="${ORIONSX_APPLICATION_ID:-com.orionsx.preview}"
SIGNING_KEY="${ORIONSX_SIGNING_KEY:-}"
SIGNING_CERT="${ORIONSX_SIGNING_CERT:-}"
SDK_ROOT="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-}}"

fail() {
    echo "FALHA: $*" >&2
    exit 1
}

find_build_tool() {
    local tool="$1"
    find "$SDK_ROOT/build-tools" -mindepth 2 -maxdepth 3 -type f -name "$tool" -perm -u+x |
        sort -V |
        tail -n 1
}

[[ -f "$APK_4K" ]] || fail "APK 4K ausente: $APK_4K"
[[ -f "$APK_16K" ]] || fail "APK 16K ausente: $APK_16K"
[[ -n "$SDK_ROOT" && -d "$SDK_ROOT/build-tools" ]] ||
    fail "ANDROID_SDK_ROOT/ANDROID_HOME não aponta para um SDK válido"
[[ -f "$SIGNING_KEY" ]] || fail "defina ORIONSX_SIGNING_KEY para uma chave PKCS#8 de QA"
[[ -f "$SIGNING_CERT" ]] || fail "defina ORIONSX_SIGNING_CERT para o certificado X.509 de QA"

AAPT2="$(find_build_tool aapt2)"
APKSIGNER="$(find_build_tool apksigner)"
ZIPALIGN="$(find_build_tool zipalign)"
[[ -x "$AAPT2" && -x "$APKSIGNER" && -x "$ZIPALIGN" ]] ||
    fail "aapt2/apksigner/zipalign não encontrados"

package_of() {
    local badging
    badging="$("$AAPT2" dump badging "$1")"
    sed -n "s/^package: name='\\([^']*\\)'.*/\\1/p" <<<"$badging"
}

version_of() {
    local badging
    badging="$("$AAPT2" dump badging "$1")"
    sed -n "s/^package:.*versionCode='\\([^']*\\)'.*versionName='\\([^']*\\)'.*/\\1|\\2/p" <<<"$badging"
}

PACKAGE_4K="$(package_of "$APK_4K")"
PACKAGE_16K="$(package_of "$APK_16K")"
VERSION_4K="$(version_of "$APK_4K")"
VERSION_16K="$(version_of "$APK_16K")"

[[ "$PACKAGE_4K" == "$EXPECTED_APPLICATION_ID" ]] ||
    fail "pacote 4K inesperado: $PACKAGE_4K"
[[ "$PACKAGE_16K" == "$PACKAGE_4K" ]] || fail "pacotes 4K/16K diferentes"
[[ "$VERSION_16K" == "$VERSION_4K" ]] || fail "versões 4K/16K diferentes"
unzip -l "$APK_4K" "lib/arm64-v8a/libemucore_4k.so" >/dev/null ||
    fail "libemucore_4k.so ausente"
unzip -l "$APK_16K" "lib/arm64-v8a/libemucore_16k.so" >/dev/null ||
    fail "libemucore_16k.so ausente"

TMP_ROOT="${TMPDIR:-/tmp}"
WORK_DIR="$(mktemp -d "$TMP_ROOT/orionsx-merge.XXXXXX")"
cleanup() {
    case "$WORK_DIR" in
        "$TMP_ROOT"/orionsx-merge.*) rm -rf -- "$WORK_DIR" ;;
        *) echo "AVISO: diretório temporário inesperado não removido: $WORK_DIR" >&2 ;;
    esac
}
trap cleanup EXIT

mkdir -p "$WORK_DIR/lib-stage/lib/arm64-v8a" "$(dirname "$OUTPUT_APK")"
unzip -p "$APK_4K" lib/arm64-v8a/libemucore_4k.so \
    >"$WORK_DIR/lib-stage/lib/arm64-v8a/libemucore_4k.so"
unzip -p "$APK_16K" lib/arm64-v8a/libemucore_16k.so \
    >"$WORK_DIR/lib-stage/lib/arm64-v8a/libemucore_16k.so"

cp -f "$APK_4K" "$WORK_DIR/orionsx-unsigned.apk"
zip -qd "$WORK_DIR/orionsx-unsigned.apk" "META-INF/*" >/dev/null 2>&1 || true
zip -qd "$WORK_DIR/orionsx-unsigned.apk" \
    "lib/arm64-v8a/libemucore_4k.so" \
    "lib/arm64-v8a/libemucore_16k.so" >/dev/null 2>&1 || true
(
    cd "$WORK_DIR/lib-stage"
    zip -qr -0 "$WORK_DIR/orionsx-unsigned.apk" lib
)

"$ZIPALIGN" -f -P 16 4 \
    "$WORK_DIR/orionsx-unsigned.apk" \
    "$WORK_DIR/orionsx-aligned.apk"
"$APKSIGNER" sign \
    --key "$SIGNING_KEY" \
    --cert "$SIGNING_CERT" \
    --out "$OUTPUT_APK" \
    "$WORK_DIR/orionsx-aligned.apk"

"$APKSIGNER" verify --verbose "$OUTPUT_APK" >/dev/null
"$ZIPALIGN" -c -P 16 4 "$OUTPUT_APK" >/dev/null
unzip -l "$OUTPUT_APK" "lib/arm64-v8a/libemucore_4k.so" >/dev/null ||
    fail "core 4K sumiu após a mesclagem"
unzip -l "$OUTPUT_APK" "lib/arm64-v8a/libemucore_16k.so" >/dev/null ||
    fail "core 16K sumiu após a mesclagem"

PERMISSIONS="$("$AAPT2" dump permissions "$OUTPUT_APK")"
if grep -Fq "android.permission.REQUEST_INSTALL_PACKAGES" <<<"$PERMISSIONS"; then
    fail "permissão de instalar pacotes vazou para o preview"
fi
if [[ "${ORIONSX_ALLOW_ALL_FILES:-false}" != "true" ]] &&
    grep -Fq "android.permission.MANAGE_EXTERNAL_STORAGE" <<<"$PERMISSIONS"; then
    fail "MANAGE_EXTERNAL_STORAGE vazou para o preview de armazenamento restrito"
fi

echo "APK OrionSX universal criado: $OUTPUT_APK"
echo "Pacote/versão: $PACKAGE_4K $VERSION_4K"
sha256sum "$OUTPUT_APK"
