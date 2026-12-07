#!/usr/bin/env bash
# Rebrand automático: TikTok Flutter -> Shots., com.example.tiktok_flutter ->
# com.shotsbr.labs. Roda no início do workflow do GitHub Actions, direto no
# checkout do runner — não precisa editar nenhum arquivo manualmente, e o
# repositório em si continua do jeito que está (o rename só existe no build).
set -euo pipefail

OLD_DART_PACKAGE="tiktok_flutter"
NEW_DART_PACKAGE="shots"

OLD_APP_ID="com.example.tiktok_flutter"
NEW_APP_ID="com.shotsbr.labs"

OLD_DISPLAY_NAME="TikTok Flutter"
NEW_DISPLAY_NAME="Shots."

echo "== Rebrand: ${OLD_DART_PACKAGE} -> ${NEW_DART_PACKAGE} | ${OLD_APP_ID} -> ${NEW_APP_ID} =="

# 1. Nome do pacote Dart no pubspec.yaml (primeira linha "name: ...").
sed -i "s/^name: ${OLD_DART_PACKAGE}\$/name: ${NEW_DART_PACKAGE}/" pubspec.yaml

# 2. Todo import "package:tiktok_flutter/..." em qualquer arquivo .dart.
grep -rl "package:${OLD_DART_PACKAGE}/" lib/ 2>/dev/null | while read -r file; do
  sed -i "s/package:${OLD_DART_PACKAGE}\//package:${NEW_DART_PACKAGE}\//g" "$file"
done

# 3. Texto visível "TikTok Flutter" -> "Shots." nas telas (ex.: auth_screen.dart,
#    o texto do Share em actions_toolbar.dart). Note que isso NÃO bate com
#    "TikTokIcons" (sem espaço) nem com o texto solto "TikTok" em comentários,
#    porque o match é pela frase exata "TikTok Flutter", com espaço.
grep -rl "${OLD_DISPLAY_NAME}" lib/ 2>/dev/null | while read -r file; do
  sed -i "s/${OLD_DISPLAY_NAME}/${NEW_DISPLAY_NAME}/g" "$file"
done

# 4. applicationId e namespace no Gradle do Android.
ESCAPED_OLD_APP_ID="${OLD_APP_ID//./\\.}"
sed -i "s/${ESCAPED_OLD_APP_ID}/${NEW_APP_ID}/g" android/app/build.gradle

# 5. Rótulo do app (o nome que aparece embaixo do ícone no Android).
sed -i "s/android:label=\"${OLD_DART_PACKAGE}\"/android:label=\"${NEW_DISPLAY_NAME}\"/" \
  android/app/src/main/AndroidManifest.xml

# 6. Move a pasta do MainActivity.kt pro novo pacote e corrige a linha `package`.
OLD_KOTLIN_DIR="android/app/src/main/kotlin/$(echo "${OLD_APP_ID}" | tr '.' '/')"
NEW_KOTLIN_DIR="android/app/src/main/kotlin/$(echo "${NEW_APP_ID}" | tr '.' '/')"

if [ -d "${OLD_KOTLIN_DIR}" ]; then
  mkdir -p "$(dirname "${NEW_KOTLIN_DIR}")"
  mv "${OLD_KOTLIN_DIR}" "${NEW_KOTLIN_DIR}"
  sed -i "s/package ${OLD_APP_ID}/package ${NEW_APP_ID}/" "${NEW_KOTLIN_DIR}/MainActivity.kt"
fi

echo "== Rebrand concluído =="
