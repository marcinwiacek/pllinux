#!/app/busybox/current/bin/sh
# Script run from ifdown from busybox - should clean settings on network device
# Ignored with NetworkManager

if [ ! -d "/log" ]; then
  echo "Cannot be run from host"
  return
fi

echo running on $IFACE
killall udhcpc
ip -4 addr flush dev $IFACE
ip link set dev $IFACE down
