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

# No one is there to answer the Photos prompt. Removing the app forgets the
# answer, so it is given again before each run.
grant_photos() {
  xcrun simctl privacy "$udid" grant photos-add "$app_id"
  xcrun simctl privacy "$udid" grant photos "$app_id"
}

failed=0

grant_photos
flutter test integration_test/ios_suite_test.dart -d "$udid" 2>&1 |
  tee "$out/suite.log" || failed=1

grant_photos
flutter test integration_test/ios_app_test.dart -d "$udid" 2>&1 |
  tee "$out/app.log" || failed=1

# The app as a user opens it, rather than under test.
flutter build ios --simulator --debug
app=build/ios/iphonesimulator/Runner.app
xcrun simctl uninstall "$udid" "$app_id" || true
xcrun simctl install "$udid" "$app"
xcrun simctl launch --console-pty "$udid" "$app_id" >"$out/launch.log" 2>&1 &
sleep 25
xcrun simctl io "$udid" screenshot "$out/1-home.png"

# The address the Share Extension opens the app with.
xcrun simctl openurl "$udid" "ShareMedia-$app_id://share" || failed=1
sleep 6
xcrun simctl io "$udid" screenshot "$out/2-after-share-address.png"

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
xcrun simctl io "$udid" screenshot "$out/3-after-update.png"

# Dart errors the app printed while open.
if grep -nE 'EXCEPTION CAUGHT|Unhandled Exception|MissingPluginException' "$out/launch.log"; then
  echo 'The app reported an error while open; see launch.log.' >&2
  failed=1
fi

exit "$failed"
