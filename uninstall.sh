#!/system/bin/sh
# Put the device back before the module folder disappears.
MODDIR=${0%/*}
if [ -f "$MODDIR/apply.sh" ]; then
  sh "$MODDIR/apply.sh" off >/dev/null 2>&1
fi
rm -rf /data/adb/thermal_relax 2>/dev/null
