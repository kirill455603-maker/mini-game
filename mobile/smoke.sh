#!/bin/bash
set -eu
adb install mobile/build/outputs/apk/debug/*.apk
adb logcat -c
adb shell am start -W -n ru.potok.game/.MainActivity
sleep 15
adb exec-out screencap -p > screen.png
adb logcat -d | grep -Ei 'Godot|Fatal Exception|AndroidRuntime|ru.potok.game' | tail -120
adb shell pidof ru.potok.game
adb logcat -d | grep -F 'Potok ready'
