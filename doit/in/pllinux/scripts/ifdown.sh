#!/app/busybox/current/bin/sh
# Script run from ifdown from busybox (sym-linked from /etc/network/if-down.d) - should clean settings on network device
# Ignored with NetworkManager
# For removing in the future

if [ ! -d "/log" ]; then
  echo "Cannot be run from host"
  return
fi

echo running on $IFACE
killall udhcpc
ip -4 addr flush dev $IFACE
ip link set dev $IFACE down
