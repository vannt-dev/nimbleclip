#!/bin/bash
# Packs build/ios/iphoneos/Runner.app (flutter build ios --release
# --no-codesign) into an unsigned .ipa in build/ios-ipa, after checking what
# can be checked without running it.

set -euo pipefail

app=build/ios/iphoneos/Runner.app
extension="$app/PlugIns/Share Extension.appex"
out=build/ios-ipa

name="$(sed -n 's/^version: *\([0-9.]*\)+\([0-9]*\).*/\1/p' pubspec.yaml)"
number="$(sed -n 's/^version: *\([0-9.]*\)+\([0-9]*\).*/\2/p' pubspec.yaml)"

fail() {
  echo "$1" >&2
  exit 1
}

plist() {
  /usr/libexec/PlistBuddy -c "Print :$2" "$1/Info.plist"
}

test -d "$extension" || fail 'The Share Extension is missing.'

for bundle in "$app" "$extension"; do
  test "$(plist "$bundle" CFBundleShortVersionString)" = "$name" ||
    fail "$bundle has version $(plist "$bundle" CFBundleShortVersionString), not $name."
  test "$(plist "$bundle" CFBundleVersion)" = "$number" ||
    fail "$bundle has build $(plist "$bundle" CFBundleVersion), not $number."
  binary="$bundle/$(plist "$bundle" CFBundleExecutable)"
  test "$(lipo -archs "$binary")" = arm64 || fail "$binary is not arm64 only."
done

# A debug build opens only from a development tool; a release build carries
# compiled Dart code and no kernel.
test -f "$app/Frameworks/App.framework/App" || fail 'The Dart code is missing.'
test ! -e "$app/Frameworks/App.framework/flutter_assets/kernel_blob.bin" ||
  fail 'This is a debug build.'

# Whoever installs it signs it; a signature left here would be a wrong one.
test ! -e "$app/embedded.mobileprovision" || fail 'The app carries a provisioning profile.'

rm -rf "$out"
mkdir -p "$out/Payload"
cp -R "$app" "$out/Payload/"
ipa="nimbleclip-v$name-ios-unsigned.ipa"
(cd "$out" && zip -qry "$ipa" Payload && rm -rf Payload && shasum -a 256 "$ipa" >"$ipa.sha256")
unzip -tq "$out/$ipa"
ls -l "$out"
