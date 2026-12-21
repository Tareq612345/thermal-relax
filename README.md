> **Warning: this module can power the phone off.**
>
> On some devices this module can power the phone off completely when several apps are open, even while the device stays cool. It is more likely when other performance or thermal modifications are active at the same time, such as a kernel manager that locks frequencies and governors, or a ROM thermal profile. If your phone shuts down or reboots after installing, remove the module and reboot. Do not install it on a device you depend on.

> **Warning: read this before you install.**
>
> Thermal Relax removes a protection the manufacturer put there. The chip can run hotter than it was designed to, and heat ages the battery.
>
> If the phone ever powers off by itself under load, that is the hardware protecting itself. Turn the module off.

# Thermal Relax

A Magisk / KernelSU module that removes Android's thermal throttle ceilings on a rooted phone, and puts them back with one tap.

No app, no background service of its own, no local web server.

<p align="center">
  <img src="screenshots/dashboard-en.png" width="300" alt="Thermal Relax dashboard">
  <img src="screenshots/dashboard-ar.png" width="300" alt="لوحة التحكم">
</p>

## What it does

When it is on:

1. Stops the vendor thermal daemons that enforce the limits: `mi_thermald`, `vendor.mi_thermald`, `thermal-engine`, `vendor.thermal-engine`.
2. Raises every writable trip point to the ceiling you choose, 120 °C by default. A zone whose trips all sit at 120 °C cannot throttle below 120, so the ceiling does the job, and the zone keeps reporting its temperature while it does.
3. Leaves the zone modes alone. Disabling the modes is a separate switch, off by default; the section on it below says what it costs.

Four things it leaves alone on purpose:

- **Battery current and voltage zones** (`bcl`, `ibat`, `vbat`, `vph`, `vbus`). These are not temperature limits. They stop the phone from drawing more current than the cell can give, and on an older battery they are the difference between holding up under load and switching off.
- **Critical trip points.** A `critical` trip is the kernel's last resort: at that temperature it shuts the device down. Throttling is not the same thing, so the module leaves those at their stock values. You can turn that protection off in the dashboard.
- **Zone modes**, unless you turn that switch on. See below.
- **The thermal HAL.** It keeps running. Stopping it takes the framework's temperature readings away, so it has its own switch, off by default. There is a section on it below.

Turning it off restores the trip values saved before the first run, so the ceilings come back without a reboot.

## Install

