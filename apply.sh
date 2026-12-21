#!/system/bin/sh
# Thermal Relax - switch the thermal ceilings on or off.
# usage: apply.sh on | off | status | trips
#
# Two environment variables exist for the offline test harness:
#   TR_STATE_DIR   state folder      (default /data/adb/thermal_relax)
#   TR_SYSFS       thermal class dir (default /sys/class/thermal)

STATE_DIR=${TR_STATE_DIR:-/data/adb/thermal_relax}
SYS=${TR_SYSFS:-/sys/class/thermal}
CONF="$STATE_DIR/config"
BAK="$STATE_DIR/backup"
DISABLED_LIST="$STATE_DIR/disabled.list"

TARGET_TEMP=120000
PROTECT_CRITICAL=1
STOP_THERMAL_HAL=0
DISABLE_MODES=0
DAEMONS="mi_thermald vendor.mi_thermald thermal-engine vendor.thermal-engine"

# printed by status and by the Action button; also shipped as WARNING.txt
WARNING="This module can power the phone off completely when several apps are open, even while it stays cool. It is more likely with other performance or thermal mods active. Remove it and reboot if that happens. Do not install it on a device you depend on."

STOP_BIN=/system/bin/stop
START_BIN=/system/bin/start
[ -x "$STOP_BIN" ] || STOP_BIN=stop
[ -x "$START_BIN" ] || START_BIN=start

mkdir -p "$STATE_DIR" 2>/dev/null

# read the first line of a file into REPLY without spawning a process
read_first() {
  REPLY=""
  [ -r "$1" ] && read -r REPLY < "$1" 2>/dev/null
  return 0
}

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
  [ "$DISABLE_MODES" = "1" ] || DISABLE_MODES=0
}

# battery current and voltage zones: never touched, they are not temperature limits
is_battery_zone() {
  case "$1" in
    *bcl*|*ibat*|*vbat*|*vph*|*vbus*) return 0 ;;
  esac
  return 1
}

# only a zone whose type reads like a temperature sensor may set the temperature tile
is_temp_type() {
  case "$1" in
    *cpu*|*gpu*|*soc*|*tsens*|*therm*|*temp*|*skin*|*core*|*cpuss*|*nsp*|*ddr*) return 0 ;;
    *camera*|*video*|*mdm*|*modem*|*quiet*|*xo*|*pa-*|*lpi*|*sdr*|*disp*|*apc*|*q6*) return 0 ;;
    *batt*|*mmw*|*aoss*|*npu*|*cwlan*|*audio*) return 0 ;;
  esac
  return 1
}

daemon_state() {
  svc=$(getprop "init.svc.$1" 2>/dev/null)
  case "$svc" in
    running|restarting) echo running ;;
    stopped) echo stopped ;;
    '') pidof "$1" >/dev/null 2>&1 && echo running || echo absent ;;
    *) echo "$svc" ;;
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

