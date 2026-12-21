#!/system/bin/sh
# Sourced by the module installer (Magisk, KernelSU, KernelSU Next, APatch).

ui_print " "
ui_print "*******************************"
ui_print " Thermal Relax $(grep_prop version "$MODPATH/module.prop" 2>/dev/null)"
ui_print "*******************************"
ui_print " "

zones=$(ls -d /sys/class/thermal/thermal_zone* 2>/dev/null | wc -l)
ui_print "- Thermal zones found: $zones"

if [ "$zones" -lt 1 ]; then
  ui_print "! No thermal zones on this device."
  ui_print "! The module will install but cannot do anything."
fi

ui_print "- It turns itself on at the next boot."
ui_print "- Turn it off any time from the dashboard or the Action button."
ui_print " "
