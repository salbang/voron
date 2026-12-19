#! /usr/bin/bash
if [ "$1" == "poweroff" ] || [ "$1" == "halt" ]; then
    echo "Shutting down"
    sync
    sleep 5
    # /usr/bin/pinctrl set 14 op pn dl
    /usr/bin/raspi-gpio set 14 op pn dl
fi
