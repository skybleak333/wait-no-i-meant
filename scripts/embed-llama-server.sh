#!/bin/sh
# Кладёт llama-server и его библиотеки в Contents/Helpers и подписывает их той же подписью, что и приложение.
set -eu
SRC="${PROJECT_DIR}/Vendor/llama-server"
DST="${TARGET_BUILD_DIR}/${CONTENTS_FOLDER_PATH}/Helpers/llama-server"
rm -rf "$DST"
mkdir -p "$DST"
cp "$SRC/llama-server" "$DST/"
# Лицензии — не код, им место в Resources: в Helpers codesign требует подписи у каждого файла.
mkdir -p "${TARGET_BUILD_DIR}/${CONTENTS_FOLDER_PATH}/Resources/Licenses"
cp "$SRC/LICENSE" "${TARGET_BUILD_DIR}/${CONTENTS_FOLDER_PATH}/Resources/Licenses/llama.cpp-LICENSE.txt"
cp "$SRC/libllama-server-impl.dylib" "$DST/"
for lib in libllama-common.1 libmtmd.1 libllama.1 libggml.1 libggml-base.1 libggml-cpu.1 libggml-blas.1 libggml-metal.1 libggml-rpc.1; do
  cp -L "$SRC/$lib.dylib" "$DST/$lib.dylib"
done
IDENTITY="${EXPANDED_CODE_SIGN_IDENTITY:--}"
# При ad-hoc подписи hardened runtime запрещает загрузить соседние библиотеки (нет общего Team ID): сервер не стартует.
RUNTIME="--options runtime"
[ "$IDENTITY" = "-" ] && RUNTIME=""
for file in "$DST"/*.dylib "$DST/llama-server"; do
  # shellcheck disable=SC2086
  codesign --force $RUNTIME --timestamp=none --sign "$IDENTITY" "$file"
done
