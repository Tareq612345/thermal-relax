# Changelog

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
