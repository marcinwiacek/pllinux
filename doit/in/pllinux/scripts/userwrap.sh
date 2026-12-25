#!/app/busybox/current/bin/sh
# Creates bwrap for user. Version from 19 Jul 2026. Part of PLLINUX
# Options: mnt - user has got access to /mnt
#          network - access to net
#          ignorepathorder - PATH will setup according to app order, not according to the order from packages
#          reset|services - access to the /app/dinit
#          app - user has got access to everything in /app
#          "app name1 ver1:name2 ver2:name3 ver3" - access to apps
# Example: mnt "app mc current:bash current"

if [ ! -d "/log" ]; then
  echo "Cannot be run from host"
  return
fi

#echo shell name $2

# green [time] user:folder $
# OR
# green [time] user:folder amber git branch name $
export PS1="\[\e[32m\][\t] $USER:\w\$(if [ -f "/app/git/current/bin/git" ] && git rev-parse --git-dir > /dev/null 2>&1; then echo -n \" \[\e[33m\]\";git branch --show-current; fi) $ \[\e[0m\]"
# export PS1="\[\e[32m\][\t] $USER:\w $ \[\e[0m\]"

processesall=0
for ARG in "$@"
do
  if [ "$ARG" = "processesall" ]; then processesall=1; fi
done
if [ "$processesall" = 1 ]; then
  PARAMS="$PARAMS --unshare-user-try --unshare-ipc --unshare-net --unshare-uts --unshare-cgroup-try "
else
  PARAMS="$PARAMS --unshare-all "
fi
PARAMS="$PARAMS --dev-bind /dev /dev "
#PARAMS="$PARAMS --dev /dev/null "
#PARAMS="$PARAMS --dev dev "
#for DEV in $(/app/busybox/current/bin/ls /dev); do
#  nvme*|fb0|log|mapper|dri|tty*|input)
#  case $DEV in
#  nvme*|fb0|log|mapper|dri|input|pts)
#    PARAMS="$PARAMS --dev-bind-try /dev/$DEV /dev/$DEV"
#  esac
#done
PARAMS="$PARAMS --tmpfs tmp "
PARAMS="$PARAMS --bind /bin bin "
PARAMS="$PARAMS --bind /home/$USER home "
PARAMS="$PARAMS --ro-bind /etc/localtime /etc/localtime "
PARAMS="$PARAMS --ro-bind /etc/hostname /etc/hostname "
PARAMS="$PARAMS --ro-bind /etc/hosts /etc/hosts "
PARAMS="$PARAMS --ro-bind /etc/x11 /etc/x11 "
PARAMS="$PARAMS --ro-bind /etc/alsa /etc/alsa "
PARAMS="$PARAMS --ro-bind /etc/group /etc/group "
PARAMS="$PARAMS --ro-bind /etc/wayland /etc/wayland "
PARAMS="$PARAMS --ro-bind /etc/glibc /etc/glibc "
PARAMS="$PARAMS --ro-bind /etc/vulkan /etc/vulkan "
PARAMS="$PARAMS --ro-bind /sys sys "
#PARAMS="$PARAMS --ro-bind /usr usr "
PARAMS="$PARAMS --ro-bind /lib64 lib64 "
allapp=0
deps=""
path=""
shell=""

ignorepathorder=0
for ARG in "$@"
do
  if [ "$ARG" = "ignorepathorder" ]; then
    ignorepathorder=1
  fi
  if [ "$ARG" = "services" ] || [ "$ARG" = "reset" ]; then 
     deps="$deps:dinit current"; 
     PARAMS="$PARAMS --bind run run "
  fi
  if [ "$ARG" = "proc" ] || [ "$ARG" = "processesall" ]; then 
     PARAMS="$PARAMS --proc proc "
  fi
  if [ "$ARG" = "mnt" ]; then PARAMS="$PARAMS --bind mnt mnt " ; fi
  if [ "$ARG" = "network" ]; then PARAMS="$PARAMS --share-net --ro-bind /etc/resolv.conf /etc/resolv.conf " ; fi
  if [ "${ARG:0:3}" = "app" ]; then
    if [ "$ARG" = "app" ]; then
      allapp=1;
    else
      deps="$deps:${ARG:4}";
    fi
  fi
done
if [ "$allapp" = "1" ] || [ "$1" = "1" ]; then
  for APP_NAME in $(/app/busybox/current/bin/ls /app); do
    deps="$deps$APP_NAME current:"
  done
else
  deps="$deps:bubblewrap current"
