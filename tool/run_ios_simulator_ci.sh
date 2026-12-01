#!/bin/bash
# Runs the iOS checks on a simulator and leaves screenshots and logs in
# build/ios-trial. Needs macOS with Xcode, Flutter and Node.js:
#
#   tool/run_ios_simulator_ci.sh
#
# A simulator runs debug builds only, so this is not the app a release would
# install on an iPhone.

set -euo pipefail

app_id=com.vannt.nimbleclip
out=build/ios-trial
mkdir -p "$out"

# The newest iPhone the installed runtimes offer; names change with each Xcode.
udid="$(xcrun simctl list devices available --json | node -e '
  const {devices} = JSON.parse(require("fs").readFileSync(0, "utf8"));
  const version = (key) => key.split("iOS-")[1].split("-").map(Number);
  const runtimes = Object.keys(devices)
    .filter((key) => key.includes("SimRuntime.iOS-"))
    .sort((a, b) => version(b)[0] - version(a)[0] || version(b)[1] - version(a)[1]);
  for (const runtime of runtimes) {
    const phone = devices[runtime].find((device) => /^iPhone/.test(device.name));
    if (phone) {
      console.error(`${phone.name}, ${runtime}`);
      console.log(phone.udid);
      break;
    }
  }
')"
test -n "$udid"

fixture_log="$out/fixture-server.log"
node tool/fixture_server.js >"$fixture_log" 2>&1 &
fixture_pid=$!
trap 'kill "$fixture_pid" 2>/dev/null || true' EXIT

for _ in $(seq 60); do
  curl --fail --silent http://127.0.0.1:8097/health | grep -q nimbleclip-fixture && break
  kill -0 "$fixture_pid" 2>/dev/null || { cat "$fixture_log"; exit 1; }
  sleep 1
done

xcrun simctl bootstatus "$udid" -b

data="$HOME/Library/Developer/CoreSimulator/Devices/$udid/data"
failed=0

fail() {
  echo "::error::$1"
  failed=1
}

shot() { xcrun simctl io "$udid" screenshot "$out/$1.png"; }

# No one is there to answer the Photos prompt. The access simctl gives still
# asks for "additional access" when an album is used, so its record is changed
# to full access while the simulator is off.
grant_photos() {
  xcrun simctl privacy "$udid" grant photos-add "$app_id"
  xcrun simctl privacy "$udid" grant photos "$app_id"
  local query="select service, client, auth_value, auth_version from access where client = '$app_id'"
  sqlite3 "$data/Library/TCC/TCC.db" "$query" | sed 's/^/before: /' >>"$out/photos-access.log"
  xcrun simctl shutdown "$udid"
  sqlite3 "$data/Library/TCC/TCC.db" \
    "update access set auth_value = 2, auth_version = 2 where client = '$app_id' and service = 'kTCCServicePhotos'"
  sqlite3 "$data/Library/TCC/TCC.db" "$query" | sed 's/^/after: /' >>"$out/photos-access.log"
  xcrun simctl bootstatus "$udid" -b >/dev/null
}

grant_photos
flutter test integration_test/ios_suite_test.dart -d "$udid" 2>&1 |
  tee "$out/suite.log" || fail 'The storage, download and Photos checks failed; see suite.log.'
shot 0-after-suite

flutter test integration_test/ios_app_test.dart -d "$udid" 2>&1 |
  tee "$out/app.log" || fail 'The app check failed; see app.log.'

# The app as a user opens it, rather than under test.
flutter build ios --simulator --debug
app=build/ios/iphonesimulator/Runner.app
xcrun simctl uninstall "$udid" "$app_id" || true

# Opening an address from outside asks the user first; this is the answer.
scheme="ShareMedia-$app_id"
for name in "$scheme" "$(printf '%s' "$scheme" | tr '[:upper:]' '[:lower:]')"; do
  xcrun simctl spawn "$udid" defaults write com.apple.launchservices.schemeapproval \
    "com.apple.CoreSimulator.CoreSimulatorBridge-->$name" "$app_id"
done
xcrun simctl shutdown "$udid"
xcrun simctl bootstatus "$udid" -b >/dev/null

xcrun simctl install "$udid" "$app"
xcrun simctl launch "$udid" "$app_id"
sleep 25
shot 1-home

# What the Share Extension does: it leaves the link in the app group and opens
# the app with the address. The app takes the link out when it comes forward.
group="$(xcrun simctl get_app_container "$udid" "$app_id" groups | awk '{print $NF}')"
shared="$group/Library/Preferences/group.$app_id"
echo "app group: $group" >"$out/share.log"
xcrun simctl launch "$udid" com.apple.Preferences
sleep 5
xcrun simctl spawn "$udid" defaults write "$shared" sharedText \
  'https://raw.githubusercontent.com/mdn/interactive-examples/main/live-examples/media/cc0-videos/flower.mp4' ||
  fail 'The link could not be left in the app group.'
xcrun simctl spawn "$udid" defaults read "$shared" sharedText >>"$out/share.log" 2>&1 ||
  fail 'The link could not be left in the app group; see share.log.'
xcrun simctl openurl "$udid" "$scheme://share" || fail 'The share address was refused.'
sleep 12
shot 2-after-share-address
if xcrun simctl spawn "$udid" defaults read "$shared" sharedText >>"$out/share.log" 2>&1; then
  fail 'The app did not take the shared link; see share.log and 2-after-share-address.png.'
fi

# An update keeps the data but may move it: what the app saved as an absolute
# path has to be found again afterwards.
before="$(xcrun simctl get_app_container "$udid" "$app_id" data)"
xcrun simctl terminate "$udid" "$app_id" || true
xcrun simctl install "$udid" "$app"
after="$(xcrun simctl get_app_container "$udid" "$app_id" data)"
printf 'data container before update: %s\ndata container after update:  %s\n' \
  "$before" "$after" | tee "$out/container.log"

xcrun simctl launch "$udid" "$app_id"
sleep 15
shot 3-after-update

# Dart errors the app printed while open. Launched from outside, it prints to
# the system log, which has to hold something for its silence to mean anything.
xcrun simctl spawn "$udid" log show --last 10m --info --debug --style compact \
  --predicate 'process == "Runner"' >"$out/launch.log" 2>&1 || true
grep -qi 'flutter' "$out/launch.log" || fail 'The log of the app is missing; see launch.log.'
if grep -nE 'EXCEPTION CAUGHT|Unhandled Exception|MissingPluginException|Could not navigate' "$out/launch.log"; then
  fail 'The app reported an error while open; see launch.log.'
fi

exit "$failed"