# The thermal HAL is its own switch: stopping it takes the framework's temperature
# readings away, so it only happens when the config asks for it. Some ROMs have
# init restart the service straight away; we check, and the state file records
# what actually happened instead of what we asked for.
hal_switch() {
  if [ "$STOP_THERMAL_HAL" = "1" ]; then
    [ "$(daemon_state vendor.thermal-hal)" = "absent" ] && return 0
    "$STOP_BIN" vendor.thermal-hal >/dev/null 2>&1
    sleep 2
    if [ "$(daemon_state vendor.thermal-hal)" = "running" ]; then
      printf 'restarted\n' > "$STATE_DIR/hal.state"
    else
      printf 'stopped\n' > "$STATE_DIR/hal.state"
    fi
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

# keep the stock value of every zone we are about to change, so "off" can put it back
backup_zone() {
  z="$1"
  zn=${z##*/}
  mkdir -p "$BAK" 2>/dev/null
  if [ "$DISABLE_MODES" = "1" ] && [ -w "$z/mode" ] && [ ! -f "$BAK/$zn.mode" ]; then
    read_first "$z/mode"
    printf '%s\n' "$REPLY" > "$BAK/$zn.mode"
  fi
  for tp in "$z"/trip_point_*_temp; do
    [ -r "$tp" ] || continue
    b="$BAK/$zn.${tp##*/}"
    if [ ! -f "$b" ]; then
      read_first "$tp"
      printf '%s\n' "$REPLY" > "$b"
    fi
  done
}

# put back every mode the module disabled (including the ones an older build
# disabled before the backup list existed) and forget the list
restore_disabled_modes() {
  [ -d "$BAK" ] || return 0
  for b in "$BAK"/*.mode; do
    [ -f "$b" ] || continue
    zn=${b##*/}
    zn=${zn%.mode}
    z="$SYS/$zn"
    [ -d "$z" ] && [ -w "$z/mode" ] || continue
    read_first "$b"
    printf '%s\n' "$REPLY" > "$z/mode" 2>/dev/null
    rm -f "$b"
  done
  rm -f "$DISABLED_LIST"
}

thermal_on() {
  load_config
  stop_daemons
  hal_switch
  mkdir -p "$BAK" 2>/dev/null
  # turning the mode switch back off re-enables the zones we disabled last time
  [ "$DISABLE_MODES" = "1" ] || restore_disabled_modes
  rm -f "$DISABLED_LIST"
  for z in "$SYS"/thermal_zone*; do
    [ -d "$z" ] || continue
    read_first "$z/type"
    is_battery_zone "$REPLY" && continue
    zn=${z##*/}
    backup_zone "$z"
    if [ "$DISABLE_MODES" = "1" ] && [ -w "$z/mode" ]; then
      printf 'disabled\n' > "$z/mode" 2>/dev/null
      printf '%s\n' "$zn" >> "$DISABLED_LIST"
    fi
    for tp in "$z"/trip_point_*_temp; do
      [ -w "$tp" ] || continue
      read_first "$tp"
      cur=$REPLY
      case "$cur" in ''|*[!0-9]*) continue ;; esac
      tt=${tp%_temp}_type
      if [ "$PROTECT_CRITICAL" = "1" ] && [ -r "$tt" ]; then
        read_first "$tt"
        [ "$REPLY" = "critical" ] && continue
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

# restore from the backup folder itself, so every value the module changed comes
# back even if a zone has since been dropped from the apply loop
thermal_off() {
  start_daemons
  start_hal
  if [ -d "$BAK" ]; then
    for b in "$BAK"/*.mode; do
      [ -f "$b" ] || continue
      zn=${b##*/}
      zn=${zn%.mode}
      z="$SYS/$zn"
      [ -d "$z" ] && [ -w "$z/mode" ] || continue
      read_first "$b"
      printf '%s\n' "$REPLY" > "$z/mode" 2>/dev/null
    done
    for b in "$BAK"/*.trip_point_*_temp; do
      [ -f "$b" ] || continue
      name=${b##*/}
      zn=${name%%.*}
      tp=${name#*.}
      z="$SYS/$zn"
      [ -d "$z" ] || continue
      p="$z/$tp"
      [ -w "$p" ] || continue
      read_first "$b"
      printf '%s\n' "$REPLY" > "$p" 2>/dev/null
    done
  fi
  rm -rf "$BAK" "$DISABLED_LIST" 2>/dev/null
  printf 'off\n' > "$STATE_DIR/state"
  date '+%Y-%m-%d %H:%M' > "$STATE_DIR/since" 2>/dev/null
  thermal_status
}

# cheap: state, settings, zone counts, temperatures, daemons. No trip-point walk.
thermal_status() {
  load_config
  read_first "$STATE_DIR/state"
  st=$REPLY
  [ -z "$st" ] && st=unknown
  read_first "$STATE_DIR/since"
  echo "state=$st"
  echo "since=$REPLY"
  echo "target=$TARGET_TEMP"
  echo "protect_critical=$PROTECT_CRITICAL"
  echo "stop_thermal_hal=$STOP_THERMAL_HAL"
  echo "disable_modes=$DISABLE_MODES"
  echo "warning=$WARNING"

  halnow=$(daemon_state vendor.thermal-hal)
  halreq=0
  [ -f "$STATE_DIR/hal.state" ] && halreq=1
  echo "hal_stopped_by_module=$halreq"
  if [ "$halreq" = "1" ]; then
    if [ "$halnow" = "running" ]; then
      echo "hal_held=0"
      echo "hal_note=restarted_by_init"
    else
      echo "hal_held=1"
      echo "hal_note=held"
    fi
  else
    echo "hal_held=0"
    echo "hal_note=none"
  fi

  zdm=0
  if [ -f "$DISABLED_LIST" ]; then
    while read -r ln; do
      [ -n "$ln" ] && zdm=$((zdm + 1))
    done < "$DISABLED_LIST"
  fi

  zt=0; zb=0; zoff=0; zro=0; tmax=0; tmaxz=""; tbatt=0; rej=""; nrej=0
  for z in "$SYS"/thermal_zone*; do
    [ -d "$z" ] || continue
    zt=$((zt + 1))
    read_first "$z/type"
    type=$REPLY
    if is_battery_zone "$type"; then
      zb=$((zb + 1))
      continue
    fi
    if [ -r "$z/mode" ]; then
      read_first "$z/mode"
      [ "$REPLY" = "disabled" ] && zoff=$((zoff + 1))
    fi
    [ -w "$z/mode" ] || zro=$((zro + 1))
    [ -r "$z/temp" ] || continue
    read_first "$z/temp"
    v=$REPLY
    case "$v" in ''|*[!0-9]*) continue ;; esac
    case "$type" in
      *batt*)
        if [ "$v" -gt 0 ] && [ "$v" -le 150000 ] && [ "$v" -gt "$tbatt" ]; then
          tbatt=$v
        fi
        continue
        ;;
    esac
    if ! is_temp_type "$type" || [ "$v" -le 0 ] || [ "$v" -gt 150000 ]; then
      if [ "$nrej" -lt 3 ]; then
        rej="$rej $type:$v"
        nrej=$((nrej + 1))
      fi
      continue
    fi
    if [ "$v" -gt "$tmax" ]; then
      tmax=$v
      tmaxz=$type
    fi
  done

  echo "zones_total=$zt"
  echo "zones_battery=$zb"
  echo "zones_off=$zoff"
  echo "zones_disabled_by_module=$zdm"
  echo "zones_readonly=$zro"
  echo "temp_max=$tmax"
  echo "temp_max_zone=$tmaxz"
  echo "temp_battery=$tbatt"
  echo "temp_rejected=$rej"
  echo "daemon_mi_thermald=$(daemon_state mi_thermald)"
  echo "daemon_thermal_engine=$(daemon_state thermal-engine)"
  echo "daemon_thermal_hal=$halnow"
}

