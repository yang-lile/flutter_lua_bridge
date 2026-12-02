#!/usr/bin/env bash
# Tests the published packages on the oldest SDK their pubspecs allow
# (Dart 3.13, Flutter 3.47). The workspace itself needs the SDK pinned in
# .fvmrc, so the three packages are copied out of it and resolved alone,
# against each other by path:
#
#   FLUTTER_CMD=/path/to/flutter-3.47/bin/flutter \
#   DART_CMD=/path/to/flutter-3.47/bin/dart ./tool/test_min_sdk.sh
#
# A Flutter release pins some packages (meta, for one), so a plain Dart
# resolution can succeed where an app cannot get the packages at all. The
# script therefore first resolves them in a Flutter package, with their
# real constraints. For the tests, dev dependencies are resolved without
# their lower bounds: they are not part of what a user of the packages
# gets. DART_CMD defaults to `dart` and FLUTTER_CMD to `flutter`.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
dart_cmd="${DART_CMD:-dart}"
flutter_cmd="${FLUTTER_CMD:-flutter}"
packages=(flutter_lua_bridge_codegen_annotation flutter_lua_bridge flutter_lua_bridge_codegen)

work="$(mktemp -d "${TMPDIR:-/tmp}/flb-min-sdk.XXXXXX")"
trap 'rm -rf "$work"' EXIT

$dart_cmd --version

for package in "${packages[@]}"; do
  mkdir -p "$work/$package"
  (cd "$root/packages/$package" && git ls-files -z | xargs -0 tar -cf - ) |
    tar -xf - -C "$work/$package"
  python3 - "$work/$package" "$package" "${packages[@]}" <<'PY'
import re, sys
directory, name, *packages = sys.argv[1:]
path = directory + '/pubspec.yaml'
text = open(path).read().replace('resolution: workspace\n', '')
head, separator, dev = text.partition('\ndev_dependencies:\n')
if separator:
    block, rest_separator, rest = dev.partition('\n\n')
    block = re.sub(r'^(  [a-z_]+): .+$', r'\1: any', block, flags=re.M)
    text = head + separator + block + rest_separator + rest
open(path, 'w').write(text)
overrides = [p for p in packages if p != name]
open(directory + '/pubspec_overrides.yaml', 'w').write(
    'dependency_overrides:\n'
    + ''.join(f'  {p}:\n    path: ../{p}\n' for p in overrides))
PY
done

echo "== resolution in a Flutter package"
mkdir -p "$work/consumer/lib"
{
  cat <<'YAML'
name: consumer
publish_to: none
environment:
  sdk: ">=3.13.0 <4.0.0"
dependencies:
  flutter:
    sdk: flutter
YAML
  for package in flutter_lua_bridge_codegen_annotation flutter_lua_bridge; do
    printf '  %s:\n    path: ../%s\n' "$package" "$package"
  done
  cat <<'YAML'
dev_dependencies:
  flutter_test:
    sdk: flutter
  build_runner: any
  flutter_lua_bridge_codegen:
    path: ../flutter_lua_bridge_codegen
YAML
} >"$work/consumer/pubspec.yaml"
# The copies still have their real constraints here; the overrides only
# say where the three packages are.
for package in "${packages[@]}"; do
  mv "$work/$package/pubspec.yaml" "$work/$package/pubspec.relaxed.yaml"
  (cd "$root/packages/$package" && sed '/^resolution: workspace$/d' pubspec.yaml) \
    >"$work/$package/pubspec.yaml"
done
{
  echo 'dependency_overrides:'
  for package in "${packages[@]}"; do
    printf '  %s:\n    path: ../%s\n' "$package" "$package"
  done
} >"$work/consumer/pubspec_overrides.yaml"
(cd "$work/consumer" && $flutter_cmd --suppress-analytics pub get)
for package in "${packages[@]}"; do
  mv "$work/$package/pubspec.relaxed.yaml" "$work/$package/pubspec.yaml"
done

for package in "${packages[@]}"; do
  echo "== $package"
  (
    cd "$work/$package"
    $dart_cmd --suppress-analytics pub get
    $dart_cmd --suppress-analytics analyze --fatal-warnings lib
    $dart_cmd --suppress-analytics test
  )
done
echo "Minimum SDK checks passed."
