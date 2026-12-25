#!/usr/bin/env bash
# Runs one case on the booted emulator and checks the logcat: "bug" must crash, every other case must stay up
set -u -o pipefail

case="${1:?usage: run-android.sh <case>}"
package="com.example.tabbedrepro"
log="results/android-$case.log"
mkdir -p results

apk=$(find bin/Release -name "$package-Signed.apk" | head -1)
[ -n "$apk" ] || { echo "No signed APK found."; exit 1; }
adb install -r "$apk" || { sleep 10; adb install -r "$apk"; } || exit 1

adb logcat -G 16M
{ echo "API $(adb shell getprop ro.build.version.sdk | tr -d '\r')"; adb shell getprop ro.build.fingerprint | tr -d '\r'; } | tee results/device.txt
adb logcat -c
# Streamed to the file, because a dump of the whole buffer can be cut off on a busy emulator
adb logcat -v threadtime > "$log" &
logcat=$!
trap 'kill "$logcat" 2> /dev/null' EXIT
adb shell am start -W -n "$package/.MainActivity" -e case "$case"

for _ in $(seq 1 60); do
    sleep 2
    if grep -aqE "E AndroidRuntime: +Process: $package," "$log" || grep -aq "TABBEDREPRO case=$case ALIVE" "$log"; then break; fi
done
sleep 5

echo "--- app lines"
grep -a "TABBEDREPRO" "$log"
grep -a "E AndroidRuntime" "$log" | head -60

if [ "$case" = "bug" ]; then
    crash=$(grep -a "E AndroidRuntime" "$log")
    grep -q "Process: $package" <<< "$crash" &&
        grep -q "InvalidCastException.*Microsoft.Maui.Controls.Page.*Microsoft.Maui.IContentView" <<< "$crash" &&
        grep -q "ContentViewHandler.CreatePlatformView" <<< "$crash" &&
        ! grep -aq "TABBEDREPRO case=$case ALIVE" "$log" ||
        { echo "NOT AS EXPECTED: expected an InvalidCastException from ContentViewHandler.CreatePlatformView"; exit 1; }
    echo "AS EXPECTED: the app crashed with InvalidCastException"
else
    grep -aq "TABBEDREPRO case=$case ALIVE" "$log" &&
        ! grep -aqE "E AndroidRuntime: +Process: $package," "$log" &&
        [ -n "$(adb shell pidof "$package")" ] ||
        { echo "NOT AS EXPECTED: expected the app to stay up"; exit 1; }
    echo "AS EXPECTED: the app is running"
fi
