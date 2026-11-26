#!/usr/bin/env bash
# Builds the Flutter web app on Vercel, whose build image has no Flutter SDK.
#
# Required Vercel environment variables (Project → Settings → Environment
# Variables): SUPABASE_URL and SUPABASE_ANON_KEY (the anon *public* key,
# never the service_role key). They are written to .env, which the app
# bundles as an asset and reads at startup; .env itself is gitignored.
set -euo pipefail

FLUTTER_VERSION="${FLUTTER_VERSION:-3.44.7}"

: "${SUPABASE_URL:?Set SUPABASE_URL in Vercel → Settings → Environment Variables}"
: "${SUPABASE_ANON_KEY:?Set SUPABASE_ANON_KEY in Vercel → Settings → Environment Variables}"

if [ ! -x flutter/bin/flutter ]; then
  git clone https://github.com/flutter/flutter.git --depth 1 --branch "$FLUTTER_VERSION" flutter
fi
export PATH="$PWD/flutter/bin:$PATH"

printf 'SUPABASE_URL=%s\nSUPABASE_ANON_KEY=%s\n' "$SUPABASE_URL" "$SUPABASE_ANON_KEY" > .env

flutter config --no-analytics --enable-web
flutter --version
flutter pub get
flutter build web --release
