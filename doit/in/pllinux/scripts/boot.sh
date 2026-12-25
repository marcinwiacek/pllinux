#!/app/busybox/current/bin/sh
# Script for running during system start from boot service (started from init from initramfs)

if [ ! -d "/log" ]; then
  echo "Cannot be run from host"
  return
fi

case $PATH in
  *bash* ) echo "Cannot be started from working system"; return;
esac

export PATH=/app/busybox/current/bin:/app/busybox/current/sbin

#enable when want to see more from dynamic loader code
#export LD_PLLINUX_DEBUG=1

# check root filesystem and make it rw
KERNEL_PARAMS=$(/app/busybox/current/bin/cat /proc/cmdline $X | /app/busybox/current/bin/tr " ")
ROOT_DEVICE_ID=""
for PARAM in $KERNEL_PARAMS
do
  if [ "${PARAM:0:5}" == "root=" ]; then
     ROOT_DEVICE_ID=${PARAM#root=}
  fi
done
if [ "$ROOT_DEVICE_ID" != "" ] && [ "$ROOT_DEVICE_ID" != "rsync" ]; then
  ROOT_DEVICE_NAME=$(/app/busybox/current/sbin/blkid | /app/busybox/current/bin/grep ${ROOT_DEVICE_ID#UUID=})
  if [ -f "/forcefsck" ]; then
    /app/e2fsprogs/current/sbin/fsck.ext4 ${ROOT_DEVICE_NAME%%:*} -f
    /app/busybox/current/bin/mount -o remount $ROOT_DEVICE_ID /
    rm /forcefsck
  else
    /app/e2fsprogs/current/sbin/fsck.ext4 ${ROOT_DEVICE_NAME%%:*}
    /app/busybox/current/bin/mount -o remount $ROOT_DEVICE_ID /
  fi
fi

# automatic loading kernel modules for found hardware
LIST=" "
LIST_MOD=" "
while read -r line; do
  MODULE_ID=$(/app/busybox/current/bin/cat $line 2> /dev/null)
  case $MODULE_ID in
  *:*) case $LIST in
         *$MODULE_ID*) ;;
         *) LIST="${LIST}$MODULE_ID "
            LISTMOD="${LIST_MOD}$line "
       esac
       ;;
  *) LISTMOD="${LIST_MOD}$line "
  esac
