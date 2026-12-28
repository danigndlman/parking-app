#!/bin/bash
# Runs the app on a simulated iPhone, where it walks by itself (src/walk.ts), and takes a picture every four seconds.
# Usage: tools/iphone-visit.sh <app> <folder>
set -uo pipefail
app=$1; out=$2; id=com.danigendelman.parkandride
phone=$(xcrun simctl list devices available | grep -E "iPhone 1[67] Pro \(" | tail -1 | grep -oE "[0-9A-F-]{36}")
xcrun simctl boot "$phone"; xcrun simctl bootstatus "$phone" -b >/dev/null
xcrun simctl location "$phone" set 32.0704,34.7737
xcrun simctl status_bar "$phone" override --time 9:41 --batteryLevel 100 --cellularBars 4
xcrun simctl install "$phone" "$app"
xcrun simctl privacy "$phone" grant location "$id"
xcrun simctl launch --console-pty "$phone" "$id" -AppleLanguages "(he)" -AppleLocale he_IL > "$out/log.txt" 2>&1 &
for i in $(seq -w 1 55); do
  xcrun simctl io "$phone" screenshot --type=jpeg "$out/$i-$(grep -oE 'WALK [a-z]+' "$out/log.txt" | tail -1 | cut -c6-).jpg" >/dev/null 2>&1
  sleep 3
  grep -q "WALK end" "$out/log.txt" && break
done
cp ~/Library/Logs/DiagnosticReports/*.ips "$out" 2>/dev/null
tail -c 20000 "$out/log.txt" > "$out/log.tail"; mv "$out/log.tail" "$out/log.txt"
ls "$out"
