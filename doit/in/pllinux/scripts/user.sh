#!/app/busybox/current/bin/sh
#Script for logging normal user from console

if [ ! -d "/log" ]; then
  echo "Cannot be run from host"
  return
fi

CONS=$(/app/busybox/current/bin/tty)
#echo User $USER on console $CONS

FEATURES=""
APPS=""
CLASSIC=0
SHELL_NAME=""

if [ -e "/etc/pllinux/pllinux.conf" ]; then
  while read -r line; do
    IFS="=" read -r PARAM_NAME PARAM_VALUE << EOF
$line
EOF
    case $PARAM_NAME in
    ${USER}_FEATURES )
      FEATURES="$PARAM_VALUE" ;;
    ${USER}_APPS )
      APPS="$PARAM_VALUE" ;;
    ${USER}_SHELL )
      SHELL_NAME="$PARAM_VALUE" ;;
    ${USER}_KEYB )
      /app/kbd/current/bin/loadkeys -C $CONS /app/kbd/current/share/keymaps/i386/$PARAM_VALUE ;;
    ${USER}_FONT )
      /app/kbd/current/bin/setfont -C $CONS $PARAM_VALUE ;;
    ${USER}_CLASSIC ) CLASSIC=1 ;;
    esac
  done < "/etc/pllinux/pllinux.conf"
fi

if [ "$APPS" = "" ] && [ "$CLASSIC" = 0 ]; then
  echo User $USER does not have any apps
else
  #/app/pllinux/current/scripts/userwrap.sh mnt reset net processes "app mc current:util-linux current:busybox current:openssl current:groff current"
  /app/pllinux/current/scripts/userwrap.sh $CLASSIC "$SHELL_NAME" $FEATURES "app $APPS"
fi
/app/kbd/current/bin/setfont -C $CONS $(/app/pllinux/current/pllinux FONT)
#/app/kbd/current/bin/loadkeys -C $CONS /app/kbd/current/share/keymaps/i386/$(/app/pllinux/current/pllinux KEYB)
