#!/bin/bash
set -eu
adb install mobile/build/outputs/apk/debug/*.apk
adb logcat -c
adb shell wm size 720x1280
adb shell am start -W -n ru.potok.game/.MainActivity
sleep 22
adb exec-out screencap -p > screen.png
adb logcat -d | grep -Ei 'Godot|Fatal Exception|AndroidRuntime|ru.potok.game' | tail -120
adb shell pidof ru.potok.game
adb logcat -d | grep -F 'Potok ready'
adb shell input swipe 164 406 536 628 480
adb shell input swipe 536 628 182 872 480
sleep 25
adb logcat -d | grep -Ei "Potok|SCRIPT ERROR|Godot Engine|Vulkan" | tail -25
adb logcat -d | grep -F 'Potok complete 1'
