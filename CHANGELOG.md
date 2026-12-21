# Changelog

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