done <<< $(/app/busybox/current/bin/find -L /sys/bus/* -maxdepth 3 -name modalias )
$(/app/kmod/current/sbin/modprobe -a $LIST 2> /dev/null)

#setup for handling different scripts and binary files
#(when something is found in the file, we run correct app giving file as param into it)
#in the future this config will be moved to pllinux script
mount binfmt_misc -t binfmt_misc /proc/sys/fs/binfmt_misc
cd /proc/sys/fs/binfmt_misc
echo ':bash:M::#!/bin/bash::/app/bash/current/bin/bash:' > register
echo ':bash2:M::#! /bin/bash::/app/bash/current/bin/bash:' > register
echo ':env:M::#!/usr/bin/env::/app/pllinux/current/scripts/shebang.sh:' > register
echo ':sh:M::#!/bin/sh::/app/busybox/current/bin/sh:' > register
echo ':sh2:M::#! /bin/sh::/app/busybox/current/bin/sh:' > register # in MC binary, but don't enable, because strange things happen
echo ':perl1:M::#!/usr/bin/perl::/app/perl/current/bin/perl:' > register
echo ':perl2:M::#! /usr/bin/perl::/app/perl/current/bin/perl:' > register
echo ':perl3:M::#!/usr/local/bin/perl::/app/perl/current/bin/perl:' > register
echo ':python:M::#!/usr/bin/python3::/app/python/current/bin/python3:' > register

# firewall rules
/app/nftables/current/sbin/nft -f /etc/network/nftables/inet-filter.nft

# few boring mounts
# /app/util-linux/current/bin/mount tmpfs -t tmpfs -o rw,noatime,nosuid,noexec,mode=1777 /tmp
# /app/util-linux/current/bin/mount tmpfs -t tmpfs -o rw,noatime,nosuid,noexec,nodev /tmp
/app/util-linux/current/bin/mount tmpfs -t tmpfs -o rw,noatime,nosuid,nodev /tmp
/app/busybox/current/bin/chmod a+t /tmp

mkdir /dev/pts
/app/util-linux/current/bin/mount devpts -t devpts -o rw,noatime,nosuid,noexec,mode=620,gid=5 /dev/pts

mkdir /dev/shm
/app/util-linux/current/bin/mount tmpfs -t tmpfs -o rw,nosuid,nodev /dev/shm

# /app/util-linux/current/bin/mount tmpfs -t tmpfs -o rw,noatime,nosuid,noexec,mode=1777 /log/tmp
# in theory zram0 should compress everything automatically
echo lz4 > /sys/block/zram0/comp_algorithm
echo 1G > /sys/block/zram0/disksize
/app/e2fsprogs/current/sbin/mkfs.ext4 /dev/zram0 > /dev/null
/app/util-linux/current/bin/mount /dev/zram0 /log/tmp -o rw,noatime,nosuid,noexec > /dev/null

# allow propagating /mnt mount into bwrap sandboxes
/app/util-linux/current/bin/mount --make-shared /mnt

# access to dinit for non-root users
/app/busybox/current/bin/busybox chmod a+rw /run/dinitctl

if [ ! -x /app/glibc/current/lib/ld-linux-x86-64.so.2 ]; then
  echo "/app/glibc/current/lib/ld-linux-x86-64.so.2 not executable. Fixing"
  chmod a+x /app/glibc/current/lib/ld-linux-x86-64.so.2
fi

# starts and configures automatic mounting devices (USB pendrives, memory cards, etc.)
# (enable mdev on request and process already connected devices)
/app/busybox/current/bin/echo /app/busybox/current/sbin/mdev > /proc/sys/kernel/hotplug
# fixme: mdev -s seems to make problems when running from ISO
/app/busybox/current/sbin/mdev -s

# automatic loading kernel modules for found hardware
# we do it second time because of USB (only?)
LIST2=""
while read -r line; do
  case $LIST_MOD in
  *$line*) ;;
  *) MODULE_ID=$(/app/busybox/current/bin/cat $line 2> /dev/null)
     case $MODULE_ID in
     *:*) LIST2="${LIST2}$MODULE_ID "
     esac
  esac
done <<< $(/app/busybox/current/bin/find -L /sys/bus/* -maxdepth 3 -name modalias )
$(/app/kmod/current/sbin/modprobe -a $LIST2 2> /dev/null)

# short story - glib GDBUS needs system DBUS in this location
mkdir /run/dbus
chmod a+rwx /run/dbus

mkdir /run/NetworkManager
ln -s /etc/network/networkmanager/devices /run/NetworkManager/devices
echo > /run/NetworkManager/resolv.conf

/app/dinit/current/bin/dinitctl start syslogd
/app/dinit/current/bin/dinitctl start udev
/app/eudev/current/bin/udevadm trigger
/app/dinit/current/bin/dinitctl start dbus
/app/dinit/current/bin/dinitctl start nm-dispatcher
/app/dinit/current/bin/dinitctl start NetworkManager
/app/busybox/current/ifdown eth0 2> /dev/null
/app/busybox/current/ifdown usb0 2> /dev/null
/app/busybox/current/ifdown lo 2> /dev/null

# setting config from user
/app/pllinux/current/pllinux BOOT

# just permissions - need to setup it after pllinux (it can load graphic card modules)
# in near future it should be reviewed and done from mdev?
#/app/busybox/current/bin/chmod a+rwx /dev/null
#/app/busybox/current/bin/mknod -m a+rw /dev/null c 1 3
#/app/busybox/current/bin/chown root:root /dev/null
#/app/busybox/current/bin/chmod a+rw /dev/null
#/app/busybox/current/bin/chmod a+rw /dev/zero
#/app/busybox/current/bin/chmod a+rw /dev/full
#/app/busybox/current/bin/chmod a+rw /dev/input/*
#/app/busybox/current/bin/chmod a+rw /dev/tty*
#/app/busybox/current/bin/chmod a+rw /dev/fb0
#/app/busybox/current/bin/chmod a+rw /dev/ptmx
#/app/busybox/current/bin/chmod a+rwx /dev/dri
#/app/busybox/current/bin/chmod a+rwx /dev/dri/card0
#/app/busybox/current/bin/chmod a+rwx /dev/dri/renderD128
#/app/busybox/current/bin/chmod a+rwx /dev/snd
#/app/busybox/current/bin/chmod a+rw /dev/snd/*

# sound
if [ -d "/app/alsa-utils" ]; then
  /app/alsa-utils/current/sbin/alsactl -s init
fi

# when something crash, let's dump it into /tmp with process ID and exec name
# with kernel 6... not found error
/app/busybox/current/sbin/sysctl -e kernel.core_pattern=/tmp/core.%e.%p | true

echo 500 > /proc/sys/kernel/printk_ratelimit
echo 1000 > /proc/sys/kernel/printk_ratelimit_burst
