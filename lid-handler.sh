#!/bin/bash

STATE=$(cat /proc/acpi/button/lid/LID0/state)

if echo "$STATE" | grep -q "closed"; then
    brightnessctl set 0
else
    brightnessctl set 500
fi
