#!/system/bin/sh
# Runs when the Action button on the module card is tapped.
MODDIR=${0%/*}
STATE_DIR=/data/adb/thermal_relax
st=$(cat "$STATE_DIR/state" 2>/dev/null)
if [ "$st" = "on" ]; then
  sh "$MODDIR/apply.sh" off
else
  echo "WARNING: Thermal Relax removes a thermal protection the manufacturer put there."
  echo "The chip can run hotter than it was designed to, and heat ages the battery."
  echo "If the phone ever powers off by itself under load, turn this off."
  echo "WARNING: This module can power the phone off completely when several apps are open, even while it stays cool. It is more likely with other performance or thermal mods active. Remove it and reboot if that happens. Do not install it on a device you depend on."
  echo ""
  sh "$MODDIR/apply.sh" on
fi
