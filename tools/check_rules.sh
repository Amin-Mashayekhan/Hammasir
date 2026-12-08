#!/usr/bin/env bash
# Rules of this repository that a compiler does not check. Run from anywhere:
#   bash tools/check_rules.sh
# CI runs it on every change. Each rule names its reason; see CLAUDE.md.

set -u
cd "$(dirname "$0")/.."

failed=0
fail() {
  echo "RULE BROKEN: $1"
  shift
  printf '  %s\n' "$@"
  failed=1
}

SOURCES="packages/lm_core/lib packages/lm_app/lib app/lib"

# 1. Time is read in one place, so every rule about time can be tested with
#    a clock the test controls.
hits=$(grep -rnE 'DateTime\.now\(|Stopwatch\(' $SOURCES \
  | grep -v '^packages/lm_app/lib/src/platform/clock.dart:' || true)
[ -n "$hits" ] && fail "the clock is read outside platform/clock.dart" "$hits"

# 2. Randomness is handed in from the runner, so keys come from the system's
#    generator and tests are repeatable.
hits=$(grep -rnE '(^|[^A-Za-z_])Random(\.secure)?\(' $SOURCES \
  | grep -v '^app/lib/platform/device_services.dart:' || true)
[ -n "$hits" ] && fail "a random generator is made outside app/lib/platform/device_services.dart" "$hits"

# 3. The core is pure Dart: no Flutter, no files, no network.
hits=$(grep -rnE "import '(dart:(io|ui|html|js_interop)|package:(flutter|http|web)/)" packages/lm_core/lib || true)
[ -n "$hits" ] && fail "lm_core imports something that is not pure Dart" "$hits"

# 4. The app library holds no plugin: its tests must run on any machine.
hits=$(grep -rnE "import '(dart:(io|html|js_interop)|package:(geolocator|maplibre|flutter_secure_storage|web_socket_channel|url_launcher|path_provider|web)/)" packages/lm_app/lib || true)
[ -n "$hits" ] && fail "lm_app imports a plugin or a platform library" "$hits"

# 5. Positions are never read in the background without the user's own
#    visible notification.
hits=$(grep -rn 'ACCESS_BACKGROUND_LOCATION' app/android packages app/lib \
  --include='*.xml' --include='*.dart' --include='*.kts' --include='*.gradle' \
  | grep -v '/build/' || true)
[ -n "$hits" ] && fail "the background location permission is declared" "$hits"

hits=$(grep -rn 'UIBackgroundModes' app/ios/Runner/Info.plist || true)
[ -n "$hits" ] && fail "iOS background modes are declared; decide and record that first" "$hits"

# 6. The network uses of the app are a closed list (CLAUDE.md).
allowed='^(tiles\.openfreemap\.org|openfreemap\.org|photon\.komoot\.io|nominatim\.openstreetmap\.org|www\.openstreetmap\.org)$'
hosts=$(grep -rhoE '(https?|wss?)://[A-Za-z0-9._-]+' \
    $(find $SOURCES -name '*.dart' -not -path '*/testing/*' -not -path '*/l10n/gen/*') \
    app/web/index.html \
  | sed -E 's#^[a-z]+://##' | sort -u | grep -vE '^\.?$' | grep -vE "$allowed" || true)
[ -n "$hosts" ] && fail "a host outside the closed list appears in the source" "$hosts"

# 7. Services whose terms forbid this use, and libraries that need a paid
#    licence for release builds.
hits=$(grep -rn 'tile\.openstreetmap\.org' $SOURCES app/web --include='*.dart' --include='*.html' --include='*.js' || true)
[ -n "$hits" ] && fail "the OpenStreetMap tile servers are used" "$hits"
hits=$(grep -rn 'flutter_background_geolocation' pubspec.yaml app/pubspec.yaml packages/*/pubspec.yaml || true)
[ -n "$hits" ] && fail "a library with a paid release licence is a dependency" "$hits"

# 8. No secret in the repository.
hits=$(git ls-files 2>/dev/null | grep -E '\.(jks|keystore|p12|pem)$|(^|/)key\.properties$|(^|/)\.dev\.vars$' || true)
[ -n "$hits" ] && fail "a key or secret file is tracked" "$hits"

# 9. The version is written once for the app and once for the code that
#    sends it; they must agree (a test in lm_app checks the same).
app_version=$(grep -E '^version:' app/pubspec.yaml | sed -E 's/version: *([0-9.]+).*/\1/')
code_version=$(grep -E "static const String version = '" packages/lm_app/lib/src/config.dart | sed -E "s/.*'([0-9.]+)'.*/\1/")
[ "$app_version" != "$code_version" ] && fail "versions differ" "app/pubspec.yaml: $app_version" "config.dart: $code_version"

if [ "$failed" -eq 0 ]; then
  echo "All repository rules hold."
fi
exit "$failed"
