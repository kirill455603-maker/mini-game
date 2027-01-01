#!/bin/bash
set -eu
adb install mobile/build/outputs/apk/debug/*.apk
adb logcat -c
adb shell wm size 360x640
adb shell wm density 160
adb shell am start -W -n ru.potok.game/.MainActivity
for i in {1..30}; do
    if adb logcat -d | grep -q 'Potok ready'; then break; fi
    sleep 2
done
sleep 8
adb exec-out screencap -p > screen.png
adb logcat -d | grep -Ei 'Godot|Fatal Exception|AndroidRuntime|ru.potok.game' | tail -100
adb shell pidof ru.potok.game
adb logcat -d | grep -F 'Potok ready'
adb shell input swipe 82 203 268 314 900
sleep 2
adb shell input swipe 268 314 91 436 900
for i in {1..35}; do
    if adb logcat -d | grep -q 'Potok complete 1'; then break; fi
    sleep 2
done
adb logcat -d | grep -Ei "Potok|SCRIPT ERROR|Godot Engine|Vulkan" | tail -25
adb logcat -d | grep -F 'Potok complete 1'
# Reject a flat black emulator frame even if the script received input.
test "$(stat -c%s screen.png)" -gt 10000
