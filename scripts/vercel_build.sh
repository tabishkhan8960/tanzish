#!/usr/bin/env bash
# Builds the Flutter web app on Vercel, whose build image has no Flutter SDK.
#
# Supabase config: SUPABASE_URL / SUPABASE_ANON_KEY Vercel environment
# variables win if set; otherwise the defaults below are used. Both values
# are public by design (they ship inside the web app to every visitor; data
# is protected by Row Level Security), so committing them is safe. NEVER put
# the service_role key here or in Vercel; the build refuses to run with it.
set -euo pipefail

FLUTTER_VERSION="${FLUTTER_VERSION:-3.44.7}"

SUPABASE_URL="${SUPABASE_URL:-https://qbcdavvwlsisxcvaujfp.supabase.co}"
SUPABASE_ANON_KEY="${SUPABASE_ANON_KEY:-eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InFiY2RhdnZ3bHNpc3hjdmF1amZwIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODQ2MzEwMjcsImV4cCI6MjEwMDIwNzAyN30.DzYf4UX3txo5BCHKTS3niB2HJpwHY6Nka8YMBH_4wFc}"

# Refuse a service_role key: it bypasses all security and would be exposed
# to every visitor of the site.
payload="$(printf '%s' "$SUPABASE_ANON_KEY" | cut -d. -f2 | tr '_-' '/+')"
while [ $(( ${#payload} % 4 )) -ne 0 ]; do payload="${payload}="; done
if printf '%s' "$payload" | base64 -d 2>/dev/null | grep -q '"service_role"'; then
  echo "ERROR: SUPABASE_ANON_KEY is a service_role key. Use the anon public key." >&2
  exit 1
fi
echo "Supabase project: $SUPABASE_URL"

if [ ! -x flutter/bin/flutter ]; then
  git clone https://github.com/flutter/flutter.git --depth 1 --branch "$FLUTTER_VERSION" flutter
fi
export PATH="$PWD/flutter/bin:$PATH"

printf 'SUPABASE_URL=%s\nSUPABASE_ANON_KEY=%s\n' "$SUPABASE_URL" "$SUPABASE_ANON_KEY" > .env

flutter config --no-analytics --enable-web
flutter --version
flutter pub get

# --wasm: browsers with WebAssembly GC (Chrome, Edge, Firefox, new Safari)
# get the faster, smaller skwasm renderer; others fall back to JavaScript
# automatically. Config is compiled in (--dart-define) so the app does not
# have to download .env before it can start.
flutter build web --release --wasm \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY" \
  ${PUBLIC_SHOP_URL:+--dart-define=PUBLIC_SHOP_URL="$PUBLIC_SHOP_URL"}

# Fingerprint the big app files (main.dart.<hash>.js/.wasm/.mjs) so browsers
# can cache them for a year (see vercel.json); a new deploy gets new names.
cd build/web
for f in main.dart.js main.dart.wasm main.dart.mjs; do
  [ -f "$f" ] || continue
  hash="$(sha256sum "$f" | cut -c1-12)"
  ext="${f##*.}"
  hashed="main.dart.$hash.$ext"
  mv "$f" "$hashed"
  sed -i "s/\"$f\"/\"$hashed\"/g" flutter_bootstrap.js
  echo "$f -> $hashed"
done
cd - > /dev/null
