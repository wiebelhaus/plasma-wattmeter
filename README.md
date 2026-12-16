# Watt Meter

A KDE Plasma 6 panel widget that shows live battery charge/discharge wattage,
whole-system power draw, USB-PD charger details and battery health.

<p align="center"><img src="screenshots/popup.png" width="420" alt="Watt Meter popup"></p>
<p align="center"><img src="screenshots/panel.png" width="420" alt="Panel readouts: charging, discharging, battery + system"></p>

The panel shows a bolt and the live rate (`+6.1 W` while charging, `−8.3 W` on battery).
Next to the bolt, an icon shows the active power profile when it isn't Balanced (Breeze's
rocket, leaf and gauge, bundled so icon themes can't swap them for look-alikes), and a thin bar underneath shows the charge
level: green while charging, red at 20% or less on battery. The readout keeps a
fixed width as the number changes. By default it widens when the profile icon appears;
set **Width** to fixed to always keep room for the icon so the panel never shifts.

<p align="center"><img src="screenshots/panel-profile.png" width="700" alt="Panel readouts: charging and discharging on Performance, charging on Balanced, Power Save at low battery, Balanced with the icon set to Always"></p>

Both can be changed in the widget's settings (**Power profile icon:** Never / When not
Balanced / Always, **Width:** fixed or dynamic, and **Show charge level bar under the readout**).

Click it for a popup with:

- The live battery rate, time to full or time left, and charge level
- A power profile selector (Power Save / Balanced / Performance), with the reason when
  Performance is unavailable or reduced, or when an app is holding a profile
- A **Block sleep and screen locking** switch, plus the apps currently blocking sleep
  (each can be unblocked)
- Tiles for the charger (rated W, negotiated V × A), the system draw and the battery rate
- A graph of battery and system wattage over the last 10 minutes
- The 4 apps using the most power, with estimated watts (can be turned off in settings)
- Battery health, cycle count, temperature, capacity vs. design, and voltage/current
- Charger details: negotiated power, protocol, port and offered voltages, plus this session's average and peak rate
- Batteries of other devices (mouse, keyboard, headset...), when UPower reports any
- Recent charging sessions with average charge rate
- The charge limit, on laptops whose kernel exposes one, and a link to Energy Saving settings

Middle-click the panel readout to toggle sleep blocking, like Plasma's battery icon.
The right-click menu has the same toggle and the settings link.

### Replacing Plasma's battery icon

With the profile selector and sleep controls, Watt Meter can stand in for Plasma's
**Power and Battery** tray icon. To hide that icon: right-click the system tray →
**Configure System Tray…** → **Entries** → **Power and Battery** → **Disabled**.
Low-battery warnings come from Plasma's power service, not the tray icon, so they keep working.

The profile and sleep controls reuse the same component as Plasma's own battery applet
(`org.kde.plasma.private.batterymonitor`). That module is internal to KDE, so a future
Plasma release could change it. If it fails to load, those two controls are hidden and
the rest of the widget keeps working; the active profile is still shown, read over D-Bus.

## Install

```sh
git clone https://github.com/wiebelhaus/plasma-wattmeter.git ~/.local/share/plasma/plasmoids/local.wattmeter
```

Then right-click the panel → **Add or Manage Widgets** → **Watt Meter**.
After changing files, restart Plasma: `kquitapp6 plasmashell && kstart plasmashell`.

## System power draw (optional)

The System figure comes from the Intel RAPL `psys` energy counter, which is
root-only by default. To make it readable:

```sh
echo 'ACTION=="add", SUBSYSTEM=="powercap", ATTR{name}=="psys", RUN+="/bin/chmod 0444 /sys%p/energy_uj"' \
  | sudo tee /etc/udev/rules.d/90-rapl-psys-read.rules
```

Reboot, or apply it immediately with `sudo chmod 0444 /sys/class/powercap/intel-rapl:1/energy_uj`.
Without it, the System figure is shown only while on battery.
RAPL counters are restricted because the per-core and package counters can leak
information through timing side channels. `psys` measures the whole platform
and is coarser, but making it readable is still a trade-off.

## Per-app power

The app list is an **estimate**: laptops only measure total power, not power per app.
Every 15 seconds (5 while the popup is open), `contents/code/apps.py` (needs Python 3) reads each app's CPU
time from its systemd cgroup and its GPU time from the graphics driver. The whole-laptop
draw, minus an idle floor the widget learns, is then shared out by how busy each app was
over the last 30 seconds. The ranking is more reliable than the watts.

- Apps under about 0.3 W are left out and counted in "Screen, Wi-Fi & other".
- Games started from Steam may be counted as Steam, and programs run in a terminal count
  as the terminal.
- KWin's own GPU use isn't readable without root, so it isn't listed separately.
- With no whole-laptop sensor and the charger plugged in, only the ranking is shown.

## How it works

`contents/code/read.sh` reads `/sys/class/power_supply`, `/sys/class/typec`,
`/sys/class/usb_power_delivery`, hwmon and powercap, and prints one JSON snapshot.
The widget runs it every 2 seconds (configurable).

Developed on a Framework Laptop 13. Other laptops should work wherever the
kernel exposes the same sysfs data.

## Credits

The power profile icons in `contents/icons/` are from KDE's
[Breeze icon theme](https://invent.kde.org/frameworks/breeze-icons) (LGPL-2.1-or-later / LGPL-3.0-or-later).
