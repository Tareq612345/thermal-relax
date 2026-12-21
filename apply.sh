#!/system/bin/sh
# Thermal Relax - switch the thermal ceilings on or off.
# usage: apply.sh on | off | status
#
# Two environment variables exist for the offline test harness:
#   TR_STATE_DIR   state folder      (default /data/adb/thermal_relax)
#   TR_SYSFS       thermal class dir (default /sys/class/thermal)

STATE_DIR=${TR_STATE_DIR:-/data/adb/thermal_relax}
SYS=${TR_SYSFS:-/sys/class/thermal}
CONF="$STATE_DIR/config"
BAK="$STATE_DIR/backup"

TARGET_TEMP=120000
PROTECT_CRITICAL=1
STOP_THERMAL_HAL=0
DAEMONS="mi_thermald vendor.mi_thermald thermal-engine vendor.thermal-engine"

STOP_BIN=/system/bin/stop
START_BIN=/system/bin/start
[ -x "$STOP_BIN" ] || STOP_BIN=stop
[ -x "$START_BIN" ] || START_BIN=start

mkdir -p "$STATE_DIR" 2>/dev/null

load_config() {
  if [ -f "$CONF" ]; then
    . "$CONF" 2>/dev/null
  fi
  case "$TARGET_TEMP" in
    ''|*[!0-9]*) TARGET_TEMP=120000 ;;
  esac
  [ "$TARGET_TEMP" -lt 70000 ] && TARGET_TEMP=70000
  [ "$TARGET_TEMP" -gt 150000 ] && TARGET_TEMP=150000
  [ "$PROTECT_CRITICAL" = "0" ] || PROTECT_CRITICAL=1
  [ "$STOP_THERMAL_HAL" = "1" ] || STOP_THERMAL_HAL=0
}

# battery current and voltage zones: never touched, they are not temperature limits
is_battery_zone() {
  case "$1" in
    *bcl*|*ibat*|*vbat*) return 0 ;;
  esac
  return 1
}

daemon_state() {
  s=$(getprop "init.svc.$1" 2>/dev/null)
  case "$s" in
    running|restarting) echo running ;;
    stopped) echo stopped ;;
    '') pidof "$1" >/dev/null 2>&1 && echo running || echo absent ;;
    *) echo "$s" ;;
  esac
}

stop_daemons() {
  DAEMONS_STOPPED=0
  for d in $DAEMONS; do
    [ "$(daemon_state "$d")" = "absent" ] && continue
    "$STOP_BIN" "$d" >/dev/null 2>&1
    DAEMONS_STOPPED=$((DAEMONS_STOPPED + 1))
  done
}

start_daemons() {
  for d in $DAEMONS; do
    [ "$(daemon_state "$d")" = "absent" ] && continue
    "$START_BIN" "$d" >/dev/null 2>&1
  done
}

# keep the stock value of every zone we are about to change, so "off" can put it back
backup_zone() {
  z="$1"
  zn=${z##*/}
  mkdir -p "$BAK" 2>/dev/null
  if [ -r "$z/mode" ] && [ ! -f "$BAK/$zn.mode" ]; then
    cat "$z/mode" > "$BAK/$zn.mode" 2>/dev/null
  fi
  for tp in "$z"/trip_point_*_temp; do
    [ -r "$tp" ] || continue
    b="$BAK/$zn.${tp##*/}"
    [ -f "$b" ] || cat "$tp" > "$b" 2>/dev/null
  done
}

# the thermal HAL is its own switch: stopping it takes the framework's temperature
# readings away, so it only happens when the config asks for it
hal_switch() {
  if [ "$STOP_THERMAL_HAL" = "1" ]; then
    [ "$(daemon_state vendor.thermal-hal)" = "absent" ] && return 0
    "$STOP_BIN" vendor.thermal-hal >/dev/null 2>&1
    printf 'stopped\n' > "$STATE_DIR/hal.state"
  elif [ -f "$STATE_DIR/hal.state" ]; then
    "$START_BIN" vendor.thermal-hal >/dev/null 2>&1
    rm -f "$STATE_DIR/hal.state"
  fi
}

start_hal() {
  [ -f "$STATE_DIR/hal.state" ] || return 0
  "$START_BIN" vendor.thermal-hal >/dev/null 2>&1
  rm -f "$STATE_DIR/hal.state"
}

thermal_on() {
  load_config
  stop_daemons
  hal_switch
  mkdir -p "$BAK" 2>/dev/null
  for z in "$SYS"/thermal_zone*; do
    [ -d "$z" ] || continue
    t=$(cat "$z/type" 2>/dev/null)
    is_battery_zone "$t" && continue
    backup_zone "$z"
    [ -w "$z/mode" ] && printf 'disabled\n' > "$z/mode" 2>/dev/null
    for tp in "$z"/trip_point_*_temp; do
      [ -w "$tp" ] || continue
      cur=$(cat "$tp" 2>/dev/null)
      case "$cur" in ''|*[!0-9]*) continue ;; esac
      tt=${tp%_temp}_type
      if [ "$PROTECT_CRITICAL" = "1" ] && [ -r "$tt" ]; then
        [ "$(cat "$tt" 2>/dev/null)" = "critical" ] && continue
      fi
      if [ "$cur" -gt 0 ] && [ "$cur" -lt "$TARGET_TEMP" ]; then
        printf '%s\n' "$TARGET_TEMP" > "$tp" 2>/dev/null
      fi
    done
  done
  printf 'on\n' > "$STATE_DIR/state"
  date '+%Y-%m-%d %H:%M' > "$STATE_DIR/since" 2>/dev/null
  thermal_status
}

