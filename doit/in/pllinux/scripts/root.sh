#!/app/busybox/current/bin/sh
# Script for logging root from console

if [ ! -d "/log" ]; then
  echo "Cannot be run from host"
  return
fi

IFSORIG=$IFS

cd /

APP_LIST=$(/app/busybox/current/bin/ls /app)
path=""
for APP_NAME in $APP_LIST; do
  if [ -e "/app/${APP_NAME}/current/readme.md" ]; then
    sectionPath=0
    sectionPathFirst=0
    while read -r line; do
      if [ "$line" = "**PATH**" ]; then
        sectionPath=1
      elif [ "$line" = "**PATH_First**" ]; then
        sectionPathFirst=1
      elif [ "$line" = "" ]; then
        sectionPath=0;
        sectionPathFirst=0;
      elif [ "$sectionPath" = 1 ] || [ "$sectionPathFirst" = 1 ]; then
        IFS=":"
        for folder in $line
        do
          if [ "$folder" = "." ]; then
            folder=""
          else
            folder="/$folder"
          fi
          if [ "$path" = "" ]; then
            path=/app/${APP_NAME}/current$folder
          else
            if [ "$sectionPathFirst" = 1 ]; then
              path=/app/${APP_NAME}/current$folder:$path
            else
              path=$path:/app/${APP_NAME}/current$folder
            fi
          fi
        done
      fi
    done < /app/${APP_NAME}/current/readme.md
  fi
done

#export

#export LIBGL_ALWAYS_SOFTWARE=1
#export __GLX_VENDOR_LIBRARY_NAME=mesa
#export MESA_VK_DEVICE_SELECT=0
#export MESA_VK_DEVICE_SELECT=list
#export MESA_VK_DEVICE_SELECT=10005:0
#export VK_LOADER_DEBUG=all
#export VK_DRIVER_FILES=/app/mesa/current/share/vulkan/icd.d/radeon_icd.json
#export VK_DRIVER_FILES=/app/mesa/current/share/vulkan/icd.d/lvp_icd.x86_64.json
#export VK_DRIVER_FILES=/app/mesa/current/share/vulkan/icd.d/virtio_icd.x86_64.json
#export VK_DRIVER_FILES=/app/swiftshader/current/lib/vk_swiftshader_icd.json
#export DISPLAY=:0
#export TERM="linux"
export TZ=Europe/Warsaw
export LANG=$(/app/pllinux/current/pllinux LANG)
export LANGUAGE=$(/app/pllinux/current/pllinux LANG)
#export NCURSES_NO_UTF8_ACS=1
export PATH=$path
#export SHELL=/app/busybox/current/bin/sh
#export HOME=/other/app/sh
export SHELL=/app/bash/current/bin/bash
export HOME=/home/root/app
export TERMINFO=/app/ncurses/current/share/terminfo
export TZDIR=/app/tzdb/current/usr/share/zoneinfo
#export MODPROBE_OPTIONS="-d /app/kernel/current"
LAUNCH=$(/app/dbus/current/bin/dbus-launch)
echo $LAUNCH
IFS=$IFSORIG
read -r line <<< $LAUNCH
export $line
#export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/system_dbus_socket
mkdir $HOME 2> /dev/null

# red [time] user:folder #
# OR
# red [time] user:folder amber git branch name #
export PS1="\[\e[31m\][\t] root:\w\$(if [ -f "/app/git/current/bin/git" ] && /app/git/current/git rev-parse --git-dir > /dev/null 2>&1; then echo -n \" \[\e[33m\]\";/app/git/current/git branch --show-current; fi) # \[\e[0m\]"

#if [ "$(export DISPLAY)" != "" ]; then
#  echo "running root.sh2 " >> /tmp/runroot
#  exec bash
#  return
#fi

#if [ "$1" = "-c" ]; then
#  echo "running root.sh2 $@ " >> /tmp/runroot
#  exec /app/bash/current/bin/bash $@
#export LANG=$(/app/pllinux/current/pllinux LANG)
#  echo "running root.sh0 $@ " >> /tmp/runroot
#  echo "$(export DISPLAY)" >> /tmp/runroot
#  return
#fi
#if [ "$(export DISPLAY)" != "" ]; then
#  echo "running root.sh1 $@ " >> /tmp/runroot
#  return
#fi

cd /home/root
/app/bash/current/bin/bash $@
#bash
#sh
if [ "$1" != "-c" ]; then
  /app/kbd/current/bin/setfont -C $(/app/busybox/current/bin/tty) $(/app/pllinux/current/pllinux FONT)
  /app/kbd/current/bin/loadkeys -C $(/app/busybox/current/bin/tty) /app/kbd/current/share/keymaps/i386/$(/app/pllinux/current/pllinux KEYB)
fi
