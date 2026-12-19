#! /usr/bin/bash
if [ "$1" == "poweroff" ] || [ "$1" == "halt" ]; then
    echo "Shutting down"
    sync
    sleep 5
    /usr/bin/pinctrl set 20 op pn dl  # For trixie
    # /usr/bin/raspi-gpio set 20 op pn dl  # For bookworm
fi