# expensive: every trip point, so the page asks for it once instead of every poll
thermal_trips() {
  load_config
  trips=0; trat=0; tcrit=0; zel=0; zat=0
  for z in "$SYS"/thermal_zone*; do
    [ -d "$z" ] || continue
    read_first "$z/type"
    is_battery_zone "$REPLY" && continue
    zel=$((zel + 1))
    zone_hit=0
    for tp in "$z"/trip_point_*_temp; do
      [ -e "$tp" ] || continue
      trips=$((trips + 1))
      read_first "$tp"
      v=$REPLY
      case "$v" in ''|*[!0-9]*) continue ;; esac
      if [ "$v" = "$TARGET_TEMP" ]; then
        trat=$((trat + 1))
        zone_hit=1
      fi
      tt=${tp%_temp}_type
      if [ -r "$tt" ]; then
        read_first "$tt"
        [ "$REPLY" = "critical" ] && tcrit=$((tcrit + 1))
      fi
    done
    [ "$zone_hit" = "1" ] && zat=$((zat + 1))
  done
  echo "trips=$trips"
  echo "trips_at_target=$trat"
  echo "zones_at_target=$zat"
  echo "zones_eligible=$zel"
  echo "trips_critical=$tcrit"
}

case "$1" in
  on) thermal_on ;;
  off) thermal_off ;;
  status) thermal_status ;;
  trips) thermal_trips ;;
  *) echo "usage: apply.sh on|off|status|trips" ;;
esac
