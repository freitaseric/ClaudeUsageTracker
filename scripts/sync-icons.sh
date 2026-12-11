#!/bin/bash
# Sincroniza docs/assets/app-icon.svg e docs/assets/og-image.svg para PNGs do app macOS e SEO.
set -euo pipefail

cd "$(dirname "$0")/.."

ICON_SVG="docs/assets/app-icon.svg"
OG_SVG="docs/assets/og-image.svg"
ICONSET_DIR="ClaudeUsageTracker/Assets.xcassets/AppIcon.appiconset"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

render_svg() {
  local src="$1"
  local width="$2"
  local height="$3"
  local out="$4"

  if command -v rsvg-convert >/dev/null 2>&1; then
    rsvg-convert -w "${width}" -h "${height}" "${src}" -o "${out}"
  elif command -v resvg >/dev/null 2>&1; then
    resvg -w "${width}" -h "${height}" "${src}" "${out}"
  else
    local base
    base="$(basename "${src}")"
    local size="${width}"
    if [ "${height}" -gt "${width}" ]; then
      size="${height}"
    fi
    qlmanage -t -s "${size}" -o "${TMP_DIR}" "${src}" >/dev/null 2>&1
    local generated="${TMP_DIR}/${base}.png"
    if [ ! -f "${generated}" ]; then
      echo "Erro: qlmanage não gerou ${generated}. Instale librsvg (brew install librsvg) e rode novamente." >&2
      exit 1
    fi
    if [ "${width}" -eq "${height}" ]; then
      sips -z "${height}" "${width}" "${generated}" --out "${out}" >/dev/null
    else
      sips -c "${height}" "${width}" "${generated}" --out "${out}" >/dev/null
    fi
  fi
}

echo "Gerando mestre 1024x1024 a partir de ${ICON_SVG}..."
MASTER_ICON="${TMP_DIR}/icon-1024.png"
render_svg "${ICON_SVG}" 1024 1024 "${MASTER_ICON}"

echo "Atualizando ${ICONSET_DIR}..."
sips -z 16 16     "${MASTER_ICON}" --out "${ICONSET_DIR}/16.png" >/dev/null
sips -z 32 32     "${MASTER_ICON}" --out "${ICONSET_DIR}/16@2x.png" >/dev/null
sips -z 32 32     "${MASTER_ICON}" --out "${ICONSET_DIR}/32.png" >/dev/null
sips -z 64 64     "${MASTER_ICON}" --out "${ICONSET_DIR}/32@2x.png" >/dev/null
sips -z 128 128   "${MASTER_ICON}" --out "${ICONSET_DIR}/128.png" >/dev/null
sips -z 256 256   "${MASTER_ICON}" --out "${ICONSET_DIR}/128@2x.png" >/dev/null
sips -z 256 256   "${MASTER_ICON}" --out "${ICONSET_DIR}/256.png" >/dev/null
sips -z 512 512   "${MASTER_ICON}" --out "${ICONSET_DIR}/256@2x.png" >/dev/null
sips -z 512 512   "${MASTER_ICON}" --out "${ICONSET_DIR}/512.png" >/dev/null
cp "${MASTER_ICON}"                      "${ICONSET_DIR}/512@2x.png"

echo "Gerando ícones e cartão social para SEO em docs/assets/..."
sips -z 180 180   "${MASTER_ICON}" --out "docs/assets/apple-touch-icon.png" >/dev/null
render_svg "${OG_SVG}" 1200 630 "docs/assets/og-image.png"

echo "Concluído! Todos os PNGs de AppIcon.appiconset e docs/assets/ foram atualizados."
