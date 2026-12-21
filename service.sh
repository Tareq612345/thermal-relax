#!/system/bin/sh
# Applies the saved state a few seconds after boot.
MODDIR=${0%/*}
STATE_DIR=/data/adb/thermal_relax
mkdir -p "$STATE_DIR" 2>/dev/null

i=0
while [ "$(getprop sys.boot_completed)" != "1" ]; do
  i=$((i + 1))
  [ "$i" -gt 90 ] && break
  sleep 2
done
sleep 5

st=$(cat "$STATE_DIR/state" 2>/dev/null)
[ "$st" = "off" ] && exit 0

sh "$MODDIR/apply.sh" on > "$STATE_DIR/boot.log" 2>&1
