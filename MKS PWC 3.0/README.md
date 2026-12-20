# Disclaimer
Wrong wiring can damage your raspberry pi, mcu board, and PSU. Double check correct wiring with your unit wire in/out. I am not responsible for any damages due to wrong wiring. My diagram may contain wrong connection. Please double check and do at your own risk. Report to me if you find any error.

# Soft power on-off using MKS PWC 3.0

![RPi connnection](rpi_connection.png)

# For Leviathan
Especially RPi5 or CM5, UART2 TX, i.e., GPIO0 is used for DSI1 touch functionality. So, UART2 shouldn't be used. In my case, I decided to use GPIO20.

You don't need to use POW-DET of MKS PWC 3.0.

For POW-OFF, connect 5V to RPI 5V, GND to GND, and PW-OFF to GPIO-20. You may use PIN 4, 6, and 8 of GPIO which are in a row.

To make the PWC 3.0 keep powered on assuming you connected signal line of POW-OFF of PWC 3.0 to GPIO20, following line should be added to /boot/config.txt (/boot/firmware/config.txt for bookworm)

To do this:

sudo vim /boot/firmware/config.txt

Add somewhere

\# For soft-button turnon with gpio_pin=20 <br/>
gpio=20=op,dh

For shutdown: <br/>
The GPIO20 goes into 0V state automatically after shutdown of RPi4.
If it doesn't go down to 0V state, use the methodology desribed below.

# For CM4 connected to Manta M4P, M5P or M8P:
The GPIO20 does not go into 0V state automatically after shutdown of CM4. To trigger the complete shutdown do the following. <br/>
Copy the set-gpio-20-down.sh file to /usr/lib/systemd/system-shutdown/ <br/>
Use: <br/>
sudo cp set-gpio-20-down.sh /usr/lib/systemd/system-shutdown/ <br/>
Check the permission and ownership are correct: <br/>
pi@trident250:/usr/lib/systemd/system-shutdown $ ll <br/>
total 4 <br/>
-rwxr-xr-x 1 root root 139 Mar  5 13:20 set-gpio-20-down.sh <br/>
You may do <br/>
sudo chown root set-gpio-20-down.sh <br/>
sudo chgrp root set-gpio-20-down.sh <br/>

# For RPi5 or CM5 (Leviathan)
Tested on RPi5 (Raspberry Pi OS trixie). With `gpio=20=op,dh` in /boot/firmware/config.txt, GPIO20 goes to 0V **automatically** after shutdown, and PWC 3.0 cuts the power. **No shutdown script is needed.**

## Alternative: device tree overlay (gpio-hog)
You can also hold GPIO20 high with a device tree overlay instead of `gpio=20=op,dh`. The overlay makes the kernel own the pin (gpio-hog), so other programs (libgpiod users, etc.) cannot claim it. Note: `pinctrl` writes the registers directly and can still change the pin.

Compile [gpio-20-high.dts](gpio-20-high.dts) and add it to config.txt. Use only one of the two methods:

sudo dtc -I dts -O dtb -o /boot/firmware/overlays/gpio-20-high.dtbo gpio-20-high.dts <br/>

\# For soft-button turnon with gpio_pin=20 <br/>
dtoverlay=gpio-20-high <br/>
\# gpio=20=op,dh

On RPi5 (Raspberry Pi OS trixie), GPIO20 also goes to 0V after shutdown with the overlay, and PWC 3.0 cuts the power. **No shutdown script is needed** (tested, see [Test results](#test-results-rpi5-nvme)).

If GPIO20 stays high after shutdown on your board, you need [set-gpio-20-down.sh](set-gpio-20-down.sh) in /usr/lib/systemd/system-shutdown/ (see the CM4 section above). Read [Which one is safer?](#which-one-is-safer) first. This directory may not exist on a fresh install; create it first:

sudo mkdir -p /usr/lib/systemd/system-shutdown <br/>
sudo install -m 755 -o root -g root set-gpio-20-down.sh /usr/lib/systemd/system-shutdown/

## Which one is safer?
**Let the halt cut the power** (no shutdown script) if GPIO20 goes to 0V by itself on your board. This works with both `gpio=20=op,dh` and the overlay on RPi5.

| | Power cut at halt (`gpio=20=op,dh` or overlay, no script) | Shutdown script |
|---|---|---|
| When the power is cut | After the kernel has fully halted | When systemd-shutdown runs its hooks, **before** the kernel's final device shutdown |
| NVMe / SD | Shut down cleanly by the kernel | Root fs is synced and read-only, but the drive may get no shutdown command. NVMe counts it as an *unsafe shutdown* |
| Depends on a script | No | Yes. If the script is missing or `pinctrl` moves, the power is not cut |
| Pin protection | `gpio=20=op,dh`: none, anything that drives GPIO20 low cuts the power immediately. Overlay: kernel owns the pin (except for `pinctrl`) | Same as the method used to hold the pin high |

Systemd runs the scripts in /usr/lib/systemd/system-shutdown/ after it unmounts filesystems or remounts them read-only, but before the kernel shuts down devices. PWC 3.0 cuts the power as soon as GPIO20 goes low. After the script exits, the kernel may still send the NVMe shutdown command before the relay opens and the PSU output drops, but nothing guarantees it. Use the script method only when GPIO20 does not go to 0V by itself (e.g. CM4).

You can check this with `sudo smartctl -A /dev/nvme0`: "Unsafe Shutdowns" should not increase after a power-off.

### Test results (RPi5, NVMe)
RPi5 with a Samsung NVMe root drive, Raspberry Pi OS trixie (kernel 6.18, systemd 257). Each row is one shutdown followed by a power-on, checking the NVMe "Unsafe Shutdowns" counter:

| Method | Power cut | Unsafe Shutdowns |
|---|---|---|
| `gpio=20=op,dh`, no script | After halt | no change |
| `set-gpio-20-down.sh` as in this repo (`sync; sleep 5; pinctrl ... dl`, then exit) | When the script pulls GPIO20 low | no change (the kernel won the race this time) |
| Test script: pull GPIO20 low, then `sleep 60` so the kernel cannot reach its device shutdown | About 7 s after the shutdown started, right when GPIO20 went low | **+1** |
| Overlay (`dtoverlay=gpio-20-high`), no script | After halt | no change |

The third row shows that PWC 3.0 cuts the power immediately when GPIO20 goes low. If that happens before the kernel's device shutdown, the NVMe records an unsafe shutdown.

# Power-off switch
https://raspberrypi.stackexchange.com/questions/117013/raspberry-pi-4-b-gpio-boot-and-shutdown-buttons
![Power-off switch](power_off_switch.png)

For soft button power off, you need a separate momentary switch with 24v LED. 16mm switch is recommended to use the button mount for the skirt. After wiring to the raspberry pi, you need to add the following lines to /boot/config.txt (/boot/firmware/config.txt for bookworm)

\# For shutdown <br/>
dtoverlay=gpio-shutdown,gpio_pin=21,debounce=500


# Official documentation of the product
https://github.com/makerbase-mks/MKS-Power-Control/wiki/MKS-PWC-V3.0-user-Manual

# For button mount
https://www.thingiverse.com/thing:4222174

# Examples
![Trident](trident_250.jpg)
![2.4 R2](2.4r2_350.jpg)
