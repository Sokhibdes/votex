#!/bin/zsh
# Dvigatel (TinyASR) kodi va modellarini yuklab oladi. Bir marta ishlatiladi, taxminan 80 MB.
set -euo pipefail
cd "${0:A:h}/.."
COMMIT=fcb04d3b46fde69a6f73461a75567f94d613f0f9
if [[ ! -d vendor/tinyasr/src ]]; then
  mkdir -p vendor
  git clone --filter=blob:none --no-checkout https://github.com/dkaraush/tinyasr.git vendor/tinyasr
  git -C vendor/tinyasr sparse-checkout set --no-cone '/*' '!/models' '!/web' '!/benchmark.html'
  git -C vendor/tinyasr checkout --quiet $COMMIT
fi
mkdir -p models
for f in uz.tzf en-ru-uk.tzf silero_vad.onnx; do
  [[ -f models/$f ]] && continue
  echo "Yuklanmoqda: $f"
  if curl -fsSL "https://raw.githubusercontent.com/dkaraush/tinyasr/$COMMIT/models/$f.gz" -o "models/$f.gz"; then gunzip -f "models/$f.gz"
  else curl -fsSL "https://raw.githubusercontent.com/dkaraush/tinyasr/$COMMIT/models/$f" -o "models/$f"; fi
done
echo "Tayyor."