thermal_off() {
  start_daemons
  start_hal
  for z in "$SYS"/thermal_zone*; do
    [ -d "$z" ] || continue
    t=$(cat "$z/type" 2>/dev/null)
    is_battery_zone "$t" && continue
    zn=${z##*/}
    if [ -w "$z/mode" ]; then
      if [ -r "$BAK/$zn.mode" ]; then
        cat "$BAK/$zn.mode" > "$z/mode" 2>/dev/null
      else
        printf 'enabled\n' > "$z/mode" 2>/dev/null
      fi
    fi
    for tp in "$z"/trip_point_*_temp; do
      [ -w "$tp" ] || continue
      b="$BAK/$zn.${tp##*/}"
      [ -r "$b" ] && cat "$b" > "$tp" 2>/dev/null
    done
  done
  rm -rf "$BAK" 2>/dev/null
  printf 'off\n' > "$STATE_DIR/state"
  date '+%Y-%m-%d %H:%M' > "$STATE_DIR/since" 2>/dev/null
  thermal_status
}

thermal_status() {
  load_config
  st=$(cat "$STATE_DIR/state" 2>/dev/null)
  [ -z "$st" ] && st=unknown
  since=$(cat "$STATE_DIR/since" 2>/dev/null)
  echo "state=$st"
  echo "since=$since"
  echo "target=$TARGET_TEMP"
  echo "protect_critical=$PROTECT_CRITICAL"
  zt=0; zb=0; zoff=0; zreadonly=0; trips=0; trat=0; tcrit=0
  tmax=0; tmaxz=""; tbatt=0
  for z in "$SYS"/thermal_zone*; do
    [ -d "$z" ] || continue
    zt=$((zt + 1))
    t=$(cat "$z/type" 2>/dev/null)
    if is_battery_zone "$t"; then
      zb=$((zb + 1))
    else
      if [ -r "$z/mode" ]; then
        [ "$(cat "$z/mode" 2>/dev/null)" = "disabled" ] && zoff=$((zoff + 1))
      fi
      [ -w "$z/mode" ] || zreadonly=$((zreadonly + 1))
    fi
    if [ -r "$z/temp" ]; then
      v=$(cat "$z/temp" 2>/dev/null)
      case "$v" in
        ''|*[!0-9]*) : ;;
        *)
          case "$t" in
            *batt*) [ "$v" -gt "$tbatt" ] && tbatt=$v ;;
            *) [ "$v" -gt "$tmax" ] && { tmax=$v; tmaxz=$t; } ;;
          esac
          ;;
      esac
    fi
    for tp in "$z"/trip_point_*_temp; do
      [ -e "$tp" ] || continue
      trips=$((trips + 1))
      v=$(cat "$tp" 2>/dev/null)
      case "$v" in
        ''|*[!0-9]*) continue ;; esac
      [ "$v" = "$TARGET_TEMP" ] && trat=$((trat + 1))
      tt=${tp%_temp}_type
      if [ -r "$tt" ] && [ "$(cat "$tt" 2>/dev/null)" = "critical" ]; then
        tcrit=$((tcrit + 1))
      fi
    done
  done
  echo "zones_total=$zt"
  echo "zones_battery=$zb"
  echo "zones_off=$zoff"
  echo "zones_readonly=$zreadonly"
  echo "trips=$trips"
  echo "trips_at_target=$trat"
  echo "trips_critical=$tcrit"
  echo "temp_max=$tmax"
  echo "temp_max_zone=$tmaxz"
  echo "temp_battery=$tbatt"
  echo "daemon_mi_thermald=$(daemon_state mi_thermald)"
  echo "daemon_thermal_engine=$(daemon_state thermal-engine)"
  echo "daemon_thermal_hal=$(daemon_state vendor.thermal-hal)"
  echo "stop_thermal_hal=$STOP_THERMAL_HAL"
  if [ -f "$STATE_DIR/hal.state" ]; then echo "hal_stopped_by_module=1"; else echo "hal_stopped_by_module=0"; fi
}

case "$1" in
  on) thermal_on ;;
  off) thermal_off ;;
  status) thermal_status ;;
  *) echo "usage: apply.sh on|off|status" ;;
esac
