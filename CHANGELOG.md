# Changelog

## v1.5

- The shutdown warning is now where people actually see it: in the confirm dialog before the switch turns on, as one line in `apply.sh status`, as one line in the Action button output, in the `module.prop` description, and as `WARNING.txt` inside the zip.
- No behaviour change. Same trip points, same daemons, same restore.

## v1.4

- The module no longer sets the thermal zones to `disabled` by default. It raises the trip points and leaves the mode alone, so the zones keep reporting their temperature. On this kernel a disabled zone stops reporting and reads 0, which left the dashboard with nothing to show while the module was working. Disabling the modes is now a separate switch, off by default, and the README says what it costs.
- The HAL switch no longer reports a stop the ROM undid. After stopping `vendor.thermal-hal` the module checks again, and when `init` started it back the dashboard says so and `status` reports `hal_held=0` with `hal_note=restarted_by_init`.
- `off` restores straight from the backup folder, so every value the module changed comes back even if a zone has left the apply loop. A zone whose mode was never touched is not written to at all.
- The dashboard shows zones with their trip points at the ceiling, and counts disabled zones separately, which is normally 0.

## v1.3

- Voltage rail protections (`vph`, `vbus`) are now left alone like the other battery protections. On some devices they were being disabled and their trip points raised, which is the opposite of what the README promises.
- The temperature filter no longer rejects real sensors: `aoss`, `npu`, `cwlan` and `audio` zones now count towards the hottest core. PMIC ADC channels are still rejected.

## v1.2

- The temperature tile only reads zones whose type looks like a temperature sensor, and rejects anything outside 0 to 150 C. A current zone or a PMIC ADC channel can no longer show up as the hottest core. The zones that were rejected are named in `status` under `temp_rejected`.
- `status` no longer walks every trip point. The trip counts moved to `apply.sh trips`, which the dashboard asks for once instead of on every poll. Measured on a 71 zone, 122 trip tree: 142 ms per call down to 8 ms.
- The dashboard polls every 30 seconds instead of every 8, stops polling while the page is hidden, updates only the numbers that changed, and shows a small busy dot instead of redrawing the page.
- `updateJson` in `module.prop`, so Magisk and KernelSU show an Update button when a newer release is out.

## v1.1

First public release.

- Dashboard in `webroot/`: live state, temperatures, zone and trip counts, switch, ceiling picker, critical trip protection. English and Arabic.
- Settings file at `/data/adb/thermal_relax/config`.
- Turning it off now restores the trip values saved before the first run, so the ceilings come back without a reboot.
- `critical` trip points are protected by default.
- Optional switch to stop `vendor.thermal-hal`, off by default, with its own config key.
- A warning at the top of both READMEs, a confirmation before the ceilings are switched on from the dashboard, and the same warning printed by the Action button. Turning it off is still one tap.
- `uninstall.sh` restores the device when the module is removed.
- `service.sh` creates its state folder before it writes the boot log, so the module applies itself on the first boot after install instead of only from the second.
- Installer works on Magisk, KernelSU, KernelSU Next and APatch.
- `apply.sh status` reports what it found instead of only writing a state file.

## v1.0

Private build. Stops `mi_thermald` and `vendor.thermal-engine`, disables every zone except the battery current and voltage zones, raises trip points to 120000, Action button toggle.