1. Download the zip from [Releases](https://github.com/Tareq612345/thermal-relax/releases/latest).
2. Open your root manager, go to Modules, Install from storage, and pick the zip.
3. Reboot.

It turns itself on a few seconds after boot. From v1.2 on, your root manager shows an Update button when a newer release is out. Builds before v1.2 do not have that, so they update by hand once.

Works on Magisk, KernelSU, KernelSU Next and APatch. The Action button needs Magisk 28.0 or newer.

## The dashboard

KernelSU, KernelSU Next and APatch show a WebUI button on the module card. The Magisk app has no module WebUI of its own, so on Magisk open the same page with KsuWebUI or MMRL. Both are free and both just load `webroot/index.html` from the module folder.

The page shows the live state, the hottest core and the battery temperature, how many zones have their trip points at the ceiling, how many are disabled (normally none), and lets you switch the module, pick the ceiling, protect or raise the critical trips, and stop the HAL. Every change applies immediately.

It is in English and Arabic, and follows the phone's layout direction.

## Without the dashboard

The Action button on the module card toggles it.

Or from a terminal:

```sh
su -c "sh /data/adb/modules/thermal_relax/apply.sh on"
su -c "sh /data/adb/modules/thermal_relax/apply.sh off"
su -c "sh /data/adb/modules/thermal_relax/apply.sh status"
```

## Settings

The settings live in `/data/adb/thermal_relax/config`, which the dashboard writes for you.

| Key | Default | Meaning |
| --- | --- | --- |
| `TARGET_TEMP` | `120000` | Ceiling written to the trip points, in millidegrees. Clamped between 70 and 150 °C. |
| `PROTECT_CRITICAL` | `1` | Leave `critical` trip points at their stock values. |
| `STOP_THERMAL_HAL` | `0` | Stop `vendor.thermal-hal` as well. Temperature readings stop. |
| `DISABLE_MODES` | `0` | Also set the thermal zones to `disabled`. See below before you turn this on. |

## Disabling the zone modes

Raising the trips is enough to remove the ceiling, so the module no longer disables the zones by default. It used to, and that cost more than it bought: on this kernel a zone whose mode is `disabled` stops reporting its temperature and reads 0, so the dashboard had nothing to show and the module looked broken while it was working.

There is still a switch for it, because on some kernels the mode is the only thing that holds the step-wise cooling back. It is off by default. Turn it on if the ceilings are raised and the phone is still being throttled, and be ready for the trade:

- On most kernels every disabled zone reads 0 °C, so the hottest core and battery tiles go blank. The zone count turns into a count of disabled zones, which is honest but less useful.
- Turning it off again re-enables the zones and writes their old mode back. Nothing is left disabled by accident.

## The thermal HAL switch

`vendor.thermal-hal` is the service Android asks for temperatures. Stopping it is a bigger step than stopping a daemon: the framework loses its readings, anything that asks for thermal status gets nothing back, and a few phones behave oddly once the numbers disappear.

So it is off by default and it has its own switch, separate from the ceilings switch. Turn it on only if the ceilings are gone and the phone is still being held back, which is what happens when the HAL itself is doing the throttling.

While it is on, expect apps that show temperatures or battery health to go blank, and watch for anything strange around charging or performance. Turning the switch off starts the service again straight away. So does turning the module off, and so does uninstalling it.

One thing this switch cannot promise: on ROMs where `init` is set to restart the service, stopping it does not hold. The module checks after stopping it, and when the service came back the dashboard says so under the switch and the HAL shows `running`. It does not report a stop that did not happen. On those ROMs the only real lever left is the ceilings.

## Check that it works

```sh
su -c "sh /data/adb/modules/thermal_relax/apply.sh status"
su -c "ps -A | grep -i therm"
```

Expected: `state=on`, `zones_at_target` equal to `zones_eligible` (from `apply.sh trips`), `zones_disabled_by_module=0`, and the two thermal daemons stopped. The thermal HAL shows `running` unless you turned its own switch on, and `hal_held=0` with `hal_note=restarted_by_init` means the ROM started it again.

## Turning it off

Dashboard toggle, Action button, or `apply.sh off`. Immediate, no reboot.

A reboot always gives the kernel's own values back, and the module applies again after boot while it is on. Uninstalling restores everything and deletes the state folder.

## What it cannot do

- It cannot unlock frequencies or voltages. Those live in the kernel.
- It cannot touch thermal control that runs inside a vendor service with its own config, such as Pixel's `perfmgr` or some Samsung and MediaTek setups. The thermal HAL is the exception, and only through its own switch. On those phones you may see little difference even though every trip point is at the ceiling.
- Some kernels expose trip points read-only. The module counts what it could write, and the dashboard shows the difference.
- It does not survive a factory reset or a ROM flash.

## Is it safe

Honest answer: it removes a protection the maker put there, and the chip can run hotter than it was designed to.

What to watch for: the phone getting uncomfortable to hold, the battery draining much faster, or the phone switching itself off under load. Any of those means turn it off.

Heat ages a lithium battery. That is a fact about the cell, not a bug in the module.

For a middle ground, set the ceiling to 90 or 100 °C instead of 120 and leave the critical trips protected.

## FAQ

**Will it work on my phone?**
It needs root and at least one thermal zone in `/sys/class/thermal`. `apply.sh status` tells you what it found. If `zones_total` is 0, this phone does not expose thermal control the way the module expects.

**Does it break SafetyNet or Play Integrity?**
Root does that. This module only changes thermal settings while it runs.

**Will it make my phone faster?**
It removes the throttling. It does not add performance the chip does not have. In a long gaming session the difference is usually visible after the first few minutes.

**Why is the battery zone not touched?**
The module protects the current and voltage limits, not the battery temperature zone. Those zones stop the phone from pulling more current than the cell can give, so they are never written to. The battery temperature zone still has its trip points raised like the others, because they throttle the CPU the same way.

## Layout

```
thermal_relax/
├── module.prop          module metadata
├── WARNING.txt          the shutdown warning, also in the confirm dialog
├── apply.sh             on / off / status / trips
├── action.sh            runs from the Action button
├── service.sh           applies the saved state after boot
├── uninstall.sh         restores the device when the module is removed
├── customize.sh         installer messages
├── webroot/index.html   the dashboard
└── META-INF/            installer entry point
```

## Credits

The sysfs approach is the same one other thermal modules use. The idea to stop the daemons and leave the battery current and voltage zones alone comes from watching what actually runs on a Xiaomi SM6150 device.

## License

MIT