fi
while true; do
  complete=1
  IFS=":"
  for DEP in $deps
  do
    if [ -n "$DEP" ]; then
      IFS=" " read -r APP_NAME APP_VER << EOF
$DEP
EOF
      if [ -e "/app/${APP_NAME}/${APP_VER}/readme.md" ]; then
        sectionDeps=0
        sectionPath=0
        sectionPathFirst=0
        sectionShell=0
        while read -r line; do
          if [ "$line" = "**PATH**" ]; then
            sectionPath=1
          elif [ "$line" = "**PATH_First**" ]; then
            sectionPathFirst=1
          elif [ "$line" = "**SHELL**" ]; then
            sectionShell=1
          elif [ "$line" = "**Deps**" ]; then
            sectionDeps=1
          elif [ "$line" = "" ]; then
            sectionDeps=0;
            sectionPath=0;
            sectionPathFirst=0;
            sectionShell=0;
          elif [ "$sectionDeps" = 1 ]; then
            case $deps in
              *$line* )
                ;;
               * )
                complete=0
                deps=$deps:$line
                ;;
            esac
          elif [ "$sectionShell" = 1 ]; then
            shell=/app/${APP_NAME}/${APP_VER}/$line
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
                path=/app/${APP_NAME}/${APP_VER}$folder
              else
                case $path in
                  */app/${APP_NAME}/${APP_VER}$folder* )
                      ;;
                  * )
                      if [ "$sectionPathFirst" = 1 ] && [ "$ignorepathorder" = 0 ]; then
                        path=/app/${APP_NAME}/${APP_VER}$folder:$path
                      else
                        path=$path:/app/${APP_NAME}/${APP_VER}$folder
                      fi
                      ;;
                esac
              fi
            done
          fi
        done < /app/${APP_NAME}/${APP_VER}/readme.md
      fi
    fi
  done
  if [ "$complete" = 1 ]; then break; fi
done
if [ "$1" = "1" ] || [ "$allapp" = "1" ]; then
  PARAMS="$PARAMS --ro-bind app app "
else
  IFS=":"
  for DEP in $deps
  do
    if [ -n "$DEP" ]; then
      IFS=" " read -r APP_NAME APP_VER << EOF
$DEP
EOF
      if [ -d "/app/${APP_NAME}/${APP_VER}" ]; then
#        echo "You don't have app ${APP_NAME} ${APP_VER} in the /app (from dependency). Skipping. Some apps can not work."
#      else
        PARAMS="$PARAMS --ro-bind app/${APP_NAME}/${APP_VER} app/${APP_NAME}/${APP_VER} "
      fi
    fi
  done
fi
if [ "$2" != "" ]; then shell=$2; fi
PARAMS="$PARAMS --setenv TZ Europe/Warsaw "
PARAMS="$PARAMS --setenv PATH $path "
PARAMS="$PARAMS --setenv SHELL $shell "
PARAMS="$PARAMS --setenv TERMINFO /app/ncurses/current/share/terminfo "
PARAMS="$PARAMS --setenv TZDIR /app/tzdb/current/usr/share/zoneinfo "
PARAMS="$PARAMS --setenv TERM linux "
PARAMS="$PARAMS --setenv LANG $(/app/pllinux/current/pllinux LANG) "
PARAMS="$PARAMS --setenv LANGUAGE $(/app/pllinux/current/pllinux LANG) "
IFS="/"
LAST=""
for PART in $shell
do
  LAST=$PART;
done
PARAMS="$PARAMS --setenv HOME /home/app "
if [ ! -d /home/$USER/app ]; then /app/busybox/current/bin/mkdir /home/$USER/app; fi
#echo "$PARAMS"
cd /
IFS=" "
if [ "$LAST" = "" ]; then
  echo "User doesn't have app with shell (like busybox)"
fi

if [ "$1" = "1" ]; then
  if [ $2 != "" ]; then shell=$2; fi
  export TZ=Europe/Warsaw
  export PATH=$path
  export SHELL=$shell
  export TERMINFO=/app/ncurses/current/share/terminfo
  export TZDIR=/app/tzdb/current/usr/share/zoneinfo
  export TERM=linux
  export LANG=$(/app/pllinux/current/pllinux LANG)
  export LANGUAGE=$(/app/pllinux/current/pllinux LANG)
  export HOME=/home/$USER/app
  cd /home/$USER
  $LAST
else
  PARAMS="$PARAMS --chdir /home "
  PARAMS="$PARAMS -- $LAST"
  /app/bubblewrap/current/bin/bwrap $PARAMS
fi
