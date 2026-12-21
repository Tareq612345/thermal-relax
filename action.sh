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
  echo ""
  sh "$MODDIR/apply.sh" on
fi
