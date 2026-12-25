#!/usr/bin/env bash
# Runs one case on a simulator: "bug" must crash, every other case must stay up.
# Uses the simulator in $SIMULATOR, or creates one and deletes it at the end.
set -u -o pipefail

case="${1:?usage: run-ios.sh <case>}"
bundle="com.example.tabbedrepro"
log="results/ios-$case.log"
mkdir -p results
app=$(find bin/Release/net11.0-ios/iossimulator-arm64 -maxdepth 1 -name "*.app" | head -1)
[ -n "$app" ] || { echo "No app found."; exit 1; }

device="${SIMULATOR:-}"
if [ -z "$device" ]; then
    device=$(xcrun simctl create tabbed-repro com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro com.apple.CoreSimulator.SimRuntime.iOS-27-2) || exit 1
    trap 'xcrun simctl delete "$device"' EXIT
fi
xcrun simctl bootstatus "$device" -b
xcrun simctl install "$device" "$app" || exit 1

SIMCTL_CHILD_REPRO_CASE="$case" xcrun simctl launch --console --terminate-running-process "$device" "$bundle" > "$log" 2>&1 &
launch=$!
for _ in $(seq 1 60); do
    sleep 2
    grep -aq "TABBEDREPRO case=$case ALIVE" "$log" && break
    kill -0 "$launch" 2> /dev/null || break
done
sleep 3

echo "--- $case"
grep -a "TABBEDREPRO\|Exception\|   at " "$log" | head -60

if [ "$case" = "bug" ]; then
    ! kill -0 "$launch" 2> /dev/null &&
        grep -aq "InvalidCastException.*Microsoft.Maui.Controls.Page.*Microsoft.Maui.IContentView" "$log" &&
        grep -aq "ContentViewHandler.CreatePlatformView\|PageHandler.CreatePlatformView" "$log" &&
        ! grep -aq "TABBEDREPRO case=$case ALIVE" "$log" ||
        { echo "NOT AS EXPECTED: expected an InvalidCastException and the app gone"; exit 1; }
    echo "AS EXPECTED: the app crashed with InvalidCastException"
else
    grep -aq "TABBEDREPRO case=$case ALIVE" "$log" && kill -0 "$launch" 2> /dev/null ||
        { echo "NOT AS EXPECTED: expected the app to stay up"; exit 1; }
    echo "AS EXPECTED: the app is running"
    xcrun simctl io "$device" screenshot "results/ios-$case.png"
    xcrun simctl terminate "$device" "$bundle" > /dev/null
fi
wait "$launch" 2> /dev/null
exit 0
