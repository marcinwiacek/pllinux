#!/app/busybox/current/bin/sh
# Part of PLLINUX. Version from 6 Dec 2026. Creating binaries (from the source) and installing them in the PLLINUX partition. Tested on Debian "Trixie".

output="/mnt/x";  # directory with EXT4 partition, which will be / for new system. In other scripts equal to DIR variable
package="efivar"; # "fs" to build all, "fsmin" to build minimalistic working system, "iso" to build iso file or concrete name for package (busybox, nftables, etc.)
cpu_num=6; # how many CPU cores are used during compilation
dont_process_the_same_ver=0; # 1 - on; 0 - off; don't compile and install app, when the same version (even from other day) available
use_tmpfs=1; # 1 - some compilations will be done in RAM disk (currently excluded: kernel and gcc part); 0 - save all to disk
isofile="/mnt/host/iso.iso" # boot iso created with package iso

# options below shouldn't be probably changed
out="out"
if [ "$use_tmpfs" = "1" ]; then
  out="/tmp/doit" # in Debian this is tmpfs
  mkdir $out 2> /dev/null
fi
curdir=$(pwd)
prefix="$(date +"%y%m%d")_" # prefix for packages versions in /app in new system

IFSORIG=$IFS

# Check if makes sense to build the whole package
should_make() {
  packagename=$1
  packagever=$2

  if [ $dont_process_the_same_ver == "1" ]; then
    if [ ! -d "out/$packagename" ]; then
      return 0; // true
    fi
    dirlist=$(ls "$output/app/$packagename")
    for singledir in $dirlist; do
      if [ "${singledir:7}" == "$packagever" ]; then return 1; fi
    done
    return 0; //true
  fi
  return 0; //true
}

# Download and unpack package
# todo: checking checksum and package authentity
download_unpack_source() {
  url=$1
  localfile=${url##*/}
  packagename=$2
  unpackeddir=$3
  canbetmp=$4

  case $localfile in
    *$packagename* ) ;;
    * ) localfile=${packagename}-${localfile}
  esac

  if [ ! -f "download/$localfile" ]; then
    echo $url
    wget -O /tmp/$localfile.tmp $url;
    if [ $? -eq 0 ]; then
      mv /tmp/$localfile.tmp download/$localfile
    else
      exit 1
    fi
  fi

  echo directory1 is $(pwd)
  if [ "$canbetmp" = "1" ]; then
    if [ ! -d "$out/$packagename/$unpackeddir" ]; then
      mkdir $out/$packagename || true
      cd $out/$packagename
      case $localfile in
        ccadb* ) cp $curdir/download/$localfile $out/$packagename/ccadb ;;
        *.rpm* ) install_host_deps "rpm"
                 rpm2cpio $curdir/download/$localfile | cpio -idmv ;;
        *.zip* ) unzip $curdir/download/$localfile -d .
                 cd $unpackeddir ;;
        *.lz )   tar --lzip -xvf $curdir/download/$localfile
                 cd $unpackeddir ;;
        * )      tar -xvf $curdir/download/$localfile
                 cd $unpackeddir
      esac
    else
      cd $out/$packagename/$unpackeddir
    fi
  else
    if [ ! -d "out/$packagename/$unpackeddir" ]; then
      mkdir out/$packagename || true
      cd out/$packagename
      tar -xvf $curdir/download/$localfile
      cd $unpackeddir
    else
      cd out/$packagename/$unpackeddir
    fi
  fi

  echo directory2 is $(pwd)
  TODAY_DATE="$(date +%Y%m%d)"
  IFS=" "
  while read -r LATEST_FILE; do
    if [ -f "$LATEST_FILE" ]; then
      LATEST_FILE_UPDATE="$(date -r $LATEST_FILE +%Y%m%d)"
      if [ "$LATEST_FILE_UPDATE" != "$TODAY_DATE" ]; then
        break
      fi
    fi
  done <<< "$(ls -t)"
  IFS=$IFSORIG
}

#obsolete
#creating directory with the app
create_app() {
  packagename=$1
  version=$2

  [ -d $output/app/$packagename ] || mkdir $output/app/$packagename
  [ -d $output/app/$packagename/$version ] || mkdir $output/app/$packagename/$version
  if [ -f "$curdir/in/$packagename/readme.md" ]; then 
    cp $curdir/in/$packagename/readme.md $output/app/$packagename/$version;
    echo "" >> $output/app/$packagename/$version/readme.md
  else
    if [ -f $output/app/$packagename/$version/readme.md ]; then
      rm $output/app/$packagename/$version/readme.md
    fi
  fi
  echo "**Last**" >> $output/app/$packagename/$version/readme.md
  echo "$LATEST_FILE_UPDATE" >> $output/app/$packagename/$version/readme.md
}

#obsolete
set_current_app() {
  packagename=$1
  version=$2
  stripapp=$3

  curdir2=$(pwd)

  #set "current" directory to the new installed app
  cd $output/app/$1
  if [ -d "current" ]; then rm -r current; fi
  ln -s $version current

  cd $curdir2
}

#creating directory with the app in /tmp and link to /app/(package)/current
create_app_in_tmp_and_link_it() {
  packagename=$1
  version=$2

  rm -r -f /tmp/installit 2> /dev/null
  mkdir /tmp/installit
  rm $output/app/$packagename/current 2> /dev/null
  [ -d $output/app/$packagename ] || mkdir $output/app/$packagename
  ln -s /tmp/installit $output/app/$packagename/current
}

set_current_app_clean_strip_cd() {
  if [ $? != 0 ]; then
    return
  fi

  packagename=$1
  version=$2
  stripapp=$3
  addtoreadme=$4

  if [ -d "/tmp/installit" ]; then
    pathtoapp="/tmp/installit"
  else
    pathtoapp="$output/app/$packagename/$version"
  fi

  if [ -d "$pathtoapp/lib" ]; then
    find $pathtoapp/lib/* \
        -type f -exec bash -c 'chmod a-x "{}" 2> /dev/null ' \;
  fi

  if [ "$stripapp" = "1" ]; then
    #strip binaries and libraries (remove debug symbols).
    find $pathtoapp* \
        -not -name '*.o' \
        -not -name '*.a' \
        -type f -exec bash -c 'strip "{}" 2> /dev/null ' \; 
  fi

  if [ -f "$curdir/in/$packagename/readme.md" ]; then 
    cp $curdir/in/$packagename/readme.md $pathtoapp
    echo "" >> $pathtoapp/readme.md
  else
    rm $pathtoapp/readme.md 2> /dev/null
  fi
  if [ "$addtoreadme" != "" ]; then
    echo -e "$addtoreadme" >> $pathtoapp/readme.md
  fi
  echo "**Last**" >> $pathtoapp/readme.md
  echo "$LATEST_FILE_UPDATE" >> $pathtoapp/readme.md

  find_app_man $pathtoapp "Man"
  IFS=":"
  for DIRDIR in $RETVAL; do
      LIST=$(find $pathtoapp/$DIRDIR* -type f -not -name '*.xz' -not -name '*.gz' -exec bash -c \
        'echo {}' \;)
      while read -r line; do
         echo man $line
         read -r line2 < $line
         echo firstline "$line2"
         case $line2 in
           *.so\ *)
              # redirection inside file will be replaced with symlink
              IFS=" " read -r HEAD FILENAME << EOF
$line2
EOF
              case $FILENAME in
              man*)
                echo searching for "${line%/*}/../$FILENAME" or "${line%/*}/../$FILENAME.xz"
                if [ -e "${line%/*}/../$FILENAME" ] || [ -e "${line%/*}/../$FILENAME.xz" ]; then
                  echo making link
                  rm $line
                  ln -s $(basename "${line%/*}/../$FILENAME.xz") $line.xz
                fi ;;
              *)
                echo searching for "${line%/*}/$FILENAME" or "${line%/*}/$FILENAME.xz"
                if [ -e "${line%/*}/$FILENAME" ] || [ -e "${line%/*}/$FILENAME.xz" ]; then
                  echo making link
                  rm $line
                  ln -s $(basename ${line%/*}/$FILENAME.xz) $line.xz
                fi
              esac ;;
           *) xz $line ;;
         esac
      done <<< "$LIST"
      find $pathtoapp/$DIRDIR* -type l -not -name '*.xz' -not -name '*.gz' -exec bash -c \
        'echo man link {} && ABC=$(readlink {}) && rm {} && ln -s $ABC.xz {}.xz' \;
  done
  IFS=$IFSORIG

  if [ -d "/tmp/installit" ]; then
    [ -d $output/app/$packagename ] || mkdir $output/app/$packagename
    if [ -d $output/app/$packagename/$version ]; then rm -r -f $output/app/$packagename/$version 2> /dev/null; fi
    mkdir $output/app/$packagename/$version || true
  fi

  #set "current" directory to the new installed app
  cd $output/app/$packagename
  if [ -d "current" ]; then rm -r current; fi
  ln -s $version current

  if [ -d "/tmp/installit" ]; then
    rsync -a /tmp/installit/ $output/app/$packagename/$version
    rm -r -f /tmp/installit
  fi

  if [ "$use_tmpfs" = "1" ]; then
    rm -r -f $out
  fi

  cd $curdir
}

create_app_in_tmp_and_link_it2() {
  packagename=$1
  version=$2

  rm -r -f /tmp/installit2 2> /dev/null
  mkdir /tmp/installit2
  rm -r -f $output/app/$packagename/$version 2> /dev/null
  if [ -d $output/app/$packagename/$version ]; then
    sudo rm -r -f $output/app/$packagename/$version 2> /dev/null
  fi
  [ -d $output/app/$packagename ] || mkdir $output/app/$packagename
  ln -s /tmp/installit2 $output/app/$packagename/$version
}

set_current_app_clean_strip_cd2() {
  if [ $? != 0 ]; then
    return
  fi

  packagename=$1
  version=$2
  stripapp=$3
  addtoreadme=$4

  if [ -d "/tmp/installit2" ]; then
    pathtoapp="/tmp/installit2"
  else
    pathtoapp="$output/app/$packagename/$version"
  fi

  if [ -d "$pathtoapp/lib" ]; then
    find $pathtoapp/lib/* \
        -type f -exec bash -c 'chmod a-x "{}" 2> /dev/null ' \;
  fi

  if [ "$stripapp" = "1" ]; then
    #strip binaries and libraries (remove debug symbols).
    #Exclude *.o, *.a or (for Grub) lib directory
    if [ "$packagename" = "grub" ]; then
      find $pathtoapp* \
        -not -name 'x86_64-efi' \
        -type d -exec bash -c 'cd "{}" && strip * 2> /dev/null ' \;
    else
      find $pathtoapp* \
        -not -name '*.o' \
        -not -name '*.a' \
        -type f -exec bash -c 'strip "{}" 2> /dev/null ' \; 
    fi
  fi

  if [ -f "$curdir/in/$packagename/readme.md" ]; then
    cp $curdir/in/$packagename/readme.md $pathtoapp
    echo "" >> $pathtoapp/readme.md
  else
    rm $pathtoapp/readme.md 2> /dev/null
  fi
  if [ "$addtoreadme" != "" ]; then
    echo -e "$addtoreadme" >> $pathtoapp/readme.md
  fi
  echo "**Last**" >> $pathtoapp/readme.md
  echo "$LATEST_FILE_UPDATE" >> $pathtoapp/readme.md

  find_app_man $pathtoapp "Man"
  IFS=":"
  for DIRDIR in $RETVAL; do
      LIST=$(find /app/$packagename/$version/$DIRDIR* -type f -not -name '*.xz' -not -name '*.gz' -exec bash -c \
        'echo {}' \;)
      while read -r line; do
         echo man $line
         read -r line2 < $line
         echo firstline "$line2"
         case $line2 in
           *.so\ *)
              # redirection inside file will be replaced with symlink
              IFS=" " read -r HEAD FILENAME << EOF
$line2
EOF
              case $FILENAME in
              man*)
                echo searching for "${line%/*}/../$FILENAME" or "${line%/*}/../$FILENAME.xz"
                if [ -e "${line%/*}/../$FILENAME" ] || [ -e "${line%/*}/../$FILENAME.xz" ]; then
                  echo making link
                  rm $line
                  ln -s $(basename "${line%/*}/../$FILENAME.xz") $line.xz
                fi ;;
              *)
                echo searching for "${line%/*}/$FILENAME" or "${line%/*}/$FILENAME.xz"
                if [ -e "${line%/*}/$FILENAME" ] || [ -e "${line%/*}/$FILENAME.xz" ]; then
                  echo making link
                  rm $line
                  ln -s $(basename ${line%/*}/$FILENAME.xz) $line.xz
                fi
              esac ;;
           *) xz $line ;;
         esac
      done <<< "$LIST"
      find /app/$packagename/$version/$DIRDIR* -type l -not -name '*.xz' -not -name '*.gz' -exec bash -c \
        'echo man link {} && ABC=$(readlink {}) && rm {} && ln -s $ABC.xz {}.xz' \;
  done
  IFS=$IFSORIG

  if [ -d "/tmp/installit2" ]; then
    rm $output/app/$packagename/$version 2> /dev/null
    mkdir $output/app/$packagename/$version || true
  fi

  #set "current" directory to the new installed app
  cd $output/app/$packagename
  if [ -d "current" ]; then rm -r current; fi
  ln -s $version current

  if [ -d "/tmp/installit2" ]; then
    rsync -a /tmp/installit2/ $output/app/$packagename/$version
    rm -r -f /tmp/installit2
  fi

  if [ "$use_tmpfs" = "1" ]; then
    rm -r -f $out
  fi

  cd $curdir
}

create_dev_package2() {
  packagename2=$1
  version2=$2

  create_app_in_tmp_and_link_it2 ${packagename2}-dev $version2
  for par in $3 $4 $5 $6 $7 $8; do
    if [ "$par" != "" ]; then
      IFS="/" read -r DIR1 DIR2 DIR3 DIR4 DIR5 DIR6 DIR7 << EOF
$par
EOF
      if [ "$DIR2" != "" ]; then mkdir /app/${packagename2}-dev/$version2/$DIR1; fi
      if [ "$DIR3" != "" ]; then mkdir /app/${packagename2}-dev/$version2/$DIR1/$DIR2; fi
      if [ "$DIR4" != "" ]; then mkdir /app/${packagename2}-dev/$version2/$DIR1/$DIR2/$DIR3; fi
      if [ "$DIR5" != "" ]; then mkdir /app/${packagename2}-dev/$version2/$DIR1/$DIR2/$DIR3/$DIR4; fi
      if [ "$DIR6" != "" ]; then mkdir /app/${packagename2}-dev/$version2/$DIR1/$DIR2/$DIR3/$DIR4/$DIR5; fi
      if [ "$DIR7" != "" ]; then mkdir /app/${packagename2}-dev/$version2/$DIR1/$DIR2/$DIR3/$DIR4/$DIR5/$DIR6; fi
      mv /app/$packagename2/$version2/$par /app/${packagename2}-dev/$version2/$par
    fi
  done

  for filename in $(ls /app/${packagename2}-dev/${version2}/lib/pkgconfig/*.pc); do
    sed -i "s|\${prefix}/include|/app/${packagename2}-dev/$version2/include|" $filename
    sed -i "s|/app/${packagename2}/$version2/include|/app/${packagename2}-dev/$version2/include|" $filename
  done

  set_current_app_clean_strip_cd2 ${packagename2}-dev $version2 1
  cp /app/$packagename2/$version2/readme.md /app/${packagename2}-dev/$version2/readme.md
  echo "" >> /app/${packagename2}-dev/$version2/readme.md
  echo "**Current**" >> /app/${packagename2}-dev/$version2/readme.md
  echo "yes" >> /app/${packagename2}-dev/$version2/readme.md
}

#install host system dependiencies, when required
install_host_deps() {
  for dep in $1; do
    if dpkg -s $dep > /dev/null 2>&1; then
      echo $dep installed
    else
      echo Need to install $dep package
      sudo apt install $dep;
    fi
  done
}

#find libraries in the specified binary
#we should maybe use ... tool for this
#find_binary_lib() {
#  appdir=$1
#  binary=$2
#  mkdir -p $appdir/lib
#  list="$(ldd $appdir/$binary | egrep -o '/lib.*\.[0-9]')"
#  for lib in $list; do 
#    rsync -a ${lib%.so*}.so* "$appdir/lib";
#  done
#  rm -r $appdir/lib/ld-linux-x86-64.so.2 || true
#  rm -r $appdir/lib64 || true
#  rm -r $appdir/lib/libc.so* || true
#}

#blind code now
create_readme() {
  CONTENT=""
  if [ $1 != "" ]; then
    CONTENT="$CONTENT**Deps**"
  fi
}

remove_duplicates_cd() {
  cd $1
  ALLSUM=$(md5sum *)
  while read -r line; do
    IFS=" " read -r FMD5 FNAME << EOF
$line
EOF
    echo processing $FNAME
    if [ ! -L $FNAME ]; then
      while read -r line2; do
        IFS=" " read -r F2MD5 FNAME2 << EOF
$line2
EOF
        if [ ! -L $FNAME2 ] && [ "$FNAME" != "$FNAME2" ] && [ "$FMD5" = "$F2MD5" ]; then
              chmod a+w $FNAME2
              rm $FNAME2
              ln -s $FNAME $FNAME2
        fi
      done <<< $ALLSUM
    fi
  done <<< $ALLSUM
  cd $curdir
}

# function copied "as is" from app.sh script
# getting app dependencies from app readme.md
find_app_deps() {
  local DIR=$1
  local SECTION=$2
  local GET_CURRENT=$3
  if [ -e "$DIR/readme.md" ]; then
     sectionDeps=0
     while read -r line; do
       if [ "$line" = "**$SECTION**" ]; then
         sectionDeps=1
       elif [ "$line" = "" ]; then
         sectionDeps=0;
       elif [ "$sectionDeps" = 1 ]; then
         case $DEPS in
           *$line* )
              ;;
           * )
              SAVE=1
              case $line in
                *current* )
                    SAVE=$GET_CURRENT
                    ;;
              esac
              if [ "$SAVE" == "1" ]; then
                complete=0
                if [ "$DEPS" != "" ]; then
                  DEPS="$DEPS:"
                fi
                DEPS="$DEPS$line"
              fi
              ;;
         esac
       fi
     done < $DIR/readme.md
  fi
}

find_app_man() {
  local DIR=$1
  local SECTION=$2
  RETVAL=""
  if [ -e "$DIR/readme.md" ]; then
     sectionDeps=0
     while read -r line; do
       if [ "$line" = "**$SECTION**" ]; then
         sectionDeps=1
       elif [ "$sectionDeps" = 1 ]; then
           RETVAL=$line
           break
       fi
     done < $DIR/readme.md
  fi
}

if [ ! -d "$output" ]; then
  echo "output folder $output does not exist."
  exit
fi

if [ ! -d "/app" ]; then
  echo "You need link from /app to the PLLINUX /app"
  cd /
  sudo ln -s $output/app app
  cd $curdir
fi

install_host_deps "rsync"
#install_host_deps "mc retext git gitk gedit"
#[ -d out ] || mkdir out
[ -d download ] || mkdir download
if [ "$package" == "fsfs" ] || [ "$package" == "fsmin" ]; then

  #don't forget about sync with pllinux and initramfs

  for folderentry in app bin dev etc home mnt proc run sys tmp lib64 log log/tmp; do mkdir $output/$folderentry; done

  rsync -a in/pllinux.etc/ $output/etc

  for userentry in root user user2 user3; do 
    DIRDIR=home/$userentry
    case $userentry in
      root) GRP=root ;;
      user) GRP=1000 ;;
      user2) GRP=1001 ;;
      user3) GRP=1002 ;;
    esac

    for direntry in $output/$DIRDIR $output/$DIRDIR/app; do
      sudo mkdir $direntry
      sudo chown $GRP $direntry
      sudo chgrp $GRP $direntry
    done

    sudo chmod u+rwx $output/$DIRDIR
    sudo chmod g-rwx $output/$DIRDIR
    sudo chmod o-rwx $output/$DIRDIR
  done

  cd $output/bin
  ln -s /app/busybox/current/bin/sh sh

  cd $output/lib64
  ln -s /app/glibc/current/lib/ld-linux-x86-64.so.2 ld-linux-x86-64.so.2
  chmod a+x ld-linux-x86-64.so.2

  #don't forget about sync with pllinux and initramfs

  cd $curdir
fi
if [ "$package" == "iso" ]; then
  mkdir /tmp/isosrc
  rsync -a --no-t --progress $output/app/ /tmp/isosrc/app
  rsync -a --no-t --progress $output/etc/ /tmp/isosrc/etc
  sed -i 's/UUID=.*/UUID=/g' /tmp/isosrc/etc/grub.conf
#  rm /tmp/isosrc/etc/resolv.conf
  mkdir /tmp/isosrc/boot
  mkdir /tmp/isosrc/boot/grub
  cp $curdir/in/pllinux.iso/grub.cfg /tmp/isosrc/boot/grub/
  sudo grub-mkrescue -o $isofile /tmp/isosrc/ --disable-shim-lock
  rm -r /tmp/isosrc
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "groff" ]; then
  # current
  # for displaying man pages
  ver="1.24.1";
  if should_make groff $ver; then
    download_unpack_source https://ftp.gnu.org/gnu/groff/groff-$ver.tar.gz groff groff-$ver 1
    ./configure --prefix=/app/groff/current
    make all -j$cpu_num
    create_app_in_tmp_and_link_it groff $prefix$ver
    make install
    cp $curdir/in/groff/man /app/groff/current
    set_current_app_clean_strip_cd groff $prefix$ver 1
  fi
fi
#--------------------------------- basic - basic -----------------------------
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "kernel" ]; then
  ver="6.18.60";
  ver="7.3.3";
  ver="7.3.6";
  ver="6.18.67";
  ver="7.3.9";
  if should_make kernel $ver; then
    install_host_deps "build-essential libncurses-dev bc libelf-dev bison flex libdwarf-dev libelf-dev libdw-dev libssl-dev gawk"
    download_unpack_source https://cdn.kernel.org/pub/linux/kernel/v${ver:0:1}.x/linux-$ver.tar.xz kernel linux-$ver 1
    cp $curdir/in/kernel/.config_$ver ./.config
    make -j$cpu_num
    cp .config $curdir/in/kernel/.config_$ver # .config will be updated with new header and maybe options
    create_app_in_tmp_and_link_it2 kernel $prefix$ver
    for fileentry in .config arch/x86/boot/bzImage; do
      cp $fileentry /app/kernel/$prefix$ver
    done
    xz /app/kernel/$prefix$ver/.config
    make headers_install INSTALL_HDR_PATH=/app/kernel/$prefix$ver -j$cpu_num
#    make modules -j$cpu_num
#    make vdso_install INSTALL_MOD_PATH=/tmp/x -j$cpu_num
    make modules_install INSTALL_MOD_PATH=/tmp/x -j$cpu_num
    cd /tmp/x/lib/modules
    cd $(ls)
    rm build
    rsync -a . $output/app/kernel/$prefix$ver/modules
    cd /tmp
    rm -r /tmp/x
    cd /app/kernel/$prefix$ver
    mkdir lib
    cd lib
    mkdir modules
    cd modules
    ln -s ../../modules ${ver}PLLINUX
    set_current_app_clean_strip_cd2 kernel $prefix$ver 0 # not stripping of kernel modules!
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "busybox" ]; then
  ver="1.38.0";
  if should_make busybox $ver; then
    download_unpack_source https://busybox.net/downloads/busybox-$ver.tar.bz2 busybox busybox-$ver 1
    cp $curdir/in/busybox/.config .
    make -j$cpu_num
    create_app_in_tmp_and_link_it busybox $prefix$ver
    cp .config $curdir/in/busybox # .config will be updated with new header and maybe options
    make CONFIG_PREFIX=/app/busybox/current install
    cp $curdir/in/busybox/* /tmp/installit
    rm /tmp/installit/linuxrc
    set_current_app_clean_strip_cd busybox $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "bubblewrap" ]; then
  ver="0.11.2";
  ver="0.13.1";
  if should_make bubblewrap $ver; then
    #note: 0.11.2 had to be patched to allow /mnt for working, 0.13.1 works with this by default
    install_host_deps "meson libcap-dev"
    download_unpack_source https://github.com/containers/bubblewrap/releases/download/v$ver/bubblewrap-$ver.tar.xz bubblewrap bubblewrap-$ver 1
    meson setup -Ddefault_library=static -Ddefault_both_libraries=static -Dselinux=disabled _build
    sed -i 's/ LINK_ARGS = -Wl,--as-needed -Wl,--no-undefined \/usr\/lib\/x86_64-linux-gnu\/libcap.so/ LINK_ARGS = -Wl,--as-needed -Wl,--no-undefined -static \/usr\/lib\/x86_64-linux-gnu\/libcap.a/g' _build/build.ninja
    meson compile -C _build
    create_app_in_tmp_and_link_it2 bubblewrap $prefix$ver
    mkdir /app/bubblewrap/$prefix$ver/bin
    cp _build/bwrap /app/bubblewrap/$prefix$ver/bin
    mkdir /app/bubblewrap/$prefix$ver/man1
    cp _build/bwrap.1 /app/bubblewrap/$prefix$ver/man1
    mkdir /app/bubblewrap/$prefix$ver/completion
    mkdir /app/bubblewrap/$prefix$ver/completion/bash
    cp completions/bash/bwrap /app/bubblewrap/$prefix$ver/completion/bash
    mkdir /app/bubblewrap/$prefix$ver/completion/zsh
    cp completions/zsh/_bwrap /app/bubblewrap/$prefix$ver/completion/zsh
    set_current_app_clean_strip_cd2 bubblewrap $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "dinit" ]; then
  ver="0.22.0";
  ver="0.23.0";
  if should_make dinit $ver; then
    download_unpack_source https://github.com/davmac314/dinit/releases/download/v$ver/dinit-$ver.tar.xz dinit dinit-$ver 1
    ./configure --bindir=/app/dinit/current/bin --sbindir=/app/dinit/current/bin
    sed -i 's/LDFLAGS_LIBCAP=-L\/usr\/lib64 -lcap/LDFLAGS_LIBCAP=-static -L\/usr\/lib64 -lcap/g' mconfig
    sed -i 's/$(CXX) -o $(SHUTDOWN_PREFIX)shutdown shutdown.o $(ALL_LDFLAGS)/$(CXX) -static -o $(SHUTDOWN_PREFIX)shutdown shutdown.o $(ALL_LDFLAGS)/g' src/Makefile
    make all -j$cpu_num
    create_app dinit $prefix$ver
    mkdir $output/app/dinit/$prefix$ver/bin
    for binentry in dinit dinit-check dinit-monitor dinitctl shutdown; do
      cp src/$binentry $output/app/dinit/$prefix$ver/bin
    done
    for binentry in poweroff reboot; do
      cp $curdir/in/dinit/$binentry $output/app/dinit/$prefix$ver
    done
    mkdir $output/app/dinit/$prefix$ver/man
    for manentry in 5 8; do
      mkdir $output/app/dinit/$prefix$ver/man/man.$manentry
      cp doc/manpages/*.$manentry $output/app/dinit/$prefix$ver/man/man.$manentry
    done
    set_current_app_clean_strip_cd dinit $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "initramfs" ]; then
  ver="0.2";
  if should_make initramfs $ver; then
    create_app_in_tmp_and_link_it2 initramfs $prefix$ver

    mkdir $out/initramfs
    cp $curdir/in/initramfs/init $out/initramfs

    for folderentry in app dev lib64 proc mnt run sys etc; do mkdir $out/initramfs/$folderentry; done

    for app in busybox; do mkdir $out/initramfs/app/$app; rsync -a /app/$app/ $out/initramfs/app/$app; done

    # we should have cryptsetup command compiled static with minimum size
    # instead of this we copy a lot of libraries and unnecessary dependencies
    # current solution is temporary, in the future:
    # 1. we need to decrease amount of copied elements OR
    # 2. compile cryptsetup static (this is much better)

#    ver2="2.8.8";
#    install_host_deps "asciidoctor libpopt-dev libjson-c-dev libssh-dev"
#    install_host_deps "make autoconf automake autopoint pkg-config libtool gettext libssl-dev libdevmapper-dev libpopt-dev uuid-dev libsepol-dev libjson-c-dev libssh-dev libblkid-dev tar asciidoctor"
#    download_unpack_source https://cdn.kernel.org/pub/linux/utils/cryptsetup/v2.8/cryptsetup-$ver2.tar.xz cryptsetup cryptsetup-$ver2 1
#    meson setup -Dprefix=$output/app/cryptsetup/$prefix$ver -Dstatic-cryptsetup=true -Dudev=false -Dveritysetup=false  _build
#    meson compile -C _build
#    create_app glib $prefix$ver
#    meson install -C _build
#    ./configure --prefix=$output/app/cryptsetup/$prefix$ver \
#--enable-static-cryptsetup --enable-static --disable-udev \
#LIBS="-L/app/lvm2/current/usr/lib "
#DEVMAPPER_CFLAGS="-I/app/lvm2/current/usr/include" \
#         LDFLAGS=-L/app/lvm2/current/usr/lib \
#      --disable-udev --disable-selinux --disable-veritysetup --disable-integritysetup
#    make -j$cpu_num

    mkdir $out/initramfs/app/cryptsetup
    mkdir $out/initramfs/app/cryptsetup/current
    mkdir $out/initramfs/app/cryptsetup/current/sbin
    cp $output/app/cryptsetup/current/sbin/cryptsetup $out/initramfs/app/cryptsetup/current/sbin
    cp $output/app/cryptsetup/current/readme.md $out/initramfs/app/cryptsetup/current

    DEPS="glibc current:cryptsetup current:openssl 4.0.0-"
    while true; do
      IFS=":"
      for DEP in $DEPS; do
        IFS=" " read -r APP_NAME APP_VER << EOF
$DEP
EOF
        find_app_deps /app/$APP_NAME/$APP_VER "Deps" 1
      done
      break
    done

    for DEP in $DEPS; do
      IFS=" " read -r APP_NAME3 APP_VER3 << EOF
$DEP
EOF
      mkdir $out/initramfs/app/$APP_NAME3
      mkdir $out/initramfs/app/$APP_NAME3/$APP_VER3
      rsync -a --no-t $output/app/$APP_NAME3/$APP_VER3/lib $out/initramfs/app/$APP_NAME3/$APP_VER3
      rm $out/initramfs/app/$APP_NAME3/$APP_VER3/lib/*.a
      cp $output/app/$APP_NAME3/$APP_VER3/readme.md $out/initramfs/app/$APP_NAME3/$APP_VER3
    done

    cd $out/initramfs/lib64
    ln -s /app/glibc/current/lib/ld-linux-x86-64.so.2 ld-linux-x86-64.so.2
    chmod a+x ld-linux-x86-64.so.2

#    mkdir $out/initramfs/app/kmod
#    mkdir $out/initramfs/app/kmod/current
#    mkdir $out/initramfs/app/kmod/current/sbin
#    echo '#!/app/busybox/current/bin/sh' > /$out/initramfs/app/kmod/current/sbin/modprobe
#    echo 'echo $@ > /x'                 >> /$out/initramfs/app/kmod/current/sbin/modprobe
#    chmod a+x /$out/initramfs/app/kmod/current/sbin/modprobe

    cd $out/initramfs
    find . -print0 | cpio --null --create --verbose --format=newc | gzip --best > /app/initramfs/$prefix$ver/initramfs.gz

    LATEST_FILE_UPDATE="$(date -r /app/initramfs/$prefix$ver/initramfs.gz  +%Y%m%d)"

    set_current_app_clean_strip_cd2 initramfs $prefix$ver 0
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "pllinux" ]; then
  ver="0.1";
  create_app pllinux $prefix$ver
  mkdir /app/pllinux/$prefix$ver
  rsync -a $curdir/in/pllinux/ /app/pllinux/$prefix$ver

  TODAY_DATE="$(date +%Y%m%d)"
  cd /app/pllinux/$prefix$ver
  IFS=" "
  while read -r LATEST_FILE; do
    if [ -f "$LATEST_FILE" ]; then
      LATEST_FILE_UPDATE="$(date -r $LATEST_FILE +%Y%m%d)"
      if [ "$LATEST_FILE_UPDATE" != "$TODAY_DATE" ]; then
        break
      fi
    fi
  done <<< "$(ls -t)"
  IFS=$IFSORIG

  set_current_app_clean_strip_cd pllinux $prefix$ver 0
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "doit" ]; then
  ver="${prefix:0:6}";
  create_app_in_tmp_and_link_it2 doit $prefix$ver
  cp $curdir/in/doit/doit /app/doit/$prefix$ver
  mkdir /app/doit/$prefix$ver/host
  mkdir /app/doit/$prefix$ver/host/in
  rsync -a --no-t $curdir/in /app/doit/$prefix$ver/host
  rsync -a --no-t $curdir/doit.sh /app/doit/$prefix$ver/host
  LATEST_FILE_UPDATE="$(date -r /app/doit/$prefix$ver/host/in/doit/doit +%Y%m%d)"
  cd /app/doit/$prefix$ver/host
  tar -cJvf ../host_doit.tar.xz *
  cd ..
  rm -r host
  set_current_app_clean_strip_cd2 doit $prefix$ver 0
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "glibc" ]; then
  # GNU C Library, not glib (gtk, gnome)
  ver="2.44";
  if should_make glibc $ver; then
    download_unpack_source https://ftp.gnu.org/gnu/glibc/glibc-$ver.tar.xz glibc glibc-$ver 1
    cp $curdir/in/glibc/2_44_rtld.c elf/rtld.c
    echo Making sed replacement. Needs some time.
    find * -name '*.c' -type f -exec bash -c 'sed -i "s/\/bin\/sh/\/app\/busybox\/current\/bin\/sh/g" {}' \;
    #this help for example with MC & Pipe Failed error
    find * -name '*.h' -type f -exec bash -c 'sed -i "s/\/bin\/sh/\/app\/busybox\/current\/bin\/sh/g" {}' \;
    mkdir build
    cd build
    ../configure --prefix=/app/glibc/current
    make all -j$cpu_num
    create_app_in_tmp_and_link_it glibc $prefix$ver
    make install
    cd /app/glibc/current/share
    ln -s /app/tzdb/current/usr/share/zoneinfo zoneinfo
    cd /app/glibc # to silence some error in set_current_app...
    cp $curdir/in/glibc/2_43_patch_ver6.txt /app/glibc/current
    cp $curdir/in/glibc/ldconfig /app/glibc/current
    set_current_app_clean_strip_cd glibc $prefix$ver 1
    chmod a+x $output/app/glibc/$prefix$ver/lib/ld-linux-x86-64.so.2
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "tzdb" ]; then
  ver="2026f";
  if should_make tzdata $ver; then
    download_unpack_source https://data.iana.org/time-zones/releases/tzdb-$ver.tar.lz tzdb tzdb-$ver 1
    create_app tzdb $prefix$ver
    set_current_app tzdb $prefix$ver 1
    make TOPDIR="/app/tzdb/current" install
    rm -r /app/tzdb/current/usr/lib
    cp LICENSE $output/app/tzdb/$prefix$ver
    set_current_app_clean_strip_cd tzdb $prefix$ver 1 "**Updates-last**\ntzdb#tzdb-${ver}#https://data.iana.org/time-zones/releases/?C=M;O=D\n"
  fi
fi
# --------------------------------- basic - bootloader and extra booting stuff ------------------------------
if [ "$package" == "fs" ] || [ "$package" == "memtest86plus" ]; then
  ver="9.00";
  if should_make memtest86plus $ver; then
    download_unpack_source https://github.com/memtest86plus/memtest86plus/archive/refs/tags/v9.00.tar.gz memtest86plus memtest86plus-$ver 1
    cd build/x86_64
    make
    create_app memtest86plus $prefix$ver
    cp mt86plus $output/app/memtest86plus/$prefix$ver/mt86plus.efi
    set_current_app_clean_strip_cd memtest86plus $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "grub" ]; then
  ver="2.16";
  if should_make grub $ver; then
    install_host_deps "autoconf-archive"
    download_unpack_source https://gitlab.freedesktop.org/gnu-grub/grub/-/archive/grub-$ver/grub-grub-$ver.tar.gz?ref_type=tags grub grub-grub-$ver 1
    ./bootstrap
    ./autogen.sh
    ./configure --prefix=/app/grub/$prefix$ver --target=x86_64 --with-platform=efi
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 grub $prefix$ver
    make install
    set_current_app_clean_strip_cd2 grub $prefix$ver 1 #inside it's ignoring lib stripping
#    remove_duplicates_cd /app/grub/$prefix$ver/lib/grub/x86_64-efi
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "efivar" ]; then
  ver="39";
  if should_make efivar $ver; then
    install_host_deps "mandoc"
    download_unpack_source https://github.com/rhboot/efivar/archive/refs/tags/$ver.tar.gz efivar efivar-$ver 1
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 efivar $prefix$ver
    make install PREFIX=/app/efivar/$prefix$ver
    mv /app/efivar/$prefix$ver/lib64 /app/efivar/$prefix$ver/lib
    set_current_app_clean_strip_cd2 efivar $prefix$ver 1 "**Updates-last**\nefivar-#efivar-${ver}#https://github.com/rhboot/efivar/releases/latest\n"
    create_dev_package2 efivar $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "efibootmgr" ]; then
  ver="18";
  if should_make efibootmgr $ver; then
    install_host_deps "libefivar-dev efivar pkg-config libefiboot-dev"
    download_unpack_source https://github.com/rhboot/efibootmgr/releases/download/$ver/efibootmgr-$ver.tar.bz2 efibootmgr efibootmgr-$ver 1
    make -j$cpu_num EFIDIR=/app/efibootmgr/$prefix$ver/dynamic
    create_app efibootmgr $prefix$ver
    mkdir /app/efibootmgr/$prefix$ver/dynamic
    make install EFIDIR=/app/efibootmgr/$prefix$ver/dynamic DESTDIR=/app/efibootmgr/$prefix$ver
    set_current_app_clean_strip_cd efibootmgr $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "shim" ]; then
  # Source https://github.com/rhboot/shim
  # Currently we take signed package from the https://koji.fedoraproject.org/koji/packageinfo?packageID=14502
  # This must be resolved in the future
  ver="16.1-9";
  if should_make shim $ver; then
    download_unpack_source https://kojipkgs.fedoraproject.org//packages/shim/16.1/9/x86_64/shim-x64-$ver.x86_64.rpm shim shim-$ver 1
    create_app shim $prefix$ver
    cd usr/lib/efi/shim/$ver/EFI
    LATEST_FILE_UPDATE="$(date -r fedora/shimx64.efi +%Y%m%d)"
    cp fedora/shimx64.efi /app/shim/$prefix$ver
    chmod a-x /app/shim/$prefix$ver/shimx64.efi
    set_current_app_clean_strip_cd shim $prefix$ver 0
  fi
fi
# --------------------------------- basic - console env and basic tools -------------------------------------
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "bash" ]; then
  ver="5.3";
  if should_make bash $ver; then
    download_unpack_source https://ftp.gnu.org/gnu/bash/bash-$ver.tar.gz bash bash-$ver 1
    ./configure --prefix=/app/bash/$prefix$ver
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 bash $prefix$ver
    make install
    set_current_app_clean_strip_cd2 bash $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libcap" ]; then
  ver="2.78";
  if should_make libcap $ver; then
    download_unpack_source https://www.kernel.org/pub/linux/libs/security/linux-privs/libcap2/libcap-$ver.tar.xz libcap libcap-$ver 1
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 libcap $prefix$ver
    DESTDIR=/app/libcap/$prefix$ver make install
    mv /app/libcap/$prefix$ver/lib64 /app/libcap/$prefix$ver/lib
    remove_duplicates_cd /app/libcap/$prefix$ver/usr/share/man/man3
    mv /app/libcap/$prefix$ver/usr/include /app/libcap/$prefix$ver
    rm /app/libcap/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 libcap $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "docbook-xsl" ]; then
  ver="1.79.2";
  if should_make docbook-xsl $ver; then
    download_unpack_source https://github.com/docbook/xslt10-stylesheets/releases/download/release/1.79.2/docbook-xsl-1.79.2.zip docbook-xsl docbook-xsl-$ver 1
    create_app_in_tmp_and_link_it2 docbook-xsl $prefix$ver
    rsync -a ./* /app/docbook-xsl/$prefix$ver
    set_current_app_clean_strip_cd2 docbook-xsl $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "m4" ]; then
  ver="1.4.21";
  if should_make m4 $ver; then
    download_unpack_source https://ftp.gnu.org/gnu/m4/m4-$ver.tar.xz m4 m4-$ver 1
    ./configure --prefix=/app/m4/$prefix$ver
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 m4 $prefix$ver
    make install
    set_current_app_clean_strip_cd2 m4 $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "coreutils" ]; then
  ver="9.13";
  if should_make coreutils $ver; then
    download_unpack_source https://ftp.gnu.org/gnu/coreutils/coreutils-$ver.tar.xz coreutils coreutils-$ver 1
    ./configure --prefix=/app/coreutils/$prefix$ver
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 coreutils $prefix$ver
    make install
    chmod a-x /app/coreutils/$prefix$ver/libexec/coreutils/*.so
#    remove_duplicates_cd /app/coreutils/$prefix$ver/bin
    set_current_app_clean_strip_cd2 coreutils $prefix$ver 1 "**Updates-last**\ncoreutils-#coreutils-${ver}#https://ftp.gnu.org/gnu/coreutils/?C=M;O=D\n"
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "kbd" ]; then
  ver="2.10.0";
  if should_make kbd $ver; then
    if [ ! -d "/app" ]; then
      echo "KBD is exception. You need link from /app to the PLLINUX /app. This will be removed in the future"
      cd /
      sudo ln -s $output/app app
      cd $curdir
    fi
    install_host_deps "autoconf libpam0g-dev"
    download_unpack_source https://www.kernel.org/pub/linux/utils/kbd/kbd-$ver.tar.xz kbd kbd-$ver 1
    make clean
    ./configure --prefix=$output/app/kbd/$prefix$ver --datarootdir=/app/kbd/$prefix$ver/share
    make -j$cpu_num
    create_app kbd $prefix$ver
    make install
    cp $curdir/in/kbd/* $output/app/kbd/$prefix$ver
    set_current_app_clean_strip_cd kbd $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "console-fonts-zap" ]; then
  ver="2.4";
  if should_make console-fonts-zap $ver; then
    download_unpack_source https://ftp.zap.org.au/pub/fonts/console-fonts-zap/console-fonts-zap-2.4.tar.xz console-fonts console-fonts-zap-$ver 1
    create_app console-fonts-zap $prefix$ver
    cp *.psf /app/console-fonts-zap/$prefix$ver
    set_current_app_clean_strip_cd console-fonts-zap $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "terminus-font" ]; then
  ver="4.49.1";
  if should_make terminus-font $ver; then
    download_unpack_source https://sourceforge.net/projects/terminus-font/files/terminus-font-4.49/terminus-font-4.49.1.tar.gz/download terminus-font terminus-font-$ver 1
    ./configure --prefix=/app/terminus-font/$prefix$ver
    make -j$cpu_num
    create_app terminus-font $prefix$ver
    make install
    set_current_app_clean_strip_cd terminus-font $prefix$ver 1
  fi
fi
if [ "$package" == "gpm" ]; then
#  code seems to be obsolete and doesn't give an effect ?
  ver="${prefix:0:5}";
  if should_make gpm $ver; then
#    install_host_deps "libtool"
      cd /tmp/doit
     git clone https://github.com/telmich/gpm.git
     cd gpm
#    download_unpack_source https://github.com/telmich/gpm/archive/refs/heads/gpm-2-dev.zip gpm$ver gpm-gpm-2-dev 1
    ./autogen.sh
    ./configure --prefix=/app/gpm/current --without-curses
    make all -j$cpu_num
    create_app_in_tmp_and_link_it gpm $prefix$ver
    make install
    set_current_app_clean_strip_cd gpm $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "mc" ]; then
  ver="4.8.33";
#  ver="4.9.0";
  if should_make mc $ver; then
    install_host_deps "libglib2.0-dev libslang2-dev libgpm-dev"
    download_unpack_source https://ftp.osuosl.org/pub/midnightcommander/mc-$ver.tar.xz mc mc-$ver 1
    #--with-screen=ncurses  <- this seems to make MC hanging after pressing Esc key for example after returning from viewer
    #gpm    <- seems not to work
    #--with-subshell=optional  - doesn't work for normal user
    ./configure --disable-vfs -without-gpm-mouse --prefix=/app/mc/current --exec-prefix=/app/mc/current --disable-rpath
    # normally without /bin/sh Pipe failed error, when try to view or edit something
    # even after years MC doesn't respect SHELL variable. This is rudicolous
    # even changing everything in c files doesn't help - you need to patch glibc too
    find * -name '*.c' -type f -exec bash -c 'sed -i "s/\/bin\/sh/\/app\/busybox\/current\/bin\/sh/g" {}' \;
    make all -j$cpu_num
    create_app_in_tmp_and_link_it mc $prefix$ver
    make install
    rm /app/mc/current/libexec/mc/ext.d/misc.sh
    cp $curdir/in/mc/misc.sh /app/mc/current/libexec/mc/ext.d/misc.sh
    rm /app/mc/current/libexec/mc/ext.d/image.sh
    cp $curdir/in/mc/image.sh /app/mc/current/libexec/mc/ext.d/image.sh
    rm /app/mc/current/libexec/mc/ext.d/sound.sh
    cp $curdir/in/mc/sound.sh /app/mc/current/libexec/mc/ext.d/sound.sh
    cp $curdir/in/mc/mc* /app/mc/current
    set_current_app_clean_strip_cd mc $prefix$ver 1
    # normally without /bin/sh Pipe failed error, when try to view or edit something
    # even after years MC doesn't respect SHELL variable. This is rudicolous
    # even changing everything in c files doesn't help - you need to patch glibc too
    find /app/mc/current/etc/mc/* -type f -exec bash -c 'sed -i "s/\/bin\/sh/\/app\/busybox\/current\/bin\/sh/g" {}' \;
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "mediainfo" ]; then
  ver="26.10";
  if should_make mediainfo $ver; then
#libmediainfo-dev
#apt-get install git automake autoconf libtool pkg-config make g++ zlib1g-dev
#libzen-dev
    download_unpack_source https://github.com/MediaArea/MediaInfo/archive/refs/tags/v$ver.tar.gz mediainfo MediaInfo-$ver 1
    cd Project/GNU/CLI
    ./autogen.sh
    ./configure --prefix=/app/mediainfo/$prefix$ver --enable-shared
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 mediainfo $prefix$ver
    make install
    set_current_app_clean_strip_cd2 mediainfo $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "mediainfolib" ]; then
  ver="26.10";
  if should_make mediainfolib $ver; then
    download_unpack_source https://github.com/MediaArea/MediaInfoLib/archive/refs/tags/v26.10.tar.gz mediainfolib MediaInfoLib-$ver 1
    cd Project/GNU/Library
    ./autogen.sh
    ./configure --prefix=/app/mediainfolib/$prefix$ver --enable-shared
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 mediainfolib $prefix$ver
    make install
    set_current_app_clean_strip_cd2 mediainfolib $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "zenlib" ]; then
  ver="0.4.41";
  if should_make zenlib $ver; then
    download_unpack_source https://github.com/MediaArea/ZenLib/archive/refs/tags/v0.4.41.tar.gz zenlib ZenLib-$ver 1
    cd Project/GNU/Library
    ./autogen.sh
    ./configure --prefix=/app/zenlib/$prefix$ver --enable-shared
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 zenlib $prefix$ver
    make install
    set_current_app_clean_strip_cd2 zenlib $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "ncurses" ]; then
  ver="6.6";
  if should_make ncurses $ver; then
    download_unpack_source https://invisible-island.net/archives/ncurses/ncurses-$ver.tar.gz ncurses ncurses-$ver 1
    ./configure --prefix=/app/ncurses/$prefix$ver \
       --with-shared  --with-termlib  --with-ticlib --disable-widec \
       --with-develop --with-cxx-shared --with-trace --with-versioned-syms \
       --with-manpage-format=xz --enable-pc-files --with-pkg-config-libdir=/app/ncurses/$prefix$ver/lib/pkgconfig  --disable-rpath-hack
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 ncurses $prefix$ver
    make install
    cp COPYING /app/ncurses/$prefix$ver
    rm /app/ncurses/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 ncurses $prefix$ver 1
    create_dev_package2 ncurses $prefix$ver include share/man/man3 lib/pkgconfig
    ln -s /app/ncurses/$prefix$ver/COPYING /app/ncurses-dev/$prefix$ver/COPYING
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "ncursesw" ]; then
  ver="6.6";
  if should_make ncursesw $ver; then
    download_unpack_source https://invisible-island.net/archives/ncurses/ncurses-$ver.tar.gz ncursesw ncurses-$ver 1
    ./configure --prefix=/app/ncursesw/$prefix$ver --with-shared  --enable-widec --with-cxx-shared --with-versioned-syms --without-normal
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 ncursesw $prefix$ver
    make install
    cp COPYING /app/ncursesw/$prefix$ver
    rm -r /app/ncursesw/$prefix$ver/share/terminfo
    rm /app/ncursesw/$prefix$ver/lib/terminfo
    rm /app/ncursesw/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 ncursesw $prefix$ver 1
    cp /app/ncurses/$prefix$ver/readme.md /app/ncursesw/$prefix$ver
    create_dev_package2 ncursesw $prefix$ver include share/man/man3
    ln -s /app/ncursesw/$prefix$ver/COPYING /app/ncursesw-dev/$prefix$ver/COPYING
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "util-linux" ]; then
  ver1="2.42";
  ver="2.42.4";
  if should_make util-linux $ver; then
    download_unpack_source https://www.kernel.org/pub/linux/utils/util-linux/v$ver1/util-linux-$ver.tar.xz util-linux util-linux-$ver 1
    #without --disable-makeinstall... tries to remove files from /usr/share... doesn't respect --prefix
    #without --disable-bash-compiletion similar story
    ./configure --prefix=/app/util-linux/$prefix$ver --without-systemd --disable-lsfd --disable-enosys \
        --disable-bash-completion --disable-makeinstall-chown  --disable-makeinstall-setuid  --disable-makeinstall-tty-setgid --disable-static \
        --disable-rpath --without-selinux
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 util-linux $prefix$ver
    make install
    set_current_app_clean_strip_cd2 util-linux $prefix$ver 1
    create_dev_package2 util-linux $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "sudo" ]; then
  ver="1.9.17p2";
  if should_make sudo $ver; then
    download_unpack_source https://github.com/sudo-project/sudo/archive/refs/tags/v1.9.17p2.tar.gz sudo sudo-$ver 1
    ./configure --prefix=/app/sudo/$prefix$ver  --exec-prefix=/app/sudo/$prefix$ver --sysconfdir=/app/sudo/$prefix$ver/etc \
        --libdir=/app/sudo/$prefix$ver/lib \
       --disable-rpath --without-selinux -without-pam-login --without-pam
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 sudo $prefix$ver
    #errors
    make install || true
# /app/bubblewrap/current/bin/bwrap \
#    --tmpfs app \
#    --bind /tmp /tmp \
#    --bind /tmp/installit2 /app/sudo/$prefix$ver \
#    --ro-bind /bin /bin \
#    --ro-bind /sbin /sbin \
#    --ro-bind /usr /usr \
#    --dev-bind /dev /dev \
#    --ro-bind /etc etc \
#    --ro-bind /lib lib \
#    --ro-bind /lib64 lib64 \
#    --ro-bind /proc proc \
#    --ro-bind /run run \
#    --ro-bind /sys sys \
#    --ro-bind /var var \
#    --chdir /tmp/doit/sudo/sudo-$ver -- \
#    /usr/bin/make install
    set_current_app_clean_strip_cd2 sudo $prefix$ver 1
#    create_dev_package2 util-linux $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "kmod" ]; then
  ver="34";
  if should_make kmod $ver; then
    install_host_deps "scdoc"
    download_unpack_source https://github.com/kmod-project/kmod/archive/refs/tags/v$ver.tar.gz kmod kmod-$ver 1
    #after changing it with -Dmoduledir="/app/kernel/current/lib/modules" first character is cut off
    sed -i "s|/lib/modules|/app/kernel/current/lib/modules|g" meson.build
    meson setup -Dprefix=/app/kmod/$prefix$ver --buildtype release --libdir=lib _build
    meson compile -C _build
    create_app_in_tmp_and_link_it2 kmod $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd2 kmod $prefix$ver 1
    create_dev_package2 kmod $prefix$ver include lib/pkgconfig share/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "file" ]; then
  ver="5_48";
  if should_make file $ver; then
    download_unpack_source https://github.com/file/file/archive/refs/tags/FILE$ver.tar.gz FILE file-FILE$ver 1
    autoreconf -f -i
    ./configure --prefix=/app/file/$prefix$ver
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 file $prefix$ver
    make install
    cp COPYING /app/file/$prefix$ver
    cp $curdir/in/file/file /app/file/$prefix$ver
    set_current_app_clean_strip_cd2 file $prefix$ver 1
    create_dev_package2 file $prefix$ver include lib/pkgconfig share/man/man3
    ln -s /app/file/$prefix$ver/COPYING /app/file-dev/$prefix$ver/COPYING
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "isl" ]; then
  ver="0.28";
  if should_make isl $ver; then
    # go into https://repo.or.cz/isl.git
    # find commit for latest release
    # click on snapshot (tar.gz)
    download_unpack_source https://repo.or.cz/isl.git/snapshot/6c2b19a.tar.gz isl isl-6c2b19a 1
    ./autogen.sh
    ./configure --prefix=/app/isl/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 isl $prefix$ver
    make install
    set_current_app_clean_strip_cd2 isl $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "mpfr" ]; then
  ver="4.2.2";
  if should_make mpfr $ver; then
    download_unpack_source https://www.mpfr.org/mpfr-current/mpfr-$ver.tar.xz mpfr mpfr-$ver 1
    ./configure --prefix=/app/mpfr/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 mpfr $prefix$ver
    make install
    set_current_app_clean_strip_cd2 mpfr $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "texinfo" ]; then
  ver="7.3";
  if should_make texinfo $ver; then
    download_unpack_source https://ftp.gnu.org/gnu/texinfo/texinfo-$ver.tar.xz texinfo texinfo-$ver 1
    ./configure --prefix=/app/texinfo/$prefix$ver
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 texinfo $prefix$ver
    make install
    set_current_app_clean_strip_cd2 texinfo $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libtraceevent" ]; then
  ver="1.9.1";
  if should_make libtraceevent $ver; then
    download_unpack_source https://git.kernel.org/pub/scm/libs/libtrace/libtraceevent.git/snapshot/libtraceevent-$ver.tar.gz libtraceevent libtraceevent-$ver 1
    meson setup -Dprefix=/app/libtraceevent/$prefix$ver -Dlibdir=lib _build
    ninja -C _build
    create_app_in_tmp_and_link_it2 libtraceevent $prefix$ver
    ninja -C _build install
    rm /app/libtraceevent/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 libtraceevent $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libtracefs" ]; then
  ver="1.8.4";
  if should_make libtracefs $ver; then
    download_unpack_source https://git.kernel.org/pub/scm/libs/libtrace/libtracefs.git/snapshot/libtracefs-$ver.tar.gz libtracefs libtracefs-$ver 1
    PKG_CONFIG_PATH=/app/libtraceevent/current/lib/pkgconfig meson setup -Dprefix=/app/libtracefs/$prefix$ver -Dlibdir=lib _build
    ninja -C _build
    create_app_in_tmp_and_link_it2 libtracefs $prefix$ver
    ninja -C _build install
    rm /app/libtracefs/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 libtracefs $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libnl" ]; then
#  ver="3.2.25";
#    download_unpack_source https://www.infradead.org/~tgr/libnl/files/libnl-3.2.25.tar.gz libnl libnl-$ver 1
  ver="3_12_0";
  if should_make libnl $ver; then
    download_unpack_source https://github.com/thom311/libnl/archive/refs/tags/libnl3_12_0.tar.gz libnl libnl-libnl$ver 1
    ./autogen.sh
    ./configure --prefix=/app/libnl/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libnl $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libnl $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "powertop" ]; then
#libpci-dev
  ver="2.16.1";
  if should_make powertop $ver; then
    download_unpack_source https://github.com/fenrus75/powertop/archive/refs/tags/v$ver.tar.gz powertop powertop-$ver 1
    PKG_CONFIG_PATH=/app/libtracefs/current/lib/pkgconfig:/app/libtraceevent/current/lib/pkgconfig:/app/libnl/current/lib/pkgconfig \
      meson setup -Dprefix=/app/powertop/$prefix$ver -Dlibdir=lib _build -Ddatadir=/app/powertop/$prefix$ver/usr
    sed -i "s|dependency('bash-completion|dependency('xbash-completion|" meson.build
    ninja -C _build
    create_app_in_tmp_and_link_it2 powertop $prefix$ver
    ninja -C _build install
    set_current_app_clean_strip_cd2 powertop $prefix$ver 1
#    create_dev_package2 libevdev $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "binutils" ]; then
  ver="2.47";
  download_unpack_source https://sourceware.org/pub/binutils/releases/binutils-$ver.tar.xz binutils binutils-$ver 1
  ./configure --prefix=/app/binutils/$prefix$ver --disable-static
  make all -j$cpu_num
  create_app_in_tmp_and_link_it2 binutils $prefix$ver
  make install
  rm /app/binutils/$prefix$ver/lib/*.a
  rm /app/binutils/$prefix$ver/lib/*.la
  remove_duplicates_cd /app/binutils/$prefix$ver/bin
  # I don't know, why we have two dirs with the same files
  cd /app/binutils/$prefix$ver/bin
  ALLSUM=$(md5sum *)
  cd /app/binutils/$prefix$ver/x86_64-pc-linux-gnu/bin
  while read -r line; do
    IFS=" " read -r FMD5 FNAME << EOF
$line
EOF
    echo processing2 $FNAME
    if [ -f $FNAME ]; then
      F2=$(md5sum $FNAME)
      IFS=" " read -r F2MD5 FNAME2 << EOF
$F2
EOF
      if [ "$FMD5" = "$F2MD5" ]; then
        rm $FNAME
        ln -s ../../bin/$FNAME $FNAME
      fi
    fi
  done <<< $ALLSUM
  set_current_app_clean_strip_cd2 binutils $prefix$ver 1
fi
if [ "$package" == "fs" ] || [ "$package" == "grep" ]; then
  ver="3.12";
  download_unpack_source https://ftp.gnu.org/gnu/grep/grep-3.12.tar.xz grep grep-$ver 1
  ./configure --prefix=/app/grep/current
  make all -j$cpu_num
  create_app_in_tmp_and_link_it grep $prefix$ver
  make install
  set_current_app_clean_strip_cd grep $prefix$ver 1
fi
if [ "$package" == "fs" ] || [ "$package" == "libtool" ]; then
  ver="2.6.2";
  download_unpack_source https://ftp.gnu.org/gnu/libtool/libtool-2.6.2.tar.xz libtool libtool-$ver 1
  ./configure --prefix=/app/libtool/$prefix$ver --disable-static
  make all -j$cpu_num
  create_app_in_tmp_and_link_it2 libtool $prefix$ver
  make install
  set_current_app_clean_strip_cd2 libtool $prefix$ver 1
fi
if [ "$package" == "fs" ] || [ "$package" == "tdb" ]; then
  ver="1.4.16";
  download_unpack_source https://www.samba.org/ftp/tdb/tdb-1.4.16.tar.gz tdb tdb-$ver 1
  ./configure --prefix=/app/tdb/$prefix$ver --disable-rpath
  make all -j$cpu_num
  create_app_in_tmp_and_link_it2 tdb $prefix$ver
  make install
  set_current_app_clean_strip_cd2 tdb $prefix$ver 1
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "less" ]; then
  ver="710";
  if should_make less $ver; then
#    download_unpack_source https://github.com/gwsw/less/archive/refs/tags/v$ver.tar.gz less less-$ver 1
    download_unpack_source https://greenwoodsoftware.com/less/less-$ver.tar.gz less less-$ver 1
    autoconf
    ./configure --prefix=/app/less/$prefix$ver
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 less $prefix$ver
    make install
    set_current_app_clean_strip_cd2 less $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "dialog" ]; then
  ver="1.3-20260721";
  if should_make dialog $ver; then
    download_unpack_source https://invisible-island.net/archives/dialog/dialog-$ver.tgz dialog dialog-$ver 1
    ./configure --prefix=/app/dialog/$prefix$ver --enable-widec --with-ncursesw
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 dialog $prefix$ver
    make install
    rm -r /app/dialog/$prefix$ver/lib
    set_current_app_clean_strip_cd2 dialog $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "readline" ]; then
  ver="8.3";
  if should_make readline $ver; then
    download_unpack_source https://ftp.gnu.org/gnu/readline/readline-$ver.tar.gz readline readline-$ver 1
    #with shared... resolved problem: undefined symbol: UP
    ./configure --prefix=/app/readline/$prefix$ver --with-shared-termcap-library #--disable-static removes examples too.
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 readline $prefix$ver
    make install
    rm -r /app/readline/$prefix$ver/bin # empty
    rm /app/readline/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 readline $prefix$ver 1
    create_dev_package2 readline $prefix$ver include lib/pkgconfig share/readline
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "nano" ]; then
  ver="9.2";
  if should_make nano $ver; then
    download_unpack_source https://www.nano-editor.org/dist/v9/nano-$ver.tar.xz nano nano-$ver 1
    ./configure --prefix=/app/nano/current
    make -j$cpu_num
    create_app nano $prefix$ver
    set_current_app nano $prefix$ver 1
    make install
    set_current_app_clean_strip_cd nano $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "rsyslog" ]; then
  ver="8.2608.0";
  ver="8.2610.0";
  ver="8.2612.1";
  if should_make rsyslog $ver; then
    install_host_deps "libestr-dev libfastjson-dev libgcrypt20-dev libcurl4-gnutls-dev libprotobuf-c-dev protobuf-c-compiler libsnappy-dev"
    download_unpack_source https://github.com/rsyslog/rsyslog/releases/download/v$ver/rsyslog-$ver.tar.gz rsyslog rsyslog-$ver 1
#    --enable-static doesn't work?
    ./configure --prefix=/app/rsyslog/current --disable-libyaml --enable-kmsg --enable-usertools --disable-libsystemd
    make -j$cpu_num
    create_app_in_tmp_and_link_it rsyslog $prefix$ver
    make install
    set_current_app_clean_strip_cd rsyslog $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "strace" ]; then
  ver="7.3";
  if should_make strace $ver; then
    download_unpack_source https://github.com/strace/strace/releases/download/v$ver/strace-$ver.tar.xz strace strace-$ver 1
    mkdir $out/strace/strace-$ver-build
    cd $out/strace/strace-$ver-build
    ../strace-$ver/configure --prefix=/app/strace/$prefix$ver --disable-mpers
    make -j$cpu_num
    create_app strace $prefix$ver
    make install
    set_current_app_clean_strip_cd strace $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "elfutils" ]; then
  ver="0.196";
  if should_make elfutils $ver; then
    download_unpack_source https://sourceware.org/elfutils/ftp/$ver/elfutils-$ver.tar.bz2 elfutils elfutils-$ver 1
    mkdir $out/elfutils/elfutils-$ver-build
    cd $out/elfutils/elfutils-$ver-build
    ../elfutils-$ver/configure --prefix=/app/elfutils/$prefix$ver
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 elfutils $prefix$ver
    make install
    rm /app/elfutils/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 elfutils $prefix$ver 1
    create_dev_package2 elfutils $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "rsync" ]; then
  ver="3.5.2";
  if should_make rsync $ver; then
    download_unpack_source https://download.samba.org/pub/rsync/src/rsync-$ver.tar.gz rsync rsync-$ver 1
    ./configure --disable-xxhash --disable-lz4 --prefix=$output/app/rsync/$prefix$ver
    make all -j$cpu_num
    create_app rsync $prefix$ver
    make install
    set_current_app_clean_strip_cd rsync $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "bash-completion" ]; then
  ver="2.19.0";
  if should_make bash-completion $ver; then
    download_unpack_source https://github.com/scop/bash-completion/releases/download/2.19.0/bash-completion-2.19.0.tar.xz bash-completion bash-completion-$ver 1
    ./configure --prefix=$output/app/bash-completion/$prefix$ver
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 bash-completion $prefix$ver
    make install
    set_current_app_clean_strip_cd2 bash-completion $prefix$ver 1
  fi
fi
# ----------------------------- basic - fs ----------------------------------------------------
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "e2fsprogs" ]; then
  ver="1.47.4";
  if should_make bash $ver; then
    download_unpack_source https://git.kernel.org/pub/scm/fs/ext2/e2fsprogs.git/snapshot/e2fsprogs-$ver.tar.gz e2fsprogs e2fsprogs-$ver 1
    ./configure LDFLAGS=-static --enable-symlink-install  --enable-relative-symlinks --prefix=/app/e2fsprogs/$prefix$ver \
       --with-crond-dir=/app/e2fsprogs/$prefix$ver/crond
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 e2fsprogs $prefix$ver
    make install
    rm -f /app/e2fsprogs/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 e2fsprogs $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "dosfstools" ]; then
  ver="4.2";
  if should_make dosfstools $ver; then
    download_unpack_source https://github.com/dosfstools/dosfstools/releases/download/v4.2/dosfstools-4.2.tar.gz dosfstools dosfstools-$ver 1
    ./configure --prefix=$output/app/dosfstools/$prefix$ver
    make all -j$cpu_num
    create_app dosfstools $prefix$ver
    make install
    set_current_app_clean_strip_cd dosfstools $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "gptfdisk" ]; then
  ver="1.0.10";
  if should_make gptfdisk $ver; then
    download_unpack_source https://sourceforge.net/projects/gptfdisk/files/gptfdisk/$ver/gptfdisk-$ver.tar.gz/download gptfdisk-$ver gptfdisk-$ver 1
    make -j$cpu_num 
    create_app gptfdisk $prefix$ver
    for folderentry in bin man8; do
      mkdir $output/app/gptfdisk/$prefix$ver/$folderentry
    done
    for binentry in cgdisk gdisk sgdisk fixparts; do
      cp $binentry $output/app/gptfdisk/$prefix$ver/bin
    done
    cp *.8 $output/app/gptfdisk/$prefix$ver/man8
    set_current_app_clean_strip_cd gptfdisk $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "parted" ]; then
  ver="3.7";
  if should_make parted $ver; then
    install_host_deps "libdevmapper-dev libreadline-dev"
    download_unpack_source https://ftp.gnu.org/gnu/parted/parted-$ver.tar.xz parted parted-$ver 1
    mkdir $out/parted/parted-$ver-build
    cd $out/parted/parted-$ver-build
    ../parted-$ver/configure --prefix=/app/parted/$prefix$ver --disable-static
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 parted $prefix$ver
    make install
    set_current_app_clean_strip_cd2 parted $prefix$ver 1
    create_dev_package2 parted $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "cryptsetup" ]; then
  ver="2.8.8";
  if should_make cryptsetup $ver; then
    install_host_deps "asciidoctor libpopt-dev libjson-c-dev libssh-dev"
    download_unpack_source https://cdn.kernel.org/pub/linux/utils/cryptsetup/v2.8/cryptsetup-$ver.tar.xz cryptsetup cryptsetup-$ver 1
    ./configure --prefix=/app/cryptsetup/$prefix$ver
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 cryptsetup $prefix$ver
    make install
    set_current_app_clean_strip_cd2 cryptsetup $prefix$ver 1
    create_dev_package2 cryptsetup $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "ffmpeg" ]; then
  ver="9.1";
  ver="7.1.5"; #libavcodec61 required from sdl
  if should_make ffmpeg $ver; then
    download_unpack_source https://ffmpeg.org/releases/ffmpeg-$ver.tar.xz ffmpeg ffmpeg-$ver 1
    ./configure --prefix=/app/ffmpeg/$prefix$ver --enable-gpl --disable-static  --enable-shared
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 ffmpeg $prefix$ver
    make install
    cp LICENSE.md /app/ffmpeg/$prefix$ver
    set_current_app_clean_strip_cd2 ffmpeg $prefix$ver 1
#    create_dev_package2 cryptsetup $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libva" ]; then
  ver="2.24.1";
  if should_make libva $ver; then
    download_unpack_source https://github.com/intel/libva/releases/download/$ver/libva-$ver.tar.bz2 libva libva-$ver 1
    meson setup -Dprefix=/app/libva/$prefix$ver --libdir=lib --buildtype minsize _build
    meson compile -C _build
    create_app_in_tmp_and_link_it libva $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd2 libva $prefix$ver 1
#    create_dev_package2 cryptsetup $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libvdpau" ]; then
  ver="1.5";
  if should_make libvdpau $ver; then
    download_unpack_source https://gitlab.freedesktop.org/vdpau/libvdpau/-/archive/$ver/libvdpau-$ver.tar.bz2?ref_type=tags libvdpau libvdpau-$ver 1
    meson setup -Dprefix=/app/libvdpau/$prefix$ver --libdir=lib --buildtype minsize _build
    meson compile -C _build
    create_app_in_tmp_and_link_it libvdpau $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd2 libvdpau $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "lvm2" ]; then
  ver="2.03.42";
  if should_make lvm2 $ver; then
    install_host_deps "libaio-dev"
    download_unpack_source https://sourceware.org/pub/lvm2/releases/LVM2.$ver.tgz lvm2 LVM2.$ver 1
    ./configure --enable-static_link --without-udev
#    ./configure --enable-static-link --disable-selinux --disable-shared --without-udev --without-systemd \
#           --disable-udev_sync --disable-udev_rules --disable-udev-rule-exec-detection #--prefix=$output/app/lvm2/$prefix$ver --enable-pkgconfig
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 lvm2 $prefix$ver
    make DESTDIR=/app/lvm2/$prefix$ver install
    cd /app/lvm2/$prefix$ver/lib
    ln -s libdevmapper.so.1.02 libdevmapper.so.1.02.1 # cross fingers this version works
    ln -s libdevmapper.so.1.02 libdevmapper.so
    mv /app/lvm2/$prefix$ver/usr/include /app/lvm2/$prefix$ver
    rm -r -f /app/lvm2/$prefix$ver/usr/lib
    set_current_app_clean_strip_cd2 lvm2 $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "smartmontools" ]; then
  rel="7_5";
  ver="7.5";
  if should_make smartmontools $ver; then
    download_unpack_source https://github.com/smartmontools/smartmontools/releases/download/RELEASE_$rel/smartmontools-$ver.tar.gz smartmontools smartmontools-$ver 1
    ./configure --prefix=/app/smartmontools/current
    make -j$cpu_num
    create_app smartmontools $prefix$ver
    set_current_app smartmontools $prefix$ver 1
    make install
    set_current_app_clean_strip_cd smartmontools $prefix$ver 1
  fi
fi
# ----------------------------- basic - usefull libs ------------------------------------------
if [ "$package" == "fs" ] || [ "$package" == "libunistring" ]; then
  ver="1.5";
  if should_make libunistring $ver; then
    download_unpack_source https://ftp.gnu.org/gnu/libunistring/libunistring-$ver.tar.gz libunistring libunistring-$ver 1
    ./configure --prefix=/app/libunistring/$prefix$ver --enable-libdane --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libunistring $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libunistring $prefix$ver 1
    create_dev_package2 libunistring $prefix$ver include share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libpsl" ]; then
  ver="0.23.3";
  if should_make libpsl $ver; then
    download_unpack_source https://github.com/rockdaboot/libpsl/releases/download/$ver/libpsl-$ver.tar.lz libpsl libpsl-$ver 1
    ./configure --prefix=/app/libpsl/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libpsl $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libpsl $prefix$ver 1
    create_dev_package2 libpsl $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "popt" ]; then
  ver="1.19";
  if should_make popt $ver; then
    download_unpack_source https://github.com/rpm-software-management/popt/archive/refs/tags/popt-$ver-release.tar.gz popt popt-popt-$ver-release 1
    ./autogen.sh
    ./configure --prefix=/app/popt/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 popt $prefix$ver
    make install
    set_current_app_clean_strip_cd2 popt $prefix$ver 1
    create_dev_package2 popt $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libbsd" ]; then
  ver="0.12.2";
  if should_make libbsd $ver; then
    download_unpack_source https://libbsd.freedesktop.org/releases/libbsd-$ver.tar.xz libbsd libbsd-$ver 1
    install_host_deps "automake autogen libtool"
#    echo $ver > .dist-version
    ./autogen
    ./configure --prefix=/app/libbsd/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libbsd $prefix$ver
    make install
    rm /app/libbsd/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 libbsd $prefix$ver 1
    create_dev_package2 libbsd $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libedit" ]; then
  ver="20260512-3.1";
  if should_make libedit $ver; then
    download_unpack_source https://www.thrysoee.dk/editline/libedit-$ver.tar.gz libedit libedit-$ver 1
    ./configure --prefix=/app/libedit/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libedit $prefix$ver
    make install
    cd /app/libedit/$prefix$ver/lib
    ln -s libedit.so libedit.so.2 # debian has other versioning than package?
    set_current_app_clean_strip_cd2 libedit $prefix$ver 1
    create_dev_package2 libedit $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "giflib" ]; then
  ver="6.1.3";
  if should_make giflib $ver; then
    download_unpack_source https://sourceforge.net/projects/giflib/files/giflib-6.x/giflib-$ver.tar.gz/download giflib giflib-$ver 1
    sed -i "s|/usr/local|/app/giflib/$prefix$ver|g" Makefile
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 giflib $prefix$ver
    make install
    rm /app/giflib/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 giflib $prefix$ver 1
    create_dev_package2 giflib $prefix$ver include share/doc
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "linux-pam" ]; then
  ver="1.7.3";
  if should_make linux-pam $ver; then
    download_unpack_source https://github.com/linux-pam/linux-pam/archive/refs/tags/v$ver.tar.gz linux-pam linux-pam-$ver 1
    meson setup -Dprefix=/app/linux-pam/$prefix$ver -Dlibdir=lib _build \
          -Dvendordir=/app/linux-pam/$prefix$ver/usr/share/pam -Dlocalstatedir=/app/linux-pam/$prefix$ver/var
    ninja -C _build
    create_app_in_tmp_and_link_it2 linux-pam $prefix$ver
    ninja -C _build install
    cp COPYING /app/linux-pam/$prefix$ver
    set_current_app_clean_strip_cd2 linux-pam $prefix$ver 1
#    create_dev_package2 libevdev $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "gmp" ]; then
  ver="6.3.0";
  if should_make gmp $ver; then
    download_unpack_source https://gmplib.org/download/gmp/gmp-$ver.tar.xz gmp gmp-$ver 1
    ./configure --prefix=/app/gmp/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 gmp $prefix$ver
    make install
    set_current_app_clean_strip_cd2 gmp $prefix$ver 1
    create_dev_package2 gmp $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libmd" ]; then
  ver="1.3.0";
  if should_make libmd $ver; then
    download_unpack_source https://libbsd.freedesktop.org/releases/libmd-$ver.tar.xz libmd libmd-$ver 1
#    install_host_deps "automake autogen libtool"
#    echo $ver > .dist-version
    ./autogen
    ./configure --prefix=/app/libmd/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libmd $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libmd $prefix$ver 1
    create_dev_package2 libmd $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "mtdev" ]; then
  ver="1.1.7";
  if should_make mtdev $ver; then
    download_unpack_source https://bitmath.org/code/mtdev/mtdev-$ver.tar.bz2 mtdev mtdev-$ver 1
    ./configure --prefix=/app/mtdev/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 mtdev $prefix$ver
    make install
    set_current_app_clean_strip_cd2 mtdev $prefix$ver 1
    create_dev_package2 mtdev $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libevdev" ]; then
  ver="1.14.0";
  if should_make libevdev $ver; then
    download_unpack_source https://gitlab.freedesktop.org/libevdev/libevdev/-/archive/libevdev-$ver/libevdev-libevdev-$ver.tar.bz2?ref_type=tags \
        libevdev libevdev-libevdev-$ver 1
    meson setup -Dprefix=/app/libevdev/$prefix$ver -Dlibdir=lib -Ddocumentation=disabled _build
    ninja -C _build
    create_app_in_tmp_and_link_it2 libevdev $prefix$ver
    ninja -C _build install
    set_current_app_clean_strip_cd2 libevdev $prefix$ver 1
    create_dev_package2 libevdev $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "pcre2" ]; then
  ver="10.47";
  if should_make pcre2 $ver; then
    download_unpack_source https://github.com/PCRE2Project/pcre2/releases/download/pcre2-$ver/pcre2-$ver.tar.gz pcre2 pcre2-$ver 1
    ./configure --prefix=/app/pcre2/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 pixman $prefix$ver
    make install
    mv /app/pcre2/$prefix$ver/share/doc/pcre2/LICENCE.md /app/pcre2/$prefix$ver
    rm /app/pcre2/$prefix$ver/share/doc/pcre2/COPYING
    set_current_app_clean_strip_cd2 pcre2 $prefix$ver 1
    create_dev_package2 pcre2 $prefix$ver include lib/pkgconfig share/man/man3 share/doc/pcre2/html
    ln -s /app/pcre2/$prefix$ver/LICENCE.md /app/pcre2-dev/$prefix$ver/LICENSE.md
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "gcc" ]; then
#  ver="14.2.0";
#  ver="16.2.0";
  ver="15.3.0";
  if should_make gcc $ver; then
    # compilation can be done in tmpfs (ca. 4,3 GB)
    download_unpack_source https://ftp.gnu.org/gnu/gcc/gcc-$ver/gcc-$ver.tar.xz gcc gcc-$ver 1
    contrib/download_prerequisites
    mkdir ../gcc-$ver-build
    cd ../gcc-$ver-build
    ../gcc-$ver/configure --enable-shared --disable-multilib --prefix= --enable-languages=c,c++ --disable-bootstrap \
          --enable-default-pie --enable-default-ssp
    make all -j$cpu_num
    create_app_in_tmp_and_link_it gcc $prefix$ver
    make DESTDIR=/app/gcc/current install-strip
    rsync -a /app/gcc/current/lib64/* /app/gcc/current/lib
    rm -r /app/gcc/current/lib64
    rsync -a $curdir/in/gcc/ /app/gcc/current
    remove_duplicates_cd /app/gcc/current/bin
    remove_duplicates_cd /app/gcc/current/share/man/man1
    create_app gcclib $prefix$ver
    mkdir /app/gcclib/$prefix$ver/lib
    mv /app/gcc/current/lib/lib* /app/gcclib/$prefix$ver/lib
#    rm /app/gcclib/$prefix$ver/lib/*.a #fixme: maybe need to reconsider it - update: needed for compiling binutils
    set_current_app_clean_strip_cd gcc $prefix$ver 1
    cd /app/gcc/current
    ln -s gcc cc
    set_current_app_clean_strip_cd gcclib $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "glib" ]; then
  #glib (GTK, gnome), not GNU C library
  ver="2.89.1";
  ver="2.90.1";
  if should_make glib $ver; then
    download_unpack_source https://github.com/GNOME/glib/archive/refs/tags/$ver.tar.gz glib glib-$ver 1
    if [ -d "subprojects/packagefiles" ]; then
      cd subprojects
      meson subprojects download --sourcedir ..
      rm -r gvdb
      rm -r packagecache
      rm -r packagefiles
      cd ..
    fi
    find * -name '*.c' -type f -exec bash -c 'sed -i "s/\/bin\/sh/\/app\/busybox\/current\/bin\/sh/g" {}' \;
    mkdir ../$prefix$ver-compile
    ln -s ../$prefix$ver-compile _build
    meson setup -Dprefix=/app/glib/current --libdir=lib --buildtype minsize _build
return
    meson compile -C _build
    create_app_in_tmp_and_link_it glib $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd glib $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libxslt" ]; then
  ver="1.1.45";
  if should_make libxslt $ver; then
    download_unpack_source https://gitlab.gnome.org/GNOME/libxslt/-/archive/v1.1.45/libxslt-v1.1.45.tar.gz  libxslt libxslt-v$ver 1
    PKG_CONFIG_PATH=/app/libxml2-dev/current/lib/pkgconfig ./autogen.sh --prefix=/app/libxslt/$prefix$ver  --exec-prefix=/app/libxslt/$prefix$ver
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libxslt $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libxslt $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libxml2" ]; then
#CURRENT
#no version available problem
  ver="2.15.4";
  if should_make libxml2 $ver; then
    download_unpack_source https://gitlab.gnome.org/GNOME/libxml2/-/archive/v$ver/libxml2-v$ver.tar.bz2 libxml2 libxml2-v$ver 1
#    meson setup -Dprefix=/app/libxml2/current --buildtype release _build -Dlibdir=lib -Dstrip=false -Dlegacy=enabled -Ddebug=true -Dc_std=gnu23
#    meson compile -C _build
#    meson install -C _build

     #    this applies only one version
     #    cp $curdir/in/libxml2/lib.vers .
     #        LDFLAGS=-Wl,--version-script=lib.vers \
     # no need for ./configure after this
    ./autogen.sh --prefix=/app/libxml2/current  --exec-prefix=/app/libxml2/current --with-gnu-ld  \
        --libdir=/app/libxml2/current/lib --with-legacy --enable-dependency-tracking --enable-aix-soname=both
     #--with-icu --with-history --with-legacy

#    cmake -DCMAKE_INSTALL_PREFIX=/app/libxml2/current -DCMAKE_BUILD_TYPE=Release .

    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libxml2 $prefix$ver
    #2 next lines added specially to handle installing to current
    rm /app/libxml2/current
    ln -s /app/libxml2/$prefix$ver /app/libxml2/current
    make install
    cd /app/libxml2/current/lib
    ln -s libxml2.so libxml2.so.2
    set_current_app_clean_strip_cd2 libxml2 $prefix$ver 1
    create_dev_package2 libxml2 $prefix$ver include lib/pkgconfig lib/cmake
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libxcrypt" ]; then
  ver="4.5.2";
  if should_make libxcrypt $ver; then
    download_unpack_source https://github.com/besser82/libxcrypt/releases/download/v$ver/libxcrypt-$ver.tar.xz libxcrypt libxcrypt-$ver 1
    mkdir $out/libxcrypt/libxcrypt-$ver-build
    cd $out/libxcrypt/libxcrypt-$ver-build
    ../libxcrypt-$ver/configure --prefix=/app/libxcrypt/$prefix$ver --disable-static
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 libxcrypt $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libxcrypt $prefix$ver 1
    create_dev_package2 libxcrypt $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libselinux" ]; then
  ver="3.11";
  if should_make libselinux $ver; then
    download_unpack_source https://github.com/SELinuxProject/selinux/releases/download/$ver/libselinux-$ver.tar.gz libselinux libselinux-$ver 1
    create_app_in_tmp_and_link_it2 libselinux $prefix$ver
    make -j$cpu_num DESTDIR=/app/libselinux/$prefix$ver install
    cp LICENSE /app/libselinux/$prefix$ver
    cd /app/libselinux/$prefix$ver/lib
    ln -s libselinux.so.1 libselinux.so
    rm /app/libselinux/$prefix$ver/usr/lib/*.a
    set_current_app_clean_strip_cd2 libselinux $prefix$ver 1
    create_dev_package2 libselinux $prefix$ver usr/include usr/lib/pkgconfig usr/share/man/man3
    ln -s /app/libselinux/$prefix$ver/LICENSE /app/libselinux-dev/$prefix$ver
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libestr" ]; then
  ver="0.1.11";
  if should_make libestr $ver; then
    download_unpack_source https://github.com/rsyslog/libestr/archive/refs/tags/v$ver.tar.gz libestr libestr-$ver 1
    mkdir $out/libestr/libestr-$ver-build
    cd $out/libestr/libestr-$ver-build
    ../libestr-$ver/autogen.sh
    ../libestr-$ver/configure --prefix=/app/libestr/$prefix$ver --disable-static
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 libestr $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libestr $prefix$ver 1
    create_dev_package2 libestr $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libfastjson" ]; then
  ver="1.2609.0";
  if should_make libfastjson $ver; then
    download_unpack_source https://github.com/rsyslog/libfastjson/releases/download/v$ver/libfastjson-$ver.tar.gz libfastjson libfastjson-$ver 1
    mkdir $out/libfastjson/libfastjson-$ver-build
    cd $out/libfastjson/libfastjson-$ver-build
    ../libfastjson-$ver/autogen.sh
    ../libfastjson-$ver/configure --prefix=/app/libfastjson/$prefix$ver --disable-static
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 libfastjson $prefix$ver
    make install
    cp ../libfastjson-$ver/COPYING /app/libfastjson/$prefix$ver
    set_current_app_clean_strip_cd2 libfastjson $prefix$ver 1
    create_dev_package2 libfastjson $prefix$ver include lib/pkgconfig
    ln -s /app/libfastjson/$prefix$ver/COPYING /app/libfastjson-dev/$prefix$ver
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libpng" ]; then
  ver="1.6.59";
  if should_make libpng $ver; then
    download_unpack_source https://sourceforge.net/projects/libpng/files/libpng16/$ver/libpng-$ver.tar.xz/download libpng libpng-$ver 1
    ./configure --prefix=/app/libpng/$prefix$ver --disable-static
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 libpng $prefix$ver
    make install
    cp LICENSE /app/libpng/$prefix$ver
    set_current_app_clean_strip_cd2 libpng $prefix$ver 1
    create_dev_package2 libpng $prefix$ver include lib/pkgconfig share/man/man3
    ln -s /app/libpng/$prefix$ver/LICENSE /app/libpng-dev/$prefix$ver/LICENSE
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "harfbuzz" ]; then
  ver="15.0.0";
  if should_make harfbuzz $ver; then
    download_unpack_source https://github.com/harfbuzz/harfbuzz/archive/refs/tags/$ver.tar.gz harfbuzz harfbuzz-$ver 1
    meson setup -Dprefix=/app/harfbuzz/$prefix$ver --buildtype release -Dlibdir=lib _build
    meson compile -C _build
    create_app_in_tmp_and_link_it2 harfbuzz $prefix$ver
    meson install -C _build
    cp COPYING /app/harfbuzz/$prefix$ver
    set_current_app_clean_strip_cd2 harfbuzz $prefix$ver 1
    create_dev_package2 harfbuzz $prefix$ver include lib/pkgconfig lib/cmake share/gtk-doc
    ln -s /app/harfbuzz/$prefix$ver/COPYING /app/harfbuzz-dev/$prefix$ver/COPYING
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libepoxy" ]; then
  ver="1.5.10";
  if should_make libepoxy $ver; then
    download_unpack_source https://github.com/anholt/libepoxy/archive/refs/tags/$ver.tar.gz libepoxy libepoxy-$ver 1
    meson setup -Dprefix=/app/libepoxy/$prefix$ver --buildtype release -Dlibdir=lib _build
    meson compile -C _build
    create_app_in_tmp_and_link_it2 libepoxy $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd2 libepoxy $prefix$ver 1
    create_dev_package2 libepoxy $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "freetype" ]; then
  ver="2.15.0";
  if should_make freetype $ver; then
    download_unpack_source https://download.savannah.gnu.org/releases/freetype/freetype-$ver.tar.gz freetype  freetype-$ver 1
    ./configure --prefix=/app/freetype/$prefix$ver --disable-static
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 freetype $prefix$ver
    make install
    set_current_app_clean_strip_cd2 freetype $prefix$ver 1
    create_dev_package2 freetype $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "json-c" ]; then
  ver="0.19-20260627";
  if should_make json-c $ver; then
    download_unpack_source https://github.com/json-c/json-c/archive/refs/tags/json-c-$ver.tar.gz json-c json-c-json-c-$ver 1
#    I don't see pc and cmake files with meson
#    meson setup -Dprefix=$output/app/json-c/$prefix$ver --libdir lib --buildtype release _build
#    meson compile -C _build
#    meson install -C _build
    cmake -DCMAKE_INSTALL_PREFIX=/app/json-c/$prefix$ver -DCMAKE_BUILD_TYPE=Release .
    create_app_in_tmp_and_link_it2 json-c $prefix$ver
    cmake --build . --config Release --target install
    rm /app/json-c/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 json-c $prefix$ver 1
    create_dev_package2 json-c $prefix$ver include lib/pkgconfig lib/cmake
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libssh" ]; then
  ver="0.11";
  if should_make libssh $ver; then
    download_unpack_source https://git.libssh.org/projects/libssh.git/snapshot/stable-$ver.tar.gz libssh stable-$ver 1
    mkdir build
    cd build
    cmake -DCMAKE_INSTALL_PREFIX=/app/libssh/$prefix$ver -DCMAKE_BUILD_TYPE=Release .. -DWITH_GSSAPI=OFF
    create_app_in_tmp_and_link_it2 libssh $prefix$ver
    cmake --build . --config Release --target install
    set_current_app_clean_strip_cd2 libssh $prefix$ver 1
    create_dev_package2 libssh $prefix$ver include lib/pkgconfig lib/cmake
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libexpat" ]; then
  ver="2.10.0";
  ver2="2_10_0";
  if should_make libexpat $ver; then
    download_unpack_source https://github.com/libexpat/libexpat/releases/download/R_$ver2/expat-$ver.tar.xz libexpat expat-$ver 1
    ./configure --prefix=/app/libexpat/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libexpat $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libexpat $prefix$ver 1
    create_dev_package2 libexpat $prefix$ver include lib/pkgconfig lib/cmake
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libdrm" ]; then
  ver="2.4.134";
  if should_make libdrm $ver; then
    download_unpack_source https://dri.freedesktop.org/libdrm/libdrm-$ver.tar.xz libdrm libdrm-$ver 1
    meson setup _build/ --prefix=/app/libdrm/$prefix$ver --libdir=lib
    create_app_in_tmp_and_link_it2 libdrm $prefix$ver
    ninja -C _build/ install
    set_current_app_clean_strip_cd2 libdrm $prefix$ver 1
    create_dev_package2 libdrm $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libpciaccess" ]; then
  ver="0.19";
  if should_make libpciaccess $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/lib/libpciaccess-$ver.tar.xz libpciaccess libpciaccess-$ver 1
    meson setup -Dprefix=/app/libpciaccess/$prefix$ver -Dlibdir=lib _build
    meson compile -C _build
    create_app_in_tmp_and_link_it2 libpciaccess $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd2 libpciaccess $prefix$ver 1
    create_dev_package2 libpciaccess $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libxxf86vm" ]; then
  ver="1.1.7";
  if should_make libxxf86vm $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/lib/libXxf86vm-$ver.tar.xz libXxf86vm libXxf86vm-$ver 1
    meson setup -Dprefix=/app/libxxf86vm/$prefix$ver _build -Dlibdir=lib
    meson compile -C _build
    create_app_in_tmp_and_link_it2 libxxf86vm $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd2 libxxf86vm $prefix$ver 1
    create_dev_package2 libxxf86vm $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libffi" ]; then
  ver="3.8.0";
  if should_make libffi $ver; then
    download_unpack_source https://github.com/libffi/libffi/archive/refs/tags/v$ver.tar.gz libffi libffi-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/libffi/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libffi $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libffi $prefix$ver 1
    create_dev_package2 libffi $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libudev-zero" ]; then
  ver="1.0.5";
  if should_make libudev-zero $ver; then
    download_unpack_source https://github.com/illiliti/libudev-zero/archive/refs/tags/$ver.tar.gz libudev-zero libudev-zero-$ver 1
    #    install_host_deps "libusb-dev libudev-dev"
    meson setup -Dprefix=/app/libudev-zero/$prefix$ver -Dlibdir=lib _build -Dstrip=true -Ddefault_library=shared
    meson compile -C _build
    create_app_in_tmp_and_link_it2 libudev-zero $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd2 libudev-zero $prefix$ver 1
    create_dev_package2 libudev-zero $prefix$ver include lib/pkgconfig
  fi
fi
# -------------------------------- basic - compression libs and tools ----------------------
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "zstd" ]; then
  ver="1.5.7";
  if should_make zstd $ver; then
    download_unpack_source https://github.com/facebook/zstd/releases/download/v$ver/zstd-$ver.tar.gz zstd zstd-$ver 1
    cd build/meson
    meson setup -Dprefix=/app/zstd/$prefix$ver -Dlibdir=lib -Dbuildtype=release -Dstrip=true -Ddefault_library=shared _build
    create_app_in_tmp_and_link_it2 zstd $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd2 zstd $prefix$ver 1
    create_dev_package2 zstd $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "zlib" ]; then
  ver="1.3.2";
  ver="1.4";
  if should_make zlib $ver; then
    download_unpack_source https://zlib.net/zlib-$ver.tar.xz zlib zlib-$ver 1
#    ./configure --sharedlibdir=/app/zlib/$prefix$ver/lib \
#       --libdir=/app/zlib-dev/$prefix$ver/lib --includedir=/app/zlib-dev/$prefix$ver/include --mandir=/app/zlib-dev/$prefix$ver/man
    ./configure --sharedlibdir=/app/zlib/$prefix$ver/lib \
       --libdir=/app/zlib/$prefix$ver/lib --includedir=/app/zlib/$prefix$ver/include --mandir=/app/zlib/$prefix$ver/man
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 zlib $prefix$ver
    make install
    rm /app/zlib/$prefix$ver/lib/*.a
    cp LICENSE /app/zlib/$prefix$ver
    set_current_app_clean_strip_cd2 zlib $prefix$ver 1
    create_dev_package2 zlib $prefix$ver include man lib/pkgconfig
    ln -s /app/zlib/$prefix$ver/LICENSE /app/zlib-dev/$prefix$ver/LICENSE
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "xzutils" ]; then
  ver="5.8.4";
  if should_make xzutils $ver; then
    download_unpack_source https://github.com/tukaani-project/xz/releases/download/v$ver/xz-$ver.tar.xz xzutils xz-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/xzutils/$prefix$ver --includedir=/app/xzutils/$prefix$ver/include
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 xzutils $prefix$ver
    make install
    rm /app/xzutils/$prefix$ver/lib/*.a
    rm /app/xzutils/$prefix$ver/lib/*.la
    set_current_app_clean_strip_cd2 xzutils $prefix$ver 1
    mv /app/xzutils/$prefix$ver/share/doc/xz/COPYING* /app/xzutils/$prefix$ver
    create_dev_package2 xzutils $prefix$ver include lib/pkgconfig share/doc/xz/examples
    mv /app/xzutils/$prefix$ver/share/doc/xz/*format.txt /app/xzutils-dev/$prefix$ver/share/doc/xz
    ln -s /app/xzutils/$prefix$ver/COPYING /app/xzutils-dev/$prefix$ver/COPYING
    ln -s /app/xzutils/$prefix$ver/COPYING.0BSD /app/xzutils-dev/$prefix$ver/COPYING.0BSD
    ln -s /app/xzutils/$prefix$ver/COPYING.GPLv2 /app/xzutils-dev/$prefix$ver/COPYING.GPLv2
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "bzip2" ]; then
  ver="1.0.8";
  if should_make bzip2 $ver; then
    download_unpack_source https://sourceware.org/pub/bzip2/bzip2-$ver.tar.gz bzip2 bzip2-$ver 1
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 bzip2 $prefix$ver
    make install PREFIX=/app/bzip2/$prefix$ver
    make clean
    make -f Makefile-libbz2_so -j$cpu_num
    cp libbz2.so* /app/bzip2/$prefix$ver/lib
    rm /app/bzip2/$prefix$ver/lib/*.a
    cd /app/bzip2/$prefix$ver/bin
    rm bzcmp
    ln -s bzdiff bzcmp
    rm bzegrep
    rm bzfgrep
    ln -s bzgrep bzegrep
    ln -s bzgrep bzfgrep
    rm bzless
    ln -s bzmore bzless
    remove_duplicates_cd /app/bzip2/$prefix$ver/bin
    remove_duplicates_cd /app/bzip2/$prefix$ver/lib
    remove_duplicates_cd /app/bzip2/$prefix$ver/man/man1
    set_current_app_clean_strip_cd2 bzip2 $prefix$ver 1
    create_dev_package2 bzip2 $prefix$ver include
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "brotli" ]; then
  ver="1.2.0";
  if should_make brotli $ver; then
    download_unpack_source https://github.com/google/brotli/archive/refs/tags/v$ver.tar.gz brotli brotli-$ver 1
    mkdir out && cd out
    cmake -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=$output/app/brotli/$prefix$ver ..
    create_app_in_tmp_and_link_it2 brotli $prefix$ver
    cmake --build . --config Release --target install
    set_current_app_clean_strip_cd2 brotli $prefix$ver 1
    create_dev_package2 brotli $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
# -------------------------------- basic - info --------------------------------------------
if [ "$package" == "fs" ] || [ "$package" == "dmidecode" ]; then
  ver="3.7";
  if should_make dmidecode $ver; then
    download_unpack_source https://download.savannah.gnu.org/releases/dmidecode/dmidecode-$ver.tar.xz dmidecode dmidecode-$ver 1
    make all -j$cpu_num
    create_app dmidecode $prefix$ver
#    we need make install - this could work with changing DESTDIR maybe
    for folderentry in bin man8 completion; do
      mkdir $output/app/dmidecode/$prefix$ver/$folderentry
    done
    for binentry in biosdecode dmidecode ownership vpddecode; do
      cp $binentry $output/app/dmidecode/$prefix$ver/bin
    done
    cp completion/* $output/app/dmidecode/$prefix$ver/completion
    cp man/*.8 $output/app/dmidecode/$prefix$ver/man8
    set_current_app_clean_strip_cd dmidecode $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "upower" ]; then
  ver="1.91.6";
  if should_make upower $ver; then
    download_unpack_source https://gitlab.freedesktop.org/upower/upower/-/archive/v1.91.6/upower-v1.91.6.tar.bz2 upower upower-v$ver 1
    PKG_CONFIG_LIBDIR=/app/libudev-zero-dev/current/lib/pkgconfig meson setup -Dprefix=$output/app/upower/$prefix$ver _build
    meson compile -C _build
    create_app_in_tmp_and_link_it2 upower $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd2 upower $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "pciutils" ]; then
  ver="3.15.0";
  if should_make pciutils $ver; then
    download_unpack_source https://github.com/pciutils/pciutils/releases/download/v$ver/pciutils-$ver.tar.gz pciutils pciutils-$ver 1
    sed -i 's/HWDB=/HWDB=no/g' Makefile
    make all SHARED=yes PREFIX=/app/pciutils/current -j$cpu_num
    create_app_in_tmp_and_link_it pciutils $prefix$ver
    make SHARED=yes PREFIX=/app/pciutils/current  install
    set_current_app_clean_strip_cd pciutils $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "lm-sensors" ]; then
  ver="3-6-2";
  if should_make lm-sensors $ver; then
    download_unpack_source https://github.com/lm-sensors/lm-sensors/archive/refs/tags/V$ver.tar.gz lm-sensors lm-sensors-$ver 1
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 lm-sensors $prefix$ver
    make install PREFIX=/app/lm-sensors/$prefix$ver
    rm /app/lm-sensors/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 lm-sensors $prefix$ver 1
    create_dev_package2 lm-sensors $prefix$ver include man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "yad" ]; then
  ver="15.0";
  if should_make iw $ver; then
    download_unpack_source https://github.com/v1cont/yad/archive/refs/tags/v15.0.tar.gz yad yad-$ver 1
    autoreconf -ivf
    ./configure --prefix=/app/yad/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 yad $prefix$ver
    make install
    set_current_app_clean_strip_cd2 yad $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "iw" ]; then
  ver="6.17";
  if should_make iw $ver; then
    download_unpack_source https://www.kernel.org/pub/software/network/iw/iw-6.17.tar.xz iw iw-$ver 1
    PKG_CONFIG_PATH=/app/libnl/current/lib/pkgconfig make
    create_app_in_tmp_and_link_it2 iw $prefix$ver
    mkdir /app/iw/$prefix$ver/bin
    cp iw /app/iw/$prefix$ver/bin
    mkdir /app/iw/$prefix$ver/man8
    cp iw.8 /app/iw/$prefix$ver/man8
    set_current_app_clean_strip_cd2 iw $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libdecor" ]; then
  ver="0.2.5";
  if should_make libdecore $ver; then
    download_unpack_source https://gitlab.freedesktop.org/libdecor/libdecor/-/releases/0.2.5/downloads/libdecor-0.2.5.tar.xz libdecor libdecor-$ver 1
    meson setup -Dprefix=$output/app/libdecor/$prefix$ver _build -Dlibdir=lib
    meson compile -C _build
    create_app_in_tmp_and_link_it2 libdecor $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd2 libdecor $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libusb" ]; then
  ver="1.0.30";
  if should_make libusb $ver; then
    download_unpack_source https://github.com/libusb/libusb/archive/refs/tags/v1.0.30.tar.gz libusb libusb-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/libusb/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libusb $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libusb $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "usbutils" ]; then
  ver="020";
  if should_make usbutils $ver; then
    download_unpack_source https://github.com/gregkh/usbutils/archive/refs/tags/v$ver.tar.gz usbutils usbutils-$ver 1
    install_host_deps "libusb-dev libudev-dev"
    meson setup -Dprefix=$output/app/usbutils/$prefix$ver _build
    meson compile -C _build
    create_app usbutils $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd usbutils $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "i2c-tools" ]; then
  ver="4.4";
  if should_make i2c-tools $ver; then
    download_unpack_source https://www.kernel.org/pub/software/utils/i2c-tools/i2c-tools-$ver.tar.xz i2c-tools i2c-tools-$ver 1
    sed -i "s/\/usr\/local/\/app\/i2c-tools\/$prefix$ver/g" Makefile
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 i2c-tools $prefix$ver
    make install
    rm /app/i2c-tools/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 i2c-tools $prefix$ver 1
    create_dev_package2 i2c-tools $prefix$ver include
  fi
fi
if [ "$package" == "fs2" ] || [ "$package" == "read-edid" ]; then
  ver="3.0.2";
  if should_make read-edid $ver; then
    install_host_deps "cmake libx86-dev"
    download_unpack_source http://www.polypux.org/projects/read-edid/read-edid-$ver.tar.gz read-edid read-edid-$ver 1
    cmake . -DCMAKE_C_FLAGS="-fcommon"
    echo > COPYING # error with make when doesn't exist
    make
    create_app_in_tmp_and_link_it2 read-edid $prefix$ver
    cmake --install . --prefix /app/read-edid/$prefix$ver
    cp LICENSE /app/read-edid/$prefix$ver
    rm /app/read-edid/$prefix$ver/share/doc/read-edid/COPYING
    set_current_app_clean_strip_cd2 read-edid $prefix$ver 1
  fi
fi
#---------------------------------- basic - network -------------------------------------
if [ "$package" == "fs" ] || [ "$package" == "curl" ]; then
  ver="8.23.0";
  if should_make curl $ver; then
#    ver2="8_23_0";
#    download_unpack_source https://github.com/curl/curl/archive/refs/tags/curl-8_23_0.tar.gz curl curl-curl-$ver2 1
#    cmake -DCMAKE_BUILD_TYPE:STRING=Release  -B build \
#      -D CMAKE_PREFIX_PATH="/app/gnutls/current" \
#      -DCURL_USE_GNUTLS=on -DCURL_USE_OPENSSL=on -DCURL_LIBCURL_VERSIONED_SYMBOLS=on -DBUILD_SHARED_LIBS=on \
#       -DCURL_DISABLE_LDAP=on \
#      -DCMAKE_INSTALL_PREFIX:PATH=/app/curl/current 
#    cmake --build build  --config Release --target all -j$cpu_num
#    create_app_in_tmp_and_link_it curl $prefix$ver
#    cmake --install build
#    cp COPYING /app/curl/current
#link to libcurl-gnutls.so.4
    download_unpack_source https://curl.se/download/curl-$ver.tar.xz curl curl-$ver 1
    ./configure --with-openssl --with-gnutls --prefix=/app/curl/$prefix$ver --enable-versioned-symbols \
        --with-ca-path=/app/ccadb/current/files --with-gnutls --without-openssl --with-libssh2 --disable-ldap --disable-static
    sed -i "s/CURL_GNUTLS_4/CURL_GNUTLS_3/" lib/libcurl.vers  # in 8.23.0 in Debian libcurl_gnutls.so.4 has got CURL_GNUTLS_3
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 curl $prefix$ver
    make install
    cp COPYING /app/curl/$prefix$ver
    cd /app/curl/$prefix$ver/lib
    ln -s libcurl.so libcurl-gnutls.so.4
    cd /
    set_current_app_clean_strip_cd2 curl $prefix$ver 1
    create_dev_package2 curl $prefix$ver include lib/pkgconfig share
    ln -s /app/curl/$prefix$ver/COPYING /app/curl-dev/$prefix$ver/COPYING
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libssh2" ]; then
  ver="1.11.1";
  if should_make libssh2 $ver; then
    download_unpack_source https://github.com/libssh2/libssh2/archive/refs/tags/libssh2-$ver.tar.gz libssh2 libssh2-libssh2-$ver 1
#      -D CMAKE_PREFIX_PATH="/app/libssh2/current" \
#      -DCURL_USE_GNUTLS=on -DCURL_USE_OPENSSL=on -DCURL_LIBCURL_VERSIONED_SYMBOLS=on -DBUILD_SHARED_LIBS=on \
    cmake -DCMAKE_BUILD_TYPE:STRING=Release  -B build -DCMAKE_INSTALL_PREFIX:PATH=/app/libssh2/$prefix$ver
    cmake --build build  --config Release --target all -j$cpu_num
    create_app_in_tmp_and_link_it2 libssh2 $prefix$ver
    cmake --install build
    mv /app/libssh2/$prefix$ver/share/doc/libssh2/COPYING /app/libssh2/$prefix$ver
    rm /app/libssh2/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 libssh2 $prefix$ver 1
    create_dev_package2 libssh2 $prefix$ver include lib/pkgconfig lib/cmake share/man
    ln -s /app/libssh2/$prefix$ver/COPYING /app/libssh2-dev/$prefix$ver/COPYING
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "gnutls" ]; then
#libunistring-dev
#libunbound-dev
  ver="3.7.11";
  if should_make gnutls $ver; then
    download_unpack_source https://www.gnupg.org/ftp/gcrypt/gnutls/v3.7/gnutls-$ver.tar.xz gnutls gnutls-$ver 1
    ./configure --prefix=/app/gnutls/$prefix$ver --enable-libdane --without-tpm2 \
       --without-tpm  --with-included-libtasn1 --disable-guile --disable-rpath  --disable-valgrind-tests   --disable-full-test-suite \
       --with-default-trust-store-dir=/app/ccadb/current/files
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 gnutls $prefix$ver
    make install
    cp LICENSE /app/gnutls/$prefix$ver
    set_current_app_clean_strip_cd2 gnutls $prefix$ver 1
    create_dev_package2 gnutls $prefix$ver include lib/pkgconfig share/man/man3 share/info share/doc
    ln -s /app/gnutls/$prefix$ver/LICENSE /app/gnutls-dev/$prefix$ver/LICENSE
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "unbound" ]; then
  ver="1.26.2";
  if should_make unbound $ver; then
    download_unpack_source https://github.com/NLnetLabs/unbound/archive/refs/tags/release-$ver.tar.gz unbound unbound-release-$ver 1
    ./configure --prefix=/app/unbound/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 unbound $prefix$ver
    make install
    set_current_app_clean_strip_cd2 unbound $prefix$ver 1
    create_dev_package2 unbound $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "nettle" ]; then
#  ver="4.0";
  ver="3.10.2";
  if should_make nettle $ver; then
    download_unpack_source https://ftp.gnu.org/gnu/nettle/nettle-$ver.tar.gz nettle nettle-$ver 1
    ./configure --prefix=/app/nettle/$prefix$ver --libdir=/app/nettle/$prefix$ver/lib --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 nettle $prefix$ver
    make install
    set_current_app_clean_strip_cd2 nettle $prefix$ver 1
    create_dev_package2 nettle $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "p11-kit" ]; then
#castxml
#sudo ln -s /usr/bin/python3 /usr/bin/python
  ver="0.26.5";
  if should_make p11-kit $ver; then
    download_unpack_source https://github.com/p11-glue/p11-kit/archive/refs/tags/$ver.tar.gz p11-kit p11-kit-$ver 1
    ./autogen.sh --with-trust-paths=/app/ccadb/current/all/ca-certificates.crt --disable-rpath --without-systemd --enable-debug=no \
          --exec-prefix=/app/p11-kit/$prefix$ver --prefix=/app/p11-kit/$prefix$ver
    cd subprojects
    for DIRNAME in pkcs11-json; do
        if [ ! -f "$DIRNAME/meson.build" ]; then      rm -r $DIRNAME; fi
    done
    git clone https://github.com/p11-glue/pkcs11-json.git
    cd ..
    meson setup -Dprefix=/app/p11-kit/$prefix$ver -Dsystemd=disabled  --buildtype release _build \
      -Dbashcompdir=/app/p11-kit/$prefix$ver/completion -Dlibdir=lib
    meson compile -C _build
    create_app_in_tmp_and_link_it2 p11-kit $prefix$ver
    meson install -C _build
    rm -r /app/p11-kit/$prefix$ver/share/p11-kit/modules
    set_current_app_clean_strip_cd2 p11-kit $prefix$ver 1
    create_dev_package2 p11-kit $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libmnl" ]; then
  ver="1.0.5";
  if should_make libmnl $ver; then
    download_unpack_source https://netfilter.org/projects/libmnl/files/libmnl-$ver.tar.bz2 libmnl libmnl-$ver 1
    ./configure --prefix=/app/libmnl/$prefix$ver
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 libmnl $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libmnl $prefix$ver 1
    create_dev_package2 libmnl $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libnftnl" ]; then
  ver="1.3.2";
  if should_make libnftnl $ver; then
    download_unpack_source https://netfilter.org/projects/libnftnl/files/libnftnl-$ver.tar.xz libnftnl libnftnl-$ver 1
    ./configure --prefix=/app/libnftnl/$prefix$ver
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 libnftnl $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libnftnl $prefix$ver 1
    create_dev_package2 libnftnl $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "nftables" ]; then
  ver="1.1.6";
  if should_make nftables $ver; then
    install_host_deps "libgmp3-dev libmnl-dev libedit-dev"
    #Trixy has got older version of libnftnl-dev
    if [ ! -f "download/libnftnl11_1.3.1-1_amd64.deb" ]; then
      wget -O download/libnftnl11_1.3.1-1_amd64.deb http://mirrors.kernel.org/ubuntu/pool/main/libn/libnftnl/libnftnl11_1.3.1-1_amd64.deb
      sudo apt-get install download/libnftnl11_1.3.1-1_amd64.deb
    fi
    download_unpack_source https://netfilter.org/projects/nftables/files/nftables-$ver.tar.xz nftables nftables-$ver 1
    ./configure --prefix=/app/nftables/$prefix$ver
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 nftables $prefix$ver
    make install
    set_current_app_clean_strip_cd2 nftables $prefix$ver 1
    create_dev_package2 nftables $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "openssl" ]; then
#3.5.9 LTS
  for ver in 3.5.9; do 
    if should_make openssl $ver; then
      download_unpack_source https://github.com/openssl/openssl/releases/download/openssl-$ver/openssl-$ver.tar.gz openssl openssl-$ver 1
      ./Configure --prefix=/app/openssl/$prefix$ver zlib-dynamic  #--openssldir=/app/ccadb/current
      sed -i 's/MANSUFFIX=ossl/MANSUFFIX=/g' Makefile
      make all -j$cpu_num
      create_app_in_tmp_and_link_it2 openssl $prefix$ver
      make install
      mv /app/openssl/$prefix$ver/lib64 /app/openssl/$prefix$ver/lib
      set_current_app_clean_strip_cd2 openssl $prefix$ver 1
      rm /app/openssl/$prefix$ver/lib/*.a
      create_dev_package2 openssl $prefix$ver include lib/pkgconfig lib/cmake share/man/man3 share/doc/openssl/html/man3
      mkdir "/tmp/doit"
    fi
  done
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "wget2" ]; then
  ver="2.2.1";
  if should_make wget2 $ver; then
    install_host_deps "lzip"
    download_unpack_source https://ftp.gnu.org/gnu/wget/wget2-$ver.tar.lz wget2 wget2-$ver 1
    ./configure --prefix=/app/wget2/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 wget2 $prefix$ver
    make install
    rm /app/$packagename/$prefix$ver/bin/wget2_noinstall
    cp $curdir/in/$package/wget /app/$packagename/$prefix$ver
    sed -i "s|\${prefix}/include|/app/wget2-dev/$prefix$ver/include|" /app/wget2/$prefix$ver/lib/pkgconfig/libwget.pc
    set_current_app_clean_strip_cd2 wget2 $prefix$ver 1
    create_dev_package2 wget2 $prefix$ver include lib/pkgconfig
    mv /app/wget2/$prefix$ver/lib/*.la /app/wget2-dev/$prefix$ver/lib
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libidn2" ]; then
#gengetopt
#gtk-doc*
#  ver="2.3.8"; #compilation error?
  ver="2.3.7";
  if should_make libidn2 $ver; then
    download_unpack_source https://ftp.gnu.org/gnu/libidn/libidn2-$ver.tar.gz libidn2 libidn2-$ver 1
    ./configure --prefix=/app/libidn2/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libidn2 $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libidn2 $prefix$ver 1
    create_dev_package2 libidn2 $prefix$ver include lib/pkgconfig share/gtk-doc share/info share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "nghttp2" ]; then
  ver="1.70.0";
  if should_make nghttp2 $ver; then
    download_unpack_source https://github.com/nghttp2/nghttp2/releases/download/v1.70.0/nghttp2-1.70.0.tar.xz nghttp2 nghttp2-$ver 1
    ./configure --prefix=/app/nghttp2/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 nghttp2 $prefix$ver
    make install
    rm -r /app/nghttp2/$prefix$ver/bin
    set_current_app_clean_strip_cd2 nghttp2 $prefix$ver 1
    create_dev_package2 nghttp2 $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs2" ] || [ "$package" == "ccadb" ]; then
  ver="${prefix:0:6}";
  if should_make ccadb $ver; then
    download_unpack_source https://ccadb.my.salesforce-sites.com/mozilla/IncludedRootsPEMTxt?TrustBitsInclude=Websites ccadb_$ver . 1
    create_app ccadb $prefix$ver
    rm *.pem
    listnr=1
    while read -r line; do
      case $line in 
      *BEGIN*) listnr=$(($listnr+1)) ;;
      esac
      echo $line >> ${listnr}.pem
    done < "ccadb"
    c_rehash .
    mkdir $output/app/ccadb/$prefix$ver/files
    cp *.0 $output/app/ccadb/$prefix$ver/files
#    mkdir $output/app/ccadb/$prefix$ver/all
#    cp ccadb $output/app/ccadb/$prefix$ver/all/ca-certificates.crt
    set_current_app_clean_strip_cd ccadb $prefix$ver 0
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libtiff" ]; then
  ver="4.7.2";
  if should_make libtiff $ver; then
    download_unpack_source http://download.osgeo.org/libtiff/tiff-$ver.tar.xz tiff tiff-$ver 1
    ./configure --prefix=/app/libtiff/$prefix$ver --disable-jbig --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libtiff $prefix$ver
    make install
    mv /app/libtiff/$prefix$ver/share/doc/tiff-$ver/LICENSE.md /app/libtiff/$prefix$ver
    rm /app/libtiff/$prefix$ver/share/doc/tiff-$ver/RELEASE-DATE
    rm /app/libtiff/$prefix$ver/share/doc/tiff-$ver/VERSION
    set_current_app_clean_strip_cd2 libtiff $prefix$ver 1
    create_dev_package2 libtiff $prefix$ver include lib/pkgconfig share/man/man3 share/doc/tiff-$ver/manual
    ln -s /app/libtiff/$prefix$ver/LICENSE.md /app/libtiff-dev/$prefix$ver/LICENSE.md
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libjxl" ]; then
  ver="0.12.0";
  ver="0.11.0";
  if should_make libjxl $ver; then
    download_unpack_source https://github.com/libjxl/libjxl/archive/refs/tags/v$ver.tar.gz libjxl libjxl-$ver 1
    sed -i "s/download_github third/#download_github third/" ./deps.sh
    sed -i "s/#download_github third_party\/skcms/download_github third_party\/skcms/" ./deps.sh
    sed -i "s/#download_github third_party\/sjpeg/download_github third_party\/sjpeg/" ./deps.sh
    ./deps.sh
    mkdir build
    cmake -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF -DCMAKE_INSTALL_PREFIX=/app/libjxl/$prefix$ver -B build
    cmake --build build -- -j$cpu_num
    create_app_in_tmp_and_link_it2 libjxl $prefix$ver
    cmake --install build
    rm /app/libjxl/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 libjxl $prefix$ver 1
    create_dev_package2 libjxl $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libheif" ]; then
  ver="1.23.7";
  if should_make libheif $ver; then
    download_unpack_source https://github.com/strukturag/libheif/archive/refs/tags/v$ver.tar.gz libheif libheif-$ver 1
    mkdir build
    cmake -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF -DCMAKE_INSTALL_PREFIX=/app/libheif/$prefix$ver -B build
    cmake --build build -- -j$cpu_num
    create_app_in_tmp_and_link_it2 libheif $prefix$ver
    cmake --install build
    rm -r /app/libheif/$prefix$ver/lib/libheif
    set_current_app_clean_strip_cd2 libheif $prefix$ver 1
    create_dev_package2 libheif $prefix$ver include lib/pkgconfig lib/cmake
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libwebp" ]; then
  ver="1.3.2";
  if should_make libwebp $ver; then
    download_unpack_source https://storage.googleapis.com/downloads.webmproject.org/releases/webp/libwebp-$ver.tar.gz libwebp libwebp-$ver 1
    ./configure --prefix=/app/libwebp/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libwebp $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libwebp $prefix$ver 1
    create_dev_package2 libwebp $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "openjpeg" ]; then
  ver="2.5.4";
  if should_make openjpeg $ver; then
    download_unpack_source https://github.com/uclouvain/openjpeg/archive/refs/tags/v$ver.tar.gz openjpeg openjpeg-$ver 1
    mkdir build
    cmake -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF -DBUILD_STATIC_LIBS=OFF -DCMAKE_INSTALL_PREFIX=/app/openjpeg/$prefix$ver -B build
    cmake --build build -- -j$cpu_num
    create_app_in_tmp_and_link_it2 openjpeg $prefix$ver
    cmake --install build
    set_current_app_clean_strip_cd2 openjpeg $prefix$ver 1
    create_dev_package2 openjpeg $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libzip" ]; then
  ver="1.12.1";
  if should_make libzip $ver; then
    download_unpack_source https://github.com/nih-at/libzip/archive/refs/tags/v$ver.tar.gz libzip libzip-$ver 1
    mkdir build
    cmake -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF -DCMAKE_INSTALL_PREFIX=/app/libzip/$prefix$ver -B build
    cmake --build build -- -j$cpu_num
    create_app_in_tmp_and_link_it2 libzip $prefix$ver
    cmake --install build
    set_current_app_clean_strip_cd2 libzip $prefix$ver 1
    create_dev_package2 libzip $prefix$ver include lib/pkgconfig lib/cmake share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "lerc" ]; then
  ver="4.3.0";
  if should_make lerc $ver; then
    download_unpack_source https://github.com/Esri/lerc/archive/refs/tags/v$ver.tar.gz lerc lerc-$ver 1
    mkdir build
    cmake -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF -DCMAKE_INSTALL_PREFIX=/app/lerc/$prefix$ver -B build
    cmake --build build -- -j$cpu_num
    create_app_in_tmp_and_link_it2 lerc $prefix$ver
    cmake --install build
    set_current_app_clean_strip_cd2 lerc $prefix$ver 1
    create_dev_package2 lerc $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "dhcpcd" ]; then
  ver="10.5.3";
  if should_make dhcpcd $ver; then
    download_unpack_source https://github.com/NetworkConfiguration/dhcpcd/archive/refs/tags/v10.5.3.tar.gz dhcpcd dhcpcd-$ver 1
    ./configure --prefix=/app/dhcpcd/$prefix$ver --disable-static --dbdir=/app/dhcpcd/$prefix$ver/db
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 dhcpcd $prefix$ver
    make install
    set_current_app_clean_strip_cd2 dhcpcd $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libndp" ]; then
  ver="1.9";
  if should_make libndp $ver; then
    download_unpack_source https://github.com/jpirko/libndp/archive/refs/tags/v1.9.tar.gz libndp libndp-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/libndp/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libndp $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libndp $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "newt" ]; then
  ver="0.52.25";
  if should_make newt $ver; then
    download_unpack_source https://gitlab.com/newt-ui/newt/-/archive/0.52.25/newt-0.52.25.tar.bz2 newt newt-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/newt/$prefix$ver --exec-prefix=/app/newt/$prefix$ver --without-python
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 newt $prefix$ver
    make install
    rm /app/newt/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 newt $prefix$ver 1
  fi
fi
if [ "$package" == "fs2" ] || [ "$package" == "eudev" ]; then
  ver="3.2.15";
  ver="3.3.2";
  if should_make eudev $ver; then
    download_unpack_source https://github.com/eudev-project/eudev/archive/refs/tags/v$ver.tar.gz eudev eudev-$ver 1
    install_host_deps "gperf"
    ./autogen.sh
    ./configure --prefix=/app/eudev/$prefix$ver --enable-manpages --disable-static \
       --with-bashcompletiondir=/app/eudev/$prefix$ver/completion/bash  --with-zshcompletiondir=/app/eudev/$prefix$ver/completion/zsh
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 eudev $prefix$ver
    make install
    mv /app/eudev/$prefix$ver/lib/udev/rules.d /app/eudev/$prefix$ver/lib/udev/rules.d.orig
    mkdir /app/eudev/$prefix$ver/service
    cp $curdir/in/eudev/service/* /app/eudev/$prefix$ver/service
    set_current_app_clean_strip_cd2 eudev $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "networkmanager" ]; then
  ver="1.58.1";
  if should_make networkmanager $ver; then
    download_unpack_source https://gitlab.freedesktop.org/NetworkManager/NetworkManager/-/archive/1.58.1/NetworkManager-1.58.1.tar.bz2 networkmanager NetworkManager-$ver 1
#\-Dnmtui=false \
    PKG_CONFIG_PATH=/app/gobject-retrospection/current/lib/pkgconfig:/app/libndp/current/lib/pkgconfig:/app/newt/current/lib/pkgconfig \
      meson setup -Dprefix=/app/networkmanager/$prefix$ver  --buildtype release _build \
        -Dsystemdsystemunitdir="no" -Dsystemdsystemgeneratordir="no" -Dclat=false -Dlibaudit=no -Dpolkit=false \
        -Dcrypto=gnutls -Dppp=false -Dmodem_manager=false -Dovs=false -Dnm_cloud_setup=false -Dnbft=false \
        -Dsystemd_journal=false -Dsession_tracking=no -Dsuspend_resume=auto -Ddhcpcd=false -Dlibdir=lib \
        -Dsystem_ca_path=/app/ccadb/current/files -Dudev_dir=/app/networkmanager/$prefix$ver/udev -Dselinux=false -Dreadline=libreadline \
        -Druntime_dir=/run -Dmodprobe=/app/kmod/current/sbin/modprobe -Dfirewalld_zone=false -Dconfig_logging_backend_default=syslog
#-Ddbus_conf_dir=/app/networkmanager/$prefix$ver/dbus
    meson compile -C _build
    create_app_in_tmp_and_link_it2 networkmanager $prefix$ver
    meson install -C _build
    remove_duplicates_cd /app/networkmanager/$prefix$ver/share/man/man1
    remove_duplicates_cd /app/networkmanager/$prefix$ver/share/man/man5
    mv /app/networkmanager/$prefix$ver/etc /app/networkmanager/$prefix$ver/etc.orig
    mkdir /app/networkmanager/$prefix$ver/etc
    ln -s /etc/network/networkmanager /app/networkmanager/$prefix$ver/etc/NetworkManager
    mkdir /app/networkmanager/$prefix$ver/service
    rsync -a $curdir/in/networkmanager/service /app/networkmanager/$prefix$ver
    #fixme: root group/user to lib/NetworkManager/1.58.1/* and /etc/network/NetworkManager/system-connections/*
    set_current_app_clean_strip_cd2 networkmanager $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "jbigkit" ]; then
  ver="2.2";
  if should_make jbigkit $ver; then
    download_unpack_source https://www.cl.cam.ac.uk/~mgk25/jbigkit/download/jbigkit-2.2.tar.gz jbigkit jbigkit-$ver 1
#    mkdir build
#    cmake -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF -DCMAKE_INSTALL_PREFIX=/app/lerc/current \
#      -B build
#    cmake --build build -- -j$cpu_num
#    create_app_in_tmp_and_link_it lerc $prefix$ver
#    cmake --install build
#    set_current_app_clean_strip_cd lerc $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libdeflate" ]; then
  ver="1.26";
  if should_make libdeflate $ver; then
    download_unpack_source https://github.com/ebiggers/libdeflate/archive/refs/tags/v$ver.tar.gz libdeflate libdeflate-$ver 1
    mkdir build
    cmake -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF -DCMAKE_INSTALL_PREFIX=/app/libdeflate/$prefix$ver -B build
    cmake --build build -- -j$cpu_num
    create_app_in_tmp_and_link_it2 libdeflate $prefix$ver
    cmake --install build
    rm /app/libdeflate/$prefix$ver/lib/*.a
    remove_duplicates_cd /app/libdeflate/$prefix$ver/bin
    set_current_app_clean_strip_cd2 libdeflate $prefix$ver 1
    create_dev_package2 libdeflate $prefix$ver include lib/pkgconfig lib/cmake
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "highway" ]; then
  ver="1.3.0";
  if should_make highway $ver; then
    download_unpack_source https://github.com/google/highway/archive/$ver/highway-$ver.tar.gz highway highway-$ver 1
    mkdir build
    cmake -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF -DCMAKE_INSTALL_PREFIX=/app/highway/$prefix$ver \
      -DBUILD_SHARED_LIBS=ON -B build
    cmake --build build -- -j$cpu_num
    create_app_in_tmp_and_link_it2 highway $prefix$ver
    cmake --install build
    set_current_app_clean_strip_cd2 highway $prefix$ver 1
    create_dev_package2 highway $prefix$ver include lib/pkgconfig lib/cmake
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "imagemagick" ]; then
  ver="7.1.2-35";
  if should_make imagemagick $ver; then
    download_unpack_source https://github.com/ImageMagick/ImageMagick/archive/refs/tags/$ver.tar.gz imagemagick ImageMagick-$ver 1
    ./configure --prefix=/app/imagemagick/$prefix$ver --with-x --without-gdi32  --without-rsvg --without-jbig --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 imagemagick $prefix$ver
    make install
    set_current_app_clean_strip_cd2 imagemagick $prefix$ver 1
    mv /app/imagemagick/$prefix$ver/share/doc/ImageMagick-7/LICENSE /app/imagemagick/$prefix$ver
    create_dev_package2 imagemagick $prefix$ver include lib/pkgconfig share/doc
    ln -s /app/imagemagick/$prefix$ver/LICENSE /app/imagemagick-dev/$prefix$ver/LICENSE
  fi
fi
#---------------------------------- mesa ------------------------------------------------
if [ "$package" == "fs2" ] || [ "$package" == "fsmin2" ] || [ "$package" == "llvm" ]; then
  ver="19.1.7";   #we use this version because of dep from mesa. Maybe should be more investigated, if 23.* could be used
#  ver="23.1.4";
  if should_make llvm $ver; then
    download_unpack_source https://github.com/llvm/llvm-project/archive/refs/tags/llvmorg-$ver.tar.gz llvm llvm-project-llvmorg-$ver 1
    cmake -S llvm -B _build -G Ninja \
       -DCMAKE_SKIP_INSTALL_RPATH=ON \
       -DLLVM_ENABLE_RTTI=ON \
       -DCLANG_DEFAULT_PIE_ON_LINUX=ON \
       -DLLVM_ENABLE_FFI=ON \
       -DCMAKE_BUILD_TYPE=MinSizeRel -DLLVM_TARGETS_TO_BUILD="X86;AMDGPU" \
       -DCMAKE_INSTALL_PREFIX=/app/llvm/$prefix$ver \
       -DLLVM_BUILD_LLVM_DYLIB=ON -DLLVM_LINK_LLVM_DYLIB=ON \
       -DLLVM_ENABLE_PROJECTS=clang -DLLVM_ENABLE_RUNTIMES=compiler-rt
    create_app_in_tmp_and_link_it2 llvm $prefix$ver
    ninja -C _build install
    rm /app/llvm/$prefix$ver/lib/*.a
    remove_duplicates_cd /app/llvm/$prefix$ver/libexec
    set_current_app_clean_strip_cd2 llvm $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "cbindgen" ]; then
  ver="0.29.4";
  if should_make cbindgen $ver; then
    download_unpack_source https://github.com/mozilla/cbindgen/archive/refs/tags/0.29.4.tar.gz cbindgen cbindgen-$ver 1
    cargo build --release
    create_app_in_tmp_and_link_it cbindgen $prefix$ver
    mkdir /app/cbindgen/current/bin
    install -Dm755 target/release/cbindgen /app/cbindgen/current/bin/
    set_current_app_clean_strip_cd cbindgen $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "mesa" ]; then
  # path needs to be setup to current - contains links in so files
#CURRENT
  #ver="25.3.6";
  ver="26.1.8"; #OK with GL and egl-native-platform=drm
  # ver="26.2.4";  # not possible because of -Degl-native-platform=drm
  ver="26.3.0-rc3"; # ok with removed egl-native-platform=drm, but links to llvm 19 ?
  ver="26.3.0"; # ok with removed egl-native-platform=drm, but links to llvm 19 ?
  if should_make mesa $ver; then
    # sudo apt-get build-dep mesa
    # python3-pycparser
    #   -Dplatforms="x11,wayland" seems to make problems - x11 icewm is very unstable
    download_unpack_source https://archive.mesa3d.org/mesa-$ver.tar.xz mesa mesa-$ver 1
    PATH=/app/llvm/current/bin:/app/cbindgen/current/bin:$PATH \
    PKG_CONFIG_PATH=/app/libdrm/current/lib/pkgconfig:/app/lua/current/lib/pkgconfig:/app/wayland-protocols/current/share/pkgconfig \
      meson setup -Dprefix=/app/mesa/current _build \
       -Dbuildtype=minsize -Ddebug=false -Dstrip=true -Dlibdir=lib -Dvideo-codecs=all -Dlibunwind=disabled \
       -Dgles1=enabled -Dgles2=enabled -Dglvnd=enabled \
       -Dplatforms="x11" \
       -Dgallium-drivers="lima,llvmpipe,softpipe,svga" \
       -Dgallium-d3d12-graphics=disabled -Dgallium-d3d12-video=disabled \
       -Dvulkan-drivers="swrast,virtio" \
       -Dvulkan-layers="device-select,overlay" \
       -Dglx=dri -Degl-native-platform=x11
#       -Dvulkan-drivers="amd,broadcom,freedreno,intel,intel_hasvk,panfrost,swrast,virtio,imagination,nouveau,asahi,gfxstream,kosmickrisp" \
#       -Dvulkan-layers="device-select,intel-nullhw,overlay" \
#       -Dgallium-drivers="asahi,crocus,ethosu,etnaviv,freedreno,i915,iris,lima,llvmpipe,nouveau,panfrost,r300,r600,radeonsi,rocket,softpipe,svga,tegra,v3d,vc4,virgl,zink" \
#-Degl-native-platform=drm
    meson compile -C _build
    create_app_in_tmp_and_link_it2 mesa $prefix$ver
    #two lines added specially to handle install to current
    rm /app/mesa/current
    ln -s /app/mesa/$prefix$ver /app/mesa/current
    meson install -C _build
    cd /app/mesa/$prefix$ver/share
    mv vulkan vulkan.orig
    ln -s /etc/vulkan vulkan
    sed -i "s/libEGL_mesa.so.0/\/app\/mesa\/current\/lib\/libEGL_mesa.so.0/" /app/mesa/$prefix$ver/share/glvnd/egl_vendor.d/50_mesa.json
    sed -i "s/$prefix$ver/current/" /app/mesa/$prefix$ver/share/vulkan.orig/icd.d/lvp_icd.x86_64.json
    sed -i "s/$prefix$ver/current/" /app/mesa/$prefix$ver/share/vulkan.orig/icd.d/virtio_icd.x86_64.json
    cd /app/mesa/$prefix$ver/lib
    ln -s libGLX_mesa.so.0.0.0 libGLX_indirect.so.0
    set_current_app_clean_strip_cd2 mesa $prefix$ver 1
    create_dev_package2 mesa $prefix$ver include lib/pkgconfig
  fi
fi
#----------------------------------- vulkan ---------------------------------------------
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libdisplay-info" ]; then
#  ver="0.4.0";
  ver="0.2.0";
  if should_make libdisplay-info $ver; then
    download_unpack_source https://gitlab.freedesktop.org/emersion/libdisplay-info/-/releases/$ver/downloads/libdisplay-info-$ver.tar.xz \
          libdisplay-info libdisplay-info-$ver 1
    meson setup -Dprefix=/app/libdisplay-info/$prefix$ver --libdir=lib _build
    meson compile -C _build
    create_app_in_tmp_and_link_it2 libdisplay-info $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd2 libdisplay-info $prefix$ver 1
    create_dev_package2 libdisplay-info $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "swiftshader" ]; then
  ver="1";
  if should_make swiftshader $ver; then
    download_unpack_source https://github.com/google/swiftshader/archive/refs/heads/master.zip swiftshader swiftshader-master 1
    cd third_party
    git clone https://github.com/google/googletest.git
    git clone https://github.com/KhronosGroup/glslang.git
    cd ..
#          -DSWIFTSHADER_BUILD_WSI_DIRECTFB=true \
    cmake -S . -DCMAKE_INSTALL_PREFIX=/app/swiftshader/current -DSWIFTSHADER_BUILD_WSI_WAYLAND=false \
     -DSWIFTSHADER_BUILD_WSI_D2D=true  -B build
    cmake --build build
    create_app_in_tmp_and_link_it swiftshader $prefix$ver
#    cmake --install build #installs everything excluding important files
    mkdir /app/swiftshader/current/lib
    cp build/Linux/libvk_swiftshader.so /app/swiftshader/current/lib
    cp build/Linux/vk_swiftshader_icd.json /app/swiftshader/current/lib
    cd /app/swiftshader/current/lib
    ln -s libvk_swiftshader.so libvulkan.so.1
    set_current_app_clean_strip_cd swiftshader $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "vulkan-loader" ]; then
  ver="1.4.309";
 # ver="1.4.364";
# need to remove vulkan-headers from host system? inteferfering with compilation?
  if should_make vulkan-loader $ver; then
    download_unpack_source https://github.com/KhronosGroup/Vulkan-Loader/archive/refs/tags/v$ver.tar.gz vulkan-loader Vulkan-Loader-$ver 1
    mkdir build
    cd build
    cmake -D CMAKE_BUILD_TYPE=Release \
      -D VULKAN_HEADERS_INSTALL_DIR=/app/vulkan-loader/current \
      -D CMAKE_INSTALL_PREFIX=/app/vulkan-loader/current \
      -D CMAKE_SKIP_INSTALL_RPATH=ON \
      -D BUILD_WSI_WAYLAND_SUPPORT=OFF \
      -D UPDATE_DEPS=ON ..
    make -j$cpu_num
    create_app_in_tmp_and_link_it vulkan-loader $prefix$ver
    make install
    set_current_app_clean_strip_cd vulkan-loader $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "vulkan-tools" ]; then
  ver="1.4.309";
 # ver="1.4.364";
  if should_make vulkan-tools $ver; then
    download_unpack_source https://github.com/KhronosGroup/Vulkan-Tools/archive/refs/tags/v$ver.tar.gz vulkan-tools Vulkan-Tools-$ver 1
    mkdir build
    cd build
    cmake -D CMAKE_BUILD_TYPE=Release \
      -D CMAKE_PREFIX_PATH=/app/volk-dev/current \
      -D CMAKE_INSTALL_PREFIX=/app/vulkan-tools/current \
      -D CMAKE_SKIP_INSTALL_RPATH=ON ..
    make -j$cpu_num
    create_app_in_tmp_and_link_it vulkan-tools $prefix$ver
    make install
    set_current_app_clean_strip_cd vulkan-tools $prefix$ver 1
  fi
fi
#----------------------------------- x11 ------------------------------------------------
if [ "$package" == "fs" ] || [ "$package" == "fontconfig" ]; then
#CURRENT
#  ver="2.18.3";
  ver="2.17.1";
  if should_make fontconfig $ver; then
    download_unpack_source https://gitlab.freedesktop.org/fontconfig/fontconfig/-/archive/$ver/fontconfig-$ver.tar.bz2 fontconfig fontconfig-$ver 1
    meson setup -Dprefix=/app/fontconfig/current --buildtype release -Dlibdir=lib -Ddoc=disabled _build -Dcache-dir= -Dcache-build=disabled
    meson compile -C _build
    create_app_in_tmp_and_link_it fontconfig $prefix$ver
    meson install -C _build
    cp COPYING /app/fontconfig/current
    cd /app/fontconfig/current/etc/fonts
    mv fonts.conf fonts.conf.default
    ln -s /etc/x11/fonts.conf fonts.conf
    set_current_app_clean_strip_cd fontconfig $prefix$ver 1
#    create_dev_package2 fontconfig $prefix$ver include lib/pkgconfig
#    ln -s /app/fontconfig/$prefix$ver/COPYING /app/fontconfig-dev/$prefix$ver/COPYING
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libglvnd" ]; then
#CURRENT
# we have links in so files
  ver="1.7.0";
  if should_make libglvnd $ver; then
    download_unpack_source https://gitlab.freedesktop.org/glvnd/libglvnd/-/archive/v$ver/libglvnd-v$ver.tar.gz libglvnd libglvnd-v$ver 1
    meson setup -Dprefix=/app/libglvnd/current -Dlibdir=lib _build
    meson compile -C _build
    create_app_in_tmp_and_link_it libglvnd $prefix$ver
    meson install -C _build
    cp README.md /app/libglvnd/current
    cd /app/libglvnd/current
    mkdir etc
    cd etc
    ln -s /app/mesa/current/share/glvnd glvnd
    cd /app/libglvnd/current
    mkdir share
    cd share
    ln -s /app/mesa/current/share/glvnd glvnd
    set_current_app_clean_strip_cd libglvnd $prefix$ver 1
#    create_dev_package2 libglvnd $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "pixman" ]; then
  ver="0.46.4";
  if should_make pixman $ver; then
    download_unpack_source https://gitlab.freedesktop.org/pixman/pixman/-/archive/pixman-$ver/pixman-pixman-$ver.tar.bz2?ref_type=tags \
      pixman pixman-pixman-$ver 1
    meson setup -Dprefix=/app/pixman/$prefix$ver --buildtype release -Dlibdir=lib _build
    meson compile -C _build
    create_app_in_tmp_and_link_it2 pixman $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd2 pixman $prefix$ver 1
    create_dev_package2 pixman $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libnice" ]; then
  ver="0.1.24";
  if should_make libnice $ver; then
    download_unpack_source https://gitlab.freedesktop.org/libnice/libnice/-/archive/0.1.24/libnice-0.1.24.tar.bz2?ref_type=tags libnice libnice-$ver 1
    meson setup -Dprefix=/app/libnice/current --buildtype release -Dlibdir=lib _build
    meson compile -C _build
    create_app_in_tmp_and_link_it libnice $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd libnice $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libfontenc" ]; then
  ver="1.1.9";
  if should_make libfontenc $ver; then
    download_unpack_source https://gitlab.freedesktop.org/xorg/lib/libfontenc/-/archive/libfontenc-$ver/libfontenc-libfontenc-$ver.tar.bz2?ref_type=tags \
       libfontenc libfontenc-libfontenc-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/libfontenc/$prefix$ver --disable-static
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 libfontenc $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libfontenc $prefix$ver 1
    create_dev_package2 libfontenc $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libxinerama" ]; then
  ver="1.1.6";
  if should_make libxinerama $ver; then
    download_unpack_source https://gitlab.freedesktop.org/xorg/lib/libxinerama/-/archive/libXinerama-$ver/libxinerama-libXinerama-$ver.tar.bz2?ref_type=tags \
      libXinerama libxinerama-libXinerama-$ver 1
    meson setup -Dprefix=/app/libxinerama/$prefix$ver --buildtype release -Dlibdir=lib _build
    meson compile -C _build
    create_app_in_tmp_and_link_it2 libxinerama $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd2 libxinerama $prefix$ver 1
    create_dev_package2 libxinerama $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libxrender" ]; then
  ver="0.9.13";
  if should_make libxrender $ver; then
    download_unpack_source https://gitlab.freedesktop.org/xorg/lib/libxrender/-/archive/libXrender-$ver/libxrender-libXrender-$ver.tar.bz2?ref_type=tags \
       libXrender libxrender-libXrender-$ver 1
    meson setup -Dprefix=/app/libxrender/$prefix$ver --buildtype release -Dlibdir=lib _build
    meson compile -C _build
    create_app_in_tmp_and_link_it2 libxrender $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd2 libxrender $prefix$ver 1
    create_dev_package2 libxrender $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libxaw" ]; then
  ver="1.0.16";
  if should_make libxaw $ver; then
    download_unpack_source https://gitlab.freedesktop.org/xorg/lib/libxaw/-/archive/libXaw-$ver/libxaw-libXaw-$ver.tar.bz2?ref_type=tags \
        libxaw libxaw-libXaw-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/libxaw/$prefix$ver --disable-static
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 libxaw $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libxaw $prefix$ver 1
    create_dev_package2 libxaw $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libxt" ]; then
  ver="1.3.1";
  if should_make libxt $ver; then
    download_unpack_source https://gitlab.freedesktop.org/xorg/lib/libxt/-/archive/libXt-$ver/libxt-libXt-$ver.tar.bz2?ref_type=tags \
      libxt libxt-libXt-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/libxt/$prefix$ver --disable-static
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 libxt $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libxt $prefix$ver 1
    create_dev_package2 libxt $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libxext" ]; then
  ver="1.3.7";
  if should_make libxext $ver; then
    download_unpack_source https://gitlab.freedesktop.org/xorg/lib/libxext/-/archive/libXext-$ver/libxext-libXext-$ver.tar.bz2?ref_type=tags \
        libxext libxext-libXext-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/libxext/$prefix$ver --disable-static
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 libxext $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libxext $prefix$ver 1
    create_dev_package2 libxext $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libxmu" ]; then
  ver="1.3.1";
  if should_make libxmu $ver; then
    download_unpack_source https://gitlab.freedesktop.org/xorg/lib/libxmu/-/archive/libXmu-$ver/libxmu-libXmu-$ver.tar.bz2?ref_type=tags \
      libxmu libxmu-libXmu-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/libxmu/$prefix$ver --disable-static
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 libxmu $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libxmu $prefix$ver 1
    create_dev_package2 libxmu $prefix$ver include lib/pkgconfig lib/cmake share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libxft" ]; then
  ver="2.3.9";
  if should_make libxft $ver; then
    download_unpack_source https://gitlab.freedesktop.org/xorg/lib/libxft/-/archive/libXft-$ver/libxft-libXft-$ver.tar.bz2?ref_type=tags \
       libxft libxft-libXft-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/libxft/$prefix$ver --disable-static
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 libxft  $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libxft $prefix$ver 1 "**Updates-last**\nlibXft-#libXft-${ver}#https://gitlab.freedesktop.org/xorg/lib/libxft/-/tags\n"
    create_dev_package2 libxft $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libxfont2" ]; then
  ver="2.0.9";
  if should_make libxfont2 $ver; then
    download_unpack_source https://gitlab.freedesktop.org/xorg/lib/libxfont/-/archive/libXfont2-$ver/libxfont-libXfont2-$ver.tar.bz2?ref_type=tags \
       libxfont libxfont-libXfont2-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/libxfont2/$prefix$ver --disable-static
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 libxfont2 $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libxfont2 $prefix$ver 1
    create_dev_package2 libxfont2 $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libxcvt" ]; then
  ver="0.1.3";
  if should_make libxcvt $ver; then
    download_unpack_source https://gitlab.freedesktop.org/xorg/lib/libxcvt/-/archive/libxcvt-$ver/libxcvt-libxcvt-$ver.tar.bz2?ref_type=tags \
        libxcvt libxcvt-libxcvt-$ver 1
    meson setup -Dprefix=/app/libxcvt/$prefix$ver --buildtype release -Dlibdir=lib _build
    meson compile -C _build
    create_app_in_tmp_and_link_it2 libxcvt $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd2 libxcvt $prefix$ver 1
    create_dev_package2 libxcvt $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libxkbfile" ]; then
  ver="1.2.0";
  if should_make libxkbfile $ver; then
    download_unpack_source https://gitlab.freedesktop.org/xorg/lib/libxkbfile/-/archive/libxkbfile-$ver/libxkbfile-libxkbfile-$ver.tar.bz2?ref_type=tags \
      libxkbfile libxkbfile-libxkbfile-$ver 1
    meson setup -Dprefix=/app/libxkbfile/$prefix$ver --buildtype release -Dlibdir=lib  _build
    meson compile -C _build
    create_app_in_tmp_and_link_it2 libxkbfile $prefix$ver
    meson install -C _build
    cp COPYING /app/libxkbfile/$prefix$ver
    set_current_app_clean_strip_cd2 libxkbfile $prefix$ver 1
    create_dev_package2 libxkbfile $prefix$ver include lib/pkgconfig
    ln -s /app/libxkbfile/$prefix$ver/COPYING /app/libxkbfile-dev/$prefix$ver/COPYING
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "xinit" ]; then
  ver="1.4.4";
  if should_make xinit $ver; then
    download_unpack_source https://gitlab.freedesktop.org/xorg/app/xinit/-/archive/xinit-1.4.4/xinit-xinit-1.4.4.tar.bz2?ref_type=tags xinit xinit-xinit-$ver 1
    ./autogen.sh
    # we setup PATH to find mcookie
    PATH=/app/util-linux/current/bin:$PATH \
      ./configure --prefix=/app/xinit/current
    make -j$cpu_num
    create_app_in_tmp_and_link_it xinit  $prefix$ver
    make install
    cd /app/xinit/current/etc/X11/xinit
    mv xinitrc xinitrc.orig
    ln -s /etc/x11/xinitrc xinitrc
    cd /app/xinit/current/bin
    ln -s /app/xlibre-xserver/current/bin/X X
    set_current_app_clean_strip_cd xinit $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "xkeyboard-config" ]; then
  ver="2.44";
  if should_make xkeyboard-config $ver; then
    download_unpack_source http://www.x.org/releases/individual/data/xkeyboard-config/xkeyboard-config-2.44.tar.xz xkeyboard-config xkeyboard-config-$ver 1
    meson setup -Dprefix=/app/xkeyboard-config/current --buildtype release -Dlibdir=lib _build
    meson compile -C _build
    create_app_in_tmp_and_link_it xkeyboard-config $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd xkeyboard-config $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "fonts-x11" ]; then
#font-bitstream-speedo:1.0.2 \
  for DIR_NAME in font-bh-ttf:1.0.4; do
#encodings:1.1.0 \
#      font-adobe-75dpi:1.0.4 font-adobe-100dpi:1.0.4 font-adobe-utopia-100dpi:1.0.5 font-adobe-utopia-type1:1.0.5 font-alias:1.0.6 \
#      font-arabic-misc:1.0.4 font-bh-75dpi:1.0.4 font-bh-100dpi:1.0.4 font-bh-lucidatypewriter-75dpi:1.0.4 font-bh-lucidatypewriter-100dpi:1.0.4 \
#      font-bh-ttf:1.0.4 font-bh-type1:1.0.4 font-bitstream-75dpi:1.0.4 font-bitstream-100dpi:1.0.4 \
#      font-bitstream-type1:1.0.4 font-cronyx-cyrillic:1.0.4 font-cursor-misc:1.0.4 font-daewoo-misc:1.0.4 font-dec-misc:1.0.4 \
#      font-ibm-type1:1.0.4 font-isas-misc:1.0.4 font-jis-misc:1.0.4 font-micro-misc:1.0.4 font-misc-cyrillic:1.0.4 \
#      font-misc-ethiopic:1.0.5 font-misc-meltho:1.0.4 font-misc-misc:1.1.3 font-mutt-misc:1.0.4 font-schumacher-misc:1.1.3 \
#      font-screen-cyrillic:1.0.5 font-sony-misc:1.0.4 font-sun-misc:1.0.4 font-winitzki-cyrillic:1.0.4 font-xfree86-type1:1.0.5; do
    fname="";
    IFS=":"
    for X in $DIR_NAME; do
      if [ "$fname" == "" ]; then
        fname=$X;
      else
        ver=$X;
      fi
    done
    IFS=$IFSORIG
    if should_make $fname $ver; then
      download_unpack_source https://xorg.freedesktop.org/archive/individual/font/$fname-$ver.tar.xz $fname $fname-$ver 1
      ./configure --with-fontrootdir=/app/$fname/$prefix$ver --prefix=/app/$fname/$prefix$ver --exec-prefix=/app/$fname/$prefix$ver \
           --with-fontdir=/app/$fname/$prefix$ver  --with-fc-confdir=/app/$fname/$prefix$ver/cfg
      make all -j$cpu_num
      create_app_in_tmp_and_link_it2 $fname $prefix$ver
      make install
      cp COPYING /app/$fname/$prefix$ver/COPYING
      set_current_app_clean_strip_cd2 $fname $prefix$ver 1
      mkdir "/tmp/doit"
      cd $curdir
    fi
  done
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libx11" ]; then
#CURRENT
  ver="1.8.13";
  if should_make libx11 $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/lib/libX11-$ver.tar.xz libX11 libX11-$ver 1
    ./configure --prefix=/app/libx11/current --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it libx11 $prefix$ver
    make install
    set_current_app_clean_strip_cd libx11 $prefix$ver 1
#    create_dev_package2 libx11 $prefix$ver include lib/pkgconfig share/doc share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libxshmfence" ]; then
  ver="1.3.3";
  if should_make libxshmfence $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/lib/libxshmfence-$ver.tar.xz libxshmfence libxshmfence-$ver 1
    ./configure --prefix=/app/libxshmfence/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libxshmfence $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libxshmfence $prefix$ver 1
    create_dev_package2 libxshmfence $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libxpm" ]; then
  ver="3.5.20";
  if should_make libxpm $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/lib/libXpm-$ver.tar.xz  libxpm libXpm-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/libxpm/$prefix$ver --disable-static
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 libxpm $prefix$ver
    make install
    cp COPYING /app/libxpm/$prefix$ver
    set_current_app_clean_strip_cd2 libxpm $prefix$ver 1
    create_dev_package2 libxpm $prefix$ver include lib/pkgconfig share/man/man3
    ln -s /app/libxpm/$prefix$ver/COPYING /app/libxpm-dev/$prefix$ver/COPYING
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libsm" ]; then
  ver="1.2.6";
  if should_make libsm $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/lib/libSM-$ver.tar.xz  libSM libSM-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/libsm/$prefix$ver --disable-static
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 libsm $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libsm $prefix$ver 1
    create_dev_package2 libsm $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libice" ]; then
  ver="1.1.2";
  if should_make libice $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/lib/libICE-$ver.tar.xz  libICE libICE-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/libice/$prefix$ver --disable-static
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 libice $prefix$ver
    make install
    cp COPYING /app/libice/$prefix$ver
    set_current_app_clean_strip_cd2 libice $prefix$ver 1
    create_dev_package2 libice $prefix$ver include lib/pkgconfig share
    ln -s /app/libice/$prefix$ver/COPYING /app/libice-dev/$prefix$ver/COPYING
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libxrandr" ]; then
  ver="1.5.5";
  if should_make libxrandr $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/lib/libXrandr-$ver.tar.xz libXrandr libXrandr-$ver 1
    ./configure --prefix=/app/libxrandr/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libxrandr $prefix$ver
    make install
#    cp COPYING /app/libxrandr/$prefix$ver
    set_current_app_clean_strip_cd2 libxrandr $prefix$ver 1
    create_dev_package2 libxrandr $prefix$ver include lib/pkgconfig share
#    ln -s /app/libxrandr/$prefix$ver/COPYING /app/libxrandr-dev/$prefix$ver/COPYING
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libxau" ]; then
  ver="1.0.12";
  if should_make libxau $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/lib/libXau-$ver.tar.xz libxau libXau-$ver 1
    ./configure --prefix=/app/libxau/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libxau $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libxau $prefix$ver 1
    create_dev_package2 libxau $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libxscrnsaver" ]; then
  ver="1.2.5";
  if should_make libxscrnsaver $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/lib/libXScrnSaver-$ver.tar.xz libXScrnSaver libXScrnSaver-$ver 1
    ./configure --prefix=/app/libxscrnsaver/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libxscrnsaver $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libxscrnsaver $prefix$ver 1
    create_dev_package2 libxscrnsaver $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libxcomposite" ]; then
  ver="0.4.7";
  if should_make libxcomposite $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/lib/libXcomposite-$ver.tar.xz libxcomposite libXcomposite-$ver 1
    ./configure --prefix=/app/libxcomposite/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libxcomposite $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libxcomposite $prefix$ver 1
    create_dev_package2 libxcomposite $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libxdamage" ]; then
  ver="1.1.7";
  if should_make libxdamage $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/lib/libXdamage-$ver.tar.xz libxdamage libXdamage-$ver 1
    ./configure --prefix=/app/libxdamage/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libxdamage $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libxdamage $prefix$ver 1
    create_dev_package2 libxdamage $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libxtst" ]; then
  ver="1.2.6";
  if should_make libxtst $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/lib/libXtst-$ver.tar.xz libxtst libXtst-$ver 1
    ./configure --prefix=/app/libxtst/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libxtst $prefix$ver
    make install
    cp COPYING /app/libxtst/$prefix$ver
    set_current_app_clean_strip_cd2 libxtst $prefix$ver 1
    create_dev_package2 libxtst $prefix$ver include lib/pkgconfig share
    ln -s /app/libxtst/$prefix$ver/COPYING /app/libxtst-dev/$prefix$ver/COPYING
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libxfixes" ]; then
  ver="6.0.2";
  if should_make libxfixes $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/lib/libXfixes-$ver.tar.xz libxfixes libXfixes-$ver 1
    ./configure --prefix=/app/libxfixes/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libxfixes $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libxfixes $prefix$ver 1
    create_dev_package2 libxfixes $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libxcursor" ]; then
  ver="1.2.3";
  if should_make libxcursor $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/lib/libXcursor-$ver.tar.xz libxcursor libXcursor-$ver 1
    ./configure --prefix=/app/libxcursor/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libxcursor $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libxcursor $prefix$ver 1
    create_dev_package2 libxcursor $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libxdmcp" ]; then
  ver="1.1.5";
  if should_make libxdmcp $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/lib/libXdmcp-$ver.tar.xz libxdmcp libXdmcp-$ver 1
    ./configure --prefix=/app/libxdmcp/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libxdmcp $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libxdmcp $prefix$ver 1
    create_dev_package2 libxdmcp $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libxi" ]; then
  ver="1.8.4";
  if should_make libxi $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/lib/libXi-$ver.tar.xz libxi libXi-$ver 1
    ./configure --prefix=/app/libxi/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libxi $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libxi $prefix$ver 1
    create_dev_package2 libxi $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libxcb" ]; then
  ver="1.17.0";
  if should_make libxcb $ver; then
    install_host_deps "python3-xcbgen xcb-proto"
    download_unpack_source https://xorg.freedesktop.org/archive/individual/lib/libxcb-$ver.tar.xz libxcb libxcb-$ver 1
    ./configure --prefix=/app/libxcb/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libxcb $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libxcb $prefix$ver 1
    create_dev_package2 libxcb $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libxcb-renderutil" ]; then
  ver="0.3.10";
  if should_make libxcb-renderutil $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/lib/xcb-util-renderutil-$ver.tar.xz \
       xcb-util-renderutil xcb-util-renderutil-$ver 1
    ./configure --prefix=/app/libxcb-renderutil/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libxcb-renderutil $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libxcb-renderutil $prefix$ver 1
    create_dev_package2 libxcb-renderutil $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "xcb-util-errors" ]; then
  ver="1.0.1";
  if should_make xcb-util-errors $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/xcb/xcb-util-errors-$ver.tar.xz xcb-util-errors xcb-util-errors-$ver 1
    ./configure --prefix=/app/xcb-util-errors/$prefix$ver
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 xcb-util-errors $prefix$ver
    make install
    rm /app/xcb-util-errors/$prefix$ver/lib/*.a
    rm /app/xcb-util-errors/$prefix$ver/lib/*.la
    set_current_app_clean_strip_cd2 xcb-util-errors $prefix$ver 1
    create_dev_package2 xcb-util-errors $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "xcb-util-cursor" ]; then
  ver="0.1.6";
  if should_make xcb-util-cursor $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/xcb/xcb-util-cursor-$ver.tar.xz xcb-util-cursor xcb-util-cursor-$ver 1
    ./configure --prefix=/app/xcb-util-cursor/$prefix$ver
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 xcb-util-cursor $prefix$ver
    make install
    rm /app/xcb-util-cursor/$prefix$ver/lib/*.a
    rm /app/xcb-util-cursor/$prefix$ver/lib/*.la
    set_current_app_clean_strip_cd2 xcb-util-cursor $prefix$ver 1
    create_dev_package2 xcb-util-cursor $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "xcb-util-wm" ]; then
  ver="0.4.2";
  if should_make xcb-util-wm $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/xcb/xcb-util-wm-$ver.tar.xz xcb-util-wm xcb-util-wm-$ver 1
    ./configure --prefix=/app/xcb-util-wm/$prefix$ver
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 xcb-util-wm $prefix$ver
    make install
    rm /app/xcb-util-wm/$prefix$ver/lib/*.a
    rm /app/xcb-util-wm/$prefix$ver/lib/*.la
    set_current_app_clean_strip_cd2 xcb-util-wm $prefix$ver 1
    create_dev_package2 xcb-util-wm $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "xauth" ]; then
#libxmuu-dev
  ver="1.1.5";
  if should_make xauth $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/app/xauth-$ver.tar.xz xauth xauth-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/xauth/$prefix$ver
    make -j$cpu_num
    create_app_in_tmp_and_link_it xauth $prefix$ver
    make install
    set_current_app_clean_strip_cd xauth $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "xrdb" ]; then
  ver="1.2.3";
  if should_make xrdb $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/app/xrdb-$ver.tar.xz xrdb xrdb-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/xrdb/current
    make -j$cpu_num
    create_app_in_tmp_and_link_it xrdb $prefix$ver
    make install
    set_current_app_clean_strip_cd xrdb $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "xev" ]; then
  ver="1.2.7";
  if should_make xev $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/app/xev-$ver.tar.xz xev xev-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/xev/current
    make -j$cpu_num
    create_app_in_tmp_and_link_it xev $prefix$ver
    make install
    set_current_app_clean_strip_cd xev $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "xkbcomp" ]; then
  ver="1.5.0";
  if should_make xkbcomp $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/app/xkbcomp-$ver.tar.xz xkbcomp xkbcomp-$ver 1
    ./configure --prefix=/app/xkbcomp/current
    #--with-xkb-config-root=/app/xkeyboard-config/current/share/X11/xkb seems to make problem with normal x11
    make -j$cpu_num
    create_app_in_tmp_and_link_it xkbcomp $prefix$ver
    make install
    set_current_app_clean_strip_cd xkbcomp $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libxkbcommon" ]; then
#CURRENT
  ver="1.13.2";
  if should_make libxkbcommon $ver; then
    download_unpack_source https://github.com/xkbcommon/libxkbcommon/archive/refs/tags/xkbcommon-$ver.tar.gz libxkbcommon libxkbcommon-xkbcommon-$ver 1
    meson setup -Dprefix=/app/libxkbcommon/current --buildtype release -Dlibdir=lib -Dbash-completion-path=/app/libxkbcommon/current/completion \
      _build -Dxkb-config-root=/app/xkeyboard-config/current/share/X11/xkb
    meson compile -C _build
    create_app_in_tmp_and_link_it2 libxkbcommon $prefix$ver
    #two lines added specially to handle install to current
    rm /app/libxkbcommon/current
    ln -s /app/libxkbcommon/$prefix$ver /app/libxkbcommon/current
    meson install -C _build
    cp LICENSE /app/libxkbcommon/$prefix$ver
    set_current_app_clean_strip_cd2 libxkbcommon $prefix$ver 1
    create_dev_package2 libxkbcommon $prefix$ver include lib/pkgconfig
    ln -s /app/libxkbcommon/$prefix$ver/LICENSE /app/libxkbcommon-dev/$prefix$ver/LICENSE
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "seatd" ]; then
  ver="0.9.3";
  if should_make seatd $ver; then
    download_unpack_source https://github.com/kennylevinsen/seatd/archive/refs/tags/$ver.tar.gz seatd seatd-$ver 1
    meson setup -Dprefix=/app/seatd/$prefix$ver --buildtype release -Dlibdir=lib -Dlibseat-logind=disabled _build
    meson compile -C _build
    create_app_in_tmp_and_link_it2 seatd $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd2 seatd $prefix$ver 1
    create_dev_package2 seatd $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "xlibre-xf86-input-evdev" ]; then
  # module has got (earlier) version on the freedesktop.org
  #  ver="2.11.0";
  #    download_unpack_source https://xorg.freedesktop.org/archive/individual/driver/xf86-input-evdev-2.11.0.tar.xz xf86-input-evdev xf86-input-evdev-$ver 1
  ver="25.0.0";
  if should_make xlibre-xf86-input-evdev $ver; then
    download_unpack_source https://github.com/X11Libre/xf86-input-evdev/archive/refs/tags/xlibre-xf86-input-evdev-$ver.tar.gz \
         xlibre-xf86-input-evdev xf86-input-evdev-xlibre-xf86-input-evdev-$ver 1
    ./autogen.sh
    PKG_CONFIG_PATH=/app/xlibre-xserver-dev/current/lib/pkgconfig \
       ./configure --prefix=/app/xlibre-xf86-input-evdev/$prefix$ver \
       --with-xorg-module-dir=/app/xlibre-xf86-input-evdev/$prefix$ver/lib/xorg/modules
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 xlibre-xf86-input-evdev $prefix$ver
    make install
    rm /app/xlibre-xf86-input-evdev/$prefix$ver/lib/xorg/modules/input/*.la
    set_current_app_clean_strip_cd2 xlibre-xf86-input-evdev $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "xlibre-xserver" ]; then
#apt-get install x11proto-dev xtrans-dev libpixman-1-dev libxkbcommon-x11-dev \
#libxfont-dev libxcvt-dev libdrm-dev libepoxy-dev \
#x11proto-present-dev x11proto-dev libxkbfile-dev libudev-dev libxshmfence-dev \
#libbsd-dev x11proto-xf86dri-dev libgl1-mesa-dev libglu1-mesa-dev \
#libglu1-mesa-dev libgl-dev libdrm-dev xutils-dev mesa-common-dev libgbm-dev \
#libxcb-shape0-dev libxcb-util-dev libxcb-icccm4-dev
#libxkbfile-dev xfont2* libxcvt-dev
  ver="25.1.9";
  ver="25.2.3";
  ver="25.2.4";
  ver="25.3.0";
  if should_make xlibre-xserver $ver; then
    download_unpack_source https://github.com/X11Libre/xserver/archive/refs/tags/xlibre-xserver-$ver.tar.gz xlibre-xserver xserver-xlibre-xserver-$ver 1
    #don't forget to make sync with xwayland
    PKG_CONFIG_PATH=/app/mesa/current/lib/pkgconfig \
       meson setup -Dprefix=/app/xlibre-xserver/$prefix$ver \
       -Dsystemd_logind=false -Dsystemd_notify=false -Dxselinux=false -Dlibdir=lib \
       -Dxkb_dir=/app/xkeyboard-config/current/share/X11/xkb -Dxkb_bin_dir=/app/xkbcomp/current/bin _build \
       -Dmodule_dir=/app/xlibre-xserver/current/lib/xorg/modules \
       -Dsysconfdir=/app/xlibre-xserver/current/etc
    sed -i "s/\/bin\/sh/\/app\/busybox\/current\/bin\/sh/" os/utils.c
    ninja -C _build
    create_app_in_tmp_and_link_it2 xlibre-xserver $prefix$ver
    rm -r -f /app/xlibre-xserver/current
    ln -s /app/xlibre-xserver/$prefix$ver /app/xlibre-xserver/current
    ninja -C _build install
    set_current_app_clean_strip_cd2 xlibre-xserver $prefix$ver 1
    cp $curdir/in/xlibre-xserver/win /app/xlibre-xserver/$prefix$ver
    cd /app/xlibre-xserver/$prefix$ver/etc/X11
    mv xorg.conf.d xorg.conf.d.orig
    ln -s /etc/x11/xorg.conf.d xorg.conf.d
    cd /app/xlibre-xserver/$prefix$ver/lib/xorg/modules
    mv xlibre-25 xlibre-25.orig
    ln -s /etc/x11/modules xlibre-25
#    create_dev_package2 xlibre-xserver $prefix$ver include lib/pkgconfig share/aclocal share/doc
  fi
fi
#----------------------------------- x11 apps -------------------------------------------
if [ "$package" == "fs" ] || [ "$package" == "xterm" ]; then
  ver="4.12";
  if should_make xterm $ver; then
    download_unpack_source https://invisible-island.net/archives/xterm/xterm-412.tgz xterm xterm-412 1
    ./configure --prefix=/app/xterm/current --enable-env-terminfo --with-own-terminfo=/app/ncurses/current/share/terminfo --disable-rpath-hack
    make -j$cpu_num
    create_app_in_tmp_and_link_it xterm $prefix$ver
    make install
    cp COPYING /app/xterm/current
    set_current_app_clean_strip_cd xterm $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "xcalc" ]; then
#libxaw7-dev
  ver="1.1.3";
  if should_make xcalc $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/app/xcalc-1.1.3.tar.xz xcalc xcalc-$ver 1
    ./configure --prefix=/app/xcalc/current
    make -j$cpu_num
    create_app_in_tmp_and_link_it xcalc $prefix$ver
    make install
    mkdir /app/xcalc/current/bin
    cp xcalc /app/xcalc/current/bin
    set_current_app_clean_strip_cd xcalc $prefix$ver 1
  fi
fi
#----------------------------------- x11 graphic managers and their libs ------------------------------------
if [ "$package" == "fs" ] || [ "$package" == "jwm" ]; then
  ver="2.4.6";
  if should_make jwm $ver; then
    download_unpack_source https://github.com/joewing/jwm/releases/download/v$ver/jwm-$ver.tar.xz jwm jwm-$ver 1
    ./configure --prefix=/app/jwm/current  --disable-cairo  --disable-rsvg
    sed -i "s/\/bin\/sh/\/app\/busybox\/current\/bin\/sh/" src/jwm.h
    make -j$cpu_num
    create_app_in_tmp_and_link_it jwm $prefix$ver
    make install
    cd /app/jwm/current/etc
    mv system.jwmrc system.jwmrc.orig
    ln -s /etc/x11/system.jwmrc system.jwmrc
    set_current_app_clean_strip_cd jwm $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "imlib2" ]; then
#CURRENT
  ver="1.12.7";
  if should_make imlib2 $ver; then
    download_unpack_source https://downloads.sourceforge.net/enlightenment/imlib2-$ver.tar.xz imlib2 imlib2-$ver 1
    ./configure --prefix=/app/imlib2/current --disable-static
    make -j$cpu_num
    create_app_in_tmp_and_link_it imlib2 $prefix$ver
    make install
    set_current_app_clean_strip_cd imlib2 $prefix$ver 1
#    create_dev_package2 imlib2 $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "icewm" ]; then
  ver="4.1.0";
  if should_make icewm $ver; then
    download_unpack_source https://github.com/ice-wm/icewm/archive/refs/tags/4.1.0.tar.gz icewm icewm-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/icewm/current --disable-gdk-pixbuf --disable-librsvg
    make -j$cpu_num
    create_app_in_tmp_and_link_it icewm $prefix$ver
    make install
    set_current_app_clean_strip_cd icewm $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "qt-everywhere" ]; then
  ver="6.12.0";
  if should_make qt-everywhere $ver; then
    download_unpack_source https://download.qt.io/official_releases/qt/6.12/6.12.0/single/qt-everywhere-src-6.12.0.tar.xz qt-everywhere qt-everywhere-src-$ver 1
    ./configure -prefix /app/qt-everywhere/current
    cmake --build . --parallel
#    cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
#    cmake --build build
#    create_app_in_tmp_and_link_it lxqt-build-tools $prefix$ver
#    cmake --install build --prefix /app/lxqt-build-tools/current
#    set_current_app_clean_strip_cd lxqt-build-tools $prefix$ver 1
  fi
fi

if [ "$package" == "fs" ] || [ "$package" == "lxqt-build-tools" ]; then
  ver="2.5.0";
  if should_make lxqt-build-tools $ver; then
    download_unpack_source https://github.com/lxqt/lxqt-build-tools/archive/refs/tags/2.5.0.tar.gz lxqt-build-tools lxqt-build-tools-$ver 1
    cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
    cmake --build build
    create_app_in_tmp_and_link_it lxqt-build-tools $prefix$ver
    cmake --install build --prefix /app/lxqt-build-tools/current
    set_current_app_clean_strip_cd lxqt-build-tools $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "liblxqt" ]; then
  ver="2.5.0";
  if should_make liblxqt $ver; then
    download_unpack_source https://github.com/lxqt/liblxqt/archive/refs/tags/2.5.0.tar.gz liblxqt liblxqt-$ver 1
#    cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
#    cmake --build build
#    create_app_in_tmp_and_link_it liblxqt $prefix$ver
#    cmake --install build --prefix /app/liblxqt/current
#    set_current_app_clean_strip_cd liblxqt $prefix$ver 1
  fi
fi
#---------------------------------- emulators ----------------------------------
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "xdialog" ]; then
  ver="2.7w";
  if should_make xdialog $ver; then
    download_unpack_source https://github.com/wdlkmpx/Xdialog/archive/refs/tags/v2.7w.tar.gz xdialog Xdialog-$ver 1
    ./configure --prefix=/app/xdialog/$prefix$ver
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 xdialog $prefix$ver
    make install
    set_current_app_clean_strip_cd2 xdialog $prefix$ver 1
  fi
fi

if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "dosbox-x" ]; then
#libsdl2-dev
  ver="2026.12.01";
  if should_make dosbox-x $ver; then
    download_unpack_source https://github.com/joncampbell123/dosbox-x/archive/refs/tags/dosbox-x-v$ver.tar.gz dosbox-x dosbox-x-dosbox-x-v$ver 1
    PKG_CONFIG_PATH=/app/sdl/3.0.0-/lib/pkgconfig ./autogen.sh
    PKG_CONFIG_PATH=/app/sdl/3.0.0-/lib/pkgconfig ./configure --prefix=/app/dosbox-x/$prefix$ver \
       --with-sdl2-exec-prefix=/app/sdl/3.0.0-/ \
       --with-sdl2-prefix=/app/sdl/3.0.0- \
       --enable-sdl2   --disable-sdl
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 dosbox-x $prefix$ver
    make install
    set_current_app_clean_strip_cd2 dosbox-x $prefix$ver 1
#    create_dev_package2 fribidi $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "dosbox-staging" ]; then
  ver="0.83.1";
  ver="0.83.0"; #problems with compiling
  ver="0.82.2";
  if should_make dosbox-staging $ver; then
#sudo apt install ccache build-essential libasound2-dev libatomic1 libpng-dev \
#                 libsdl2-dev libasio-dev libopusfile-dev \
#                 libfluidsynth-dev libslirp-dev libspeexdsp-dev libxi-dev
    download_unpack_source https://github.com/dosbox-staging/dosbox-staging/archive/refs/tags/v$ver.tar.gz dosbox-staging dosbox-staging-$ver 1
    meson setup -Dprefix=/app/dosbox-staging/$prefix$ver --buildtype release _build -Dlibdir=lib -Duse_sdl2_net=false \
     -Duse_slirp=false -Duse_xinput2=false
return
    meson compile -C _build
    create_app_in_tmp_and_link_it2 dosbox-staging $prefix$ver
    meson install -C _build
    rm /app/dosbox-staging/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 dosbox-staging $prefix$ver 1
#    create_dev_package2 fribidi $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "mt32emu" ]; then
  ver="2.8.6";
  if should_make mt32emu $ver; then
    download_unpack_source https://github.com/munt/munt/archive/refs/tags/libmt32emu_2_8_6.tar.gz libmt32emu munt-libmt32emu_2_8_6 1
    cd mt32emu
    cmake -DCMAKE_BUILD_TYPE:STRING=Release -DCMAKE_INSTALL_PREFIX:PATH=/app/mt32emu/$prefix$ver \
      -DBUILD_SHARED_LIBS=true -S . -B ./build 
    cmake --build ./build --config Release --target all -j$cpu_num
    create_app_in_tmp_and_link_it2 mt32emu $prefix$ver
    cmake --install build
    set_current_app_clean_strip_cd2 mt32emu $prefix$ver 1
#    create_dev_package2 fribidi $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "fluidsynth" ]; then
  ver="2.6.4";
  if should_make fluidsynth $ver; then
    download_unpack_source https://github.com/FluidSynth/fluidsynth/archive/refs/tags/v2.6.4.tar.gz fluidsynth fluidsynth-$ver 1
    PKG_CONFIG_PATH=/app/readline-dev/current/lib/pkgconfig cmake -DCMAKE_BUILD_TYPE:STRING=Release -DCMAKE_INSTALL_PREFIX:PATH=/app/fluidsynth/$prefix$ver \
      -DBUILD_SHARED_LIBS=true -S . -B ./build
    cmake --build ./build --config Release --target all -j$cpu_num
    create_app_in_tmp_and_link_it2 fluidsynth $prefix$ver
    cmake --install build
    set_current_app_clean_strip_cd2 fluidsynth $prefix$ver 1
#    create_dev_package2 fribidi $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libslirp" ]; then
  ver="4.9.8";
  if should_make libslirp $ver; then
    download_unpack_source https://gitlab.freedesktop.org/slirp/libslirp/-/archive/v4.9.8/libslirp-v4.9.8.tar.bz2 libslirp libslirp-v$ver 1
    meson setup -Dprefix=/app/libslirp/$prefix$ver --buildtype release _build -Dlibdir=lib
    meson compile -C _build
    create_app_in_tmp_and_link_it2 libslirp $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd2 libslirp $prefix$ver 1
#    create_dev_package2 fribidi $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "speexdsp" ]; then
  ver="1.2.1";
  if should_make speexdsp $ver; then
    download_unpack_source https://gitlab.xiph.org/xiph/speexdsp/-/archive/SpeexDSP-1.2.1/speexdsp-SpeexDSP-1.2.1.tar.bz2 speexdsp speexdsp-SpeexDSP-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/speexdsp/$prefix$ver
    make -j$cpu_num
    create_app_in_tmp_and_link_it speexdsp $prefix$ver
    make install
    set_current_app_clean_strip_cd2 speexdsp $prefix$ver 1
#    create_dev_package2 fribidi $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
#---------------------------------- working Wayland elements ----------------------------
if [ "$package" == "fs" ] || [ "$package" == "wayland" ]; then
  ver="1.26.0";
  if should_make wayland $ver; then
    download_unpack_source https://gitlab.freedesktop.org/wayland/wayland/-/releases/1.26.0/downloads/wayland-1.26.0.tar.xz wayland wayland-$ver 1
    meson setup -Dprefix=/app/wayland/$prefix$ver --buildtype release _build -Ddocumentation=false -Dlibdir=lib
    meson compile -C _build
    create_app_in_tmp_and_link_it2 wayland $prefix$ver
    meson install -C _build
    cp $curdir/in/wayland/os2 /app/wayland/$prefix$ver
    set_current_app_clean_strip_cd2 wayland $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "fribidi" ]; then
#help2man
  ver="1.0.18";
  if should_make fribidi $ver; then
    download_unpack_source https://github.com/fribidi/fribidi/archive/refs/tags/v$ver.tar.gz fribidi fribidi-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/fribidi/$prefix$ver
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 fribidi $prefix$ver
    make install
    set_current_app_clean_strip_cd2 fribidi $prefix$ver 1
    create_dev_package2 fribidi $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libdatrie" ]; then
  ver="0.2.14";
  if should_make libdatrie $ver; then
    download_unpack_source https://github.com/tlwg/libdatrie/archive/refs/tags/v$ver.tar.gz libdatrie libdatrie-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/libdatrie/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libdatrie $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libdatrie $prefix$ver 1
    create_dev_package2 libdatrie $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libthai" ]; then
  ver="0.1.30";
  if should_make libthai $ver; then
    download_unpack_source https://github.com/tlwg/libthai/archive/refs/tags/v$ver.tar.gz libthai libthai-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/libthai/$prefix$ver --disable-dict --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libthai $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libthai $prefix$ver 1
    create_dev_package2 libthai $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libjpeg-turbo" ]; then
  ver="3.2.0";
  if should_make libjpeg-turbo $ver; then
    download_unpack_source https://github.com/libjpeg-turbo/libjpeg-turbo/archive/refs/tags/$ver.tar.gz libjpeg-turbo libjpeg-turbo-$ver 1
    cmake -DCMAKE_BUILD_TYPE:STRING=Release -DCMAKE_INSTALL_PREFIX:PATH=/app/libjpeg-turbo/$prefix$ver \
      -DBUILD_SHARED_LIBS=true -S . -B ./build 
    cmake --build ./build --config Release --target all -j$cpu_num
    create_app_in_tmp_and_link_it2 libjpeg-turbo $prefix$ver
    cmake --install build
    rm /app/libjpeg-turbo/$prefix$ver/lib/*.a
    mv /app/libjpeg-turbo/$prefix$ver/share/doc/libjpeg-turbo/LICENSE.md /app/libjpeg-turbo/$prefix$ver
    set_current_app_clean_strip_cd2 libjpeg-turbo $prefix$ver 1
    create_dev_package2 libjpeg-turbo $prefix$ver include lib/pkgconfig lib/cmake
    mkdir /app/libjpeg-turbo-dev/$prefix$ver/share
    mkdir /app/libjpeg-turbo-dev/$prefix$ver/share/doc
    mkdir /app/libjpeg-turbo-dev/$prefix$ver/share/doc/libjpeg-turbo
    mv /app/libjpeg-turbo/$prefix$ver/share/doc/libjpeg-turbo/*.c /app/libjpeg-turbo-dev/$prefix$ver/share/doc/libjpeg-turbo
    mv /app/libjpeg-turbo/$prefix$ver/share/doc/libjpeg-turbo/libjpeg.txt /app/libjpeg-turbo-dev/$prefix$ver/share/doc/libjpeg-turbo
    mv /app/libjpeg-turbo/$prefix$ver/share/doc/libjpeg-turbo/structure.txt /app/libjpeg-turbo-dev/$prefix$ver/share/doc/libjpeg-turbo
    ln -s /app/libjpeg-turbo/$prefix$ver/LICENSE.md /app/libjpeg-turbo-dev/$prefix$ver/LICENSE.md
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libgudev" ]; then
  ver="238";
  if should_make libgudev $ver; then
    download_unpack_source https://github.com/GNOME/libgudev/archive/refs/tags/$ver.tar.gz libgudev libgudev-$ver 1
    meson setup -Dprefix=/app/libgudev/$prefix$ver -Dlibdir=lib _build
    ninja -C _build
    create_app_in_tmp_and_link_it2 libgudev $prefix$ver
    ninja -C _build install
    set_current_app_clean_strip_cd2 libgudev $prefix$ver 1
    create_dev_package2 libgudev $prefix$ver include lib/pkgconfig share
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libliftoff" ]; then
  ver="0.5.0";
  if should_make libliftoff $ver; then
    download_unpack_source https://gitlab.freedesktop.org/emersion/libliftoff/-/releases/v$ver/downloads/libliftoff-$ver.tar.gz libliftoff libliftoff-$ver 1
    meson setup -Dprefix=/app/libliftoff/$prefix$ver -Dlibdir=lib _build
    ninja -C _build
    create_app_in_tmp_and_link_it2 libliftoff $prefix$ver
    ninja -C _build install
    set_current_app_clean_strip_cd2 libliftoff $prefix$ver 1
    create_dev_package2 libliftoff $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libwacom" ]; then
#python-pytest*
#python-libevdev*
#python3-pyudev
#pytest
#libevdev
  ver="2.20.0";
  if should_make libwacom $ver; then
    download_unpack_source https://github.com/linuxwacom/libwacom/archive/refs/tags/libwacom-$ver.tar.gz libwacom libwacom-libwacom-$ver 1
    meson setup -Dprefix=/app/libwacom/$prefix$ver -Dlibdir=lib _build
    ninja -C _build
    create_app_in_tmp_and_link_it2 libwacom $prefix$ver
    ninja -C _build install
    cp COPYING /app/libwacom/$prefix$ver
    set_current_app_clean_strip_cd2 libwacom $prefix$ver 1
    create_dev_package2 libwacom $prefix$ver include lib/pkgconfig
    ln -s /app/libwacom/$prefix$ver/COPYING /app/libwacom-dev/$prefix$ver/COPYING
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libinput" ]; then
#CURRENT
  ver="1.32.0";
#sudo apt-get build-dep libinput
  if should_make libinput $ver; then
    download_unpack_source https://gitlab.freedesktop.org/libinput/libinput/-/archive/$ver/libinput-$ver.tar.gz libinput libinput-$ver 1
    meson setup -Dprefix=/app/libinput/current -Dlibdir=lib _build
    ninja -C _build
    create_app_in_tmp_and_link_it libinput $prefix$ver
    ninja -C _build install
    cp COPYING /app/libinput/current
    remove_duplicates_cd /app/libinput/current/share/man/man1
    set_current_app_clean_strip_cd libinput $prefix$ver 1
#    create_dev_package2 libinput $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "cairo" ]; then
  ver="1.18.6";
  if should_make cairo $ver; then
    download_unpack_source https://www.cairographics.org/releases/cairo-$ver.tar.xz cairo cairo-$ver 1
    meson setup -Dprefix=/app/cairo/$prefix$ver --buildtype release -Dlibdir=lib build
    ninja -C build
    create_app_in_tmp_and_link_it2 cairo $prefix$ver
    ninja -C build install
    set_current_app_clean_strip_cd2 cairo $prefix$ver 1
    create_dev_package2 cairo $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "pango" ]; then
  ver="1.58.2";
  if should_make pango $ver; then
    download_unpack_source https://gitlab.gnome.org/GNOME/pango/-/archive/$ver/pango-$ver.tar.bz2?ref_type=tags pango pango-$ver 1
    PATH=$PATH:/app/gobject-introspection/current/bin \
    PKG_CONFIG_PATH=/app/glib/current/lib/pkgconfig:/app/gobject-introspection/current/lib/pkgconfig:/app/harfbuzz/current/lib/pkgconfig:/app/fontconfig/current/lib/pkgconfig \
      meson setup -Dprefix=/app/pango/$prefix$ver --buildtype release -Dlibdir=lib -Dbuild-examples=false -Dbuild-testsuite=false build
    ninja -C build
    create_app_in_tmp_and_link_it2 pango $prefix$ver
    ninja -C build install
    set_current_app_clean_strip_cd2 pango $prefix$ver 1
    create_dev_package2 pango $prefix$ver include lib/pkgconfig
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "little-cms" ]; then
  ver="2.19.1";
  if should_make little-cms $ver; then
    download_unpack_source https://github.com/mm2/Little-CMS/archive/refs/tags/lcms$ver.tar.gz  little-cms Little-CMS-lcms$ver 1
    cmake -DCMAKE_BUILD_TYPE:STRING=Release -DCMAKE_INSTALL_PREFIX:PATH=/app/little-cms/$prefix$ver \
      -DBUILD_SHARED_LIBS=true -S . -B ./build 
    cmake --build ./build --config Release --target all -j$cpu_num
    create_app_in_tmp_and_link_it2 little-cms $prefix$ver
    cmake --install build
    rm /app/little-cms/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 little-cms $prefix$ver 1
    create_dev_package2 little-cms $prefix$ver include lib/pkgconfig lib/cmake
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libtirpc" ]; then
  ver="1.3.8";
  if should_make libtirpc $ver; then
    download_unpack_source https://sourceforge.net/projects/libtirpc/files/libtirpc/$ver/libtirpc-$ver.tar.bz2/download libtirpc libtirpc-$ver 1
    ./configure --prefix=/app/libtirpc/$prefix$ver --disable-gssapi --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libtirpc $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libtirpc $prefix$ver 1
    create_dev_package2 libtirpc $prefix$ver include lib/pkgconfig lib/cmake share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "xwayland" ]; then
#libtirpc-dev
  ver="24.1.15";
#  ver="26.1.0"; #crashing
  if should_make xwayland $ver; then
    download_unpack_source https://www.x.org/pub/individual/xserver/xwayland-$ver.tar.xz xwayland xwayland-$ver 1
#    PKG_CONFIG_PATH=/app/mesa/current/lib/pkgconfig meson setup -Dprefix=/app/xlibre-xserver/current \
#       -Dsystemd_logind=false -Dsystemd_notify=false -Dxselinux=false -Dlibdir=lib \
#       -Dxkb_dir=/app/xkeyboard-config/current/share/X11/xkb -Dxkb_bin_dir=/app/xkbcomp/current/bin _build
    #don't forget about about sync with xlibre-xserver
    PKG_CONFIG_PATH=/app/xkbcomp/current/lib/pkgconfig:/app/wayland/current/lib/pkgconfig \
        meson setup -Dprefix=/app/xwayland/current \
        -Dsystemd_notify=false -Dxselinux=false -Dlibdir=lib \
        -Dxkb_dir=/app/xkeyboard-config/current/share/X11/xkb -Dxkb_bin_dir=/app/xkbcomp/current/bin _build \
        -Ddri3=true -Dmitshm=true
    sed -i "s/\/bin\/sh/\/app\/busybox\/current\/bin\/sh/" os/utils.c
    ninja -C _build
    create_app_in_tmp_and_link_it xwayland $prefix$ver
    ninja -C _build install
    set_current_app_clean_strip_cd xwayland $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "wlroots" ]; then
  if should_make wlroots $ver; then
    # --force-fallback-for=wayland-server \
    # --force-fallback-for=wayland-protocols \
    # PKG_CONFIG_PATH=/app/libdrm/current/lib/pkgconfig:/app/libxkbcommon/current/lib/pkgconfig:/app/pixman/current/lib/pkgconfig \
    ver="0.20.2";
    #/app/wayland-protocols/current/share/pkgconfig - why my package doesn't work ?
    download_unpack_source https://gitlab.freedesktop.org/wlroots/wlroots/-/releases/$ver/downloads/wlroots-$ver.tar.gz wlroots wlroots-$ver 1
    PKG_CONFIG_PATH=/app/xwayland/current/lib/pkgconfig:/app/wayland/current/lib/pkgconfig:/app/libdrm/current/lib/pkgconfig:/app/libxkbcommon/current/lib/pkgconfig:/app/pixman/current/lib/pkgconfig \
        meson setup -Dprefix=/app/wlroots/current --buildtype release  \
        -Drenderers=gles2,vulkan -Dbackends=drm,libinput,x11 -Dallocators=gbm,udmabuf -Dxwayland=enabled \
       --force-fallback-for=wayland-protocols \
        --wrap-mode=default \
       -Dlibdir=lib build
    ninja -C build
    create_app_in_tmp_and_link_it wlroots $prefix$ver
    ninja -C build install
    set_current_app_clean_strip_cd wlroots $prefix$ver 1
#  ver="0.18.2";
#    download_unpack_source https://gitlab.freedesktop.org/wlroots/wlroots/-/releases/$ver/downloads/wlroots-$ver.tar.gz wlroots wlroots-$ver 1
#    PKG_CONFIG_PATH=/app/libdrm/current/lib/pkgconfig:/app/libxkbcommon/current/lib/pkgconfig:/app/pixman/current/lib/pkgconfig \
#        meson setup -Dprefix=/app/wlroots/current --buildtype release  \
#        --wrap-mode=default \
#       -Dlibdir=lib build
#    ninja -C build
#    create_app_in_tmp_and_link_it wlroots $prefix$ver
#    ninja -C build install
#    set_current_app_clean_strip_cd wlroots $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "wlr-randr" ]; then
  ver="0.5.0";
  if should_make wlr-randr $ver; then
    download_unpack_source https://gitlab.freedesktop.org/emersion/wlr-randr/-/archive/v0.5.0/wlr-randr-v0.5.0.tar.bz2 wlr-randr wlr-randr-v$ver 1
    meson setup -Dprefix=/app/wlr-randr/current --buildtype release \
            -Dlibdir=lib build
    ninja -C build
    create_app_in_tmp_and_link_it wlr-randr $prefix$ver
    ninja -C build install
    set_current_app_clean_strip_cd wlr-randr $prefix$ver 1
  fi
fi
#libpangocairo
if [ "$package" == "fs" ] || [ "$package" == "labwc" ]; then
  ver="0.20.2";
  ver="0.20.3";
  if should_make labwc $ver; then
    download_unpack_source https://github.com/labwc/labwc/archive/refs/tags/$ver.tar.gz labwc labwc-$ver 1
    PKG_CONFIG_PATH=/app/pixman/current/lib/pkgconfig:/app/wlroots/current/lib/pkgconfig:/app/wayland/current/lib/pkgconfig:/app/libdrm/current/lib/pkgconfig:/app/libxkbcommon/current/lib/pkgconfig:/app/xwayland/current/lib/pkgconfig \
        meson setup -Dprefix=/app/labwc/current --buildtype release \
            -Dlibdir=lib build -Dxwayland=enabled # -Dsvg=disabled 
    ninja -C build
    create_app_in_tmp_and_link_it labwc $prefix$ver
    ninja -C build install
    cp $curdir/in/labwc/* /tmp/installit
    set_current_app_clean_strip_cd labwc $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "labwc-tweaks" ]; then
#work in progress
  ver="0.2.0";
  if should_make labwc-tweaks $ver; then
    download_unpack_source https://github.com/labwc/labwc-tweaks/archive/refs/tags/0.2.0.tar.gz  labwc-tweaks labwc-tweaks-$ver 1
    cmake -B build -D CMAKE_BUILD_TYPE=Release -D CMAKE_INSTALL_PREFIX=/app/labwc-tweaks/current -W no-dev
    create_app_in_tmp_and_link_it labwc-tweaks $prefix$ver
    cmake --build build --verbose
    set_current_app_clean_strip_cd labwc-tweaks $prefix$ver 1

#    PKG_CONFIG_PATH=/app/pixman/current/lib/pkgconfig:/app/wlroots/current/lib/pkgconfig:/app/wayland/current/lib/pkgconfig:/app/libdrm/current/lib/pkgconfig:/app/libxkbcommon/current/lib/pkgconfig:/app/xwayland/current/lib/pkgconfig \
#        meson setup -Dprefix=/app/labwc/current --buildtype release \
#            -Dlibdir=lib -Dsvg=disabled build -Dxwayland=enabled
#    ninja -C build
#    create_app_in_tmp_and_link_it labwc $prefix$ver
#    ninja -C build install
#    cp $curdir/in/labwc/* /tmp/installit
#    set_current_app_clean_strip_cd labwc $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "labwc-themes" ]; then
  ver="0.1.0";
  if should_make labwc-themes $ver; then
    download_unpack_source https://github.com/labwc/labwc-themes/archive/refs/tags/0.1.0.tar.gz  labwc-themes labwc-themes-$ver 1
    meson setup build --prefix="/app/labwc-themes/current"
    create_app_in_tmp_and_link_it labwc-themes $prefix$ver
    meson install -C build
    set_current_app_clean_strip_cd labwc-themes $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libsigc++" ]; then
  ver="2.9.3";
  if should_make libsigc++ $ver; then
    download_unpack_source https://download.gnome.org/sources/libsigc++/2.9/libsigc%2B%2B-$ver.tar.xz  libsigc libsigc++-$ver 1
    ./configure --prefix=/app/libsigc++/current --libdir=/app/libsigc++/current/lib
    make all -j$cpu_num
    create_app_in_tmp_and_link_it libsigc++ $prefix$ver
    make install
#  ver="3.6.0";
#    meson setup build --prefix="/app/libsigc++/current" --libdir=lib
#    create_app_in_tmp_and_link_it libsigc++ $prefix$ver
#    meson install -C build
    set_current_app_clean_strip_cd libsigc++ $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "gtk" ]; then
#gobject-introspection gobject-introspection-bin
  ver="3.24.52";
  if should_make gtk $ver; then
    download_unpack_source https://download.gnome.org/sources/gtk/3.24/gtk-3.24.52.tar.xz gtk gtk-$ver 1
    meson setup build --prefix="/app/gtk/current" --libdir=lib
    create_app_in_tmp_and_link_it gtk $prefix$ver
    meson install -C build
    set_current_app_clean_strip_cd gtk $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "at-spi2-core" ]; then
  ver="2.62.1";
  if should_make at-spi2-core $ver; then
    download_unpack_source https://download.gnome.org/sources/at-spi2-core/2.62/at-spi2-core-2.62.1.tar.xz at-spi2-core at-spi2-core-$ver 1
    meson setup build --prefix="/app/at-spi2-core/current" --libdir=lib
    create_app_in_tmp_and_link_it at-spi2-core $prefix$ver
    meson install -C build
    set_current_app_clean_strip_cd at-spi2-core $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "gtkmm" ]; then
#compilation errors
  ver="3.9.16";
  if should_make gtkmm $ver; then
    download_unpack_source https://download.gnome.org/sources/gtkmm/3.9/gtkmm-$ver.tar.xz  gtkmm gtkmm-$ver 1
    ./configure --prefix=/app/gtkmm/current --libdir=/app/gtkmm/current/lib
    make all -j$cpu_num
    create_app_in_tmp_and_link_it gtkmm $prefix$ver
    make install
    set_current_app_clean_strip_cd gtkmm $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "gtk-layer-shell" ]; then
  ver="0.10.1";
  if should_make gtk-layer-shell $ver; then
    download_unpack_source https://github.com/wmww/gtk-layer-shell/archive/refs/tags/v0.10.1.tar.gz gtk-layer-shell gtk-layer-shell-$ver 1
    meson setup build --prefix="/app/gtk-layer-shell/current" --libdir=lib
    create_app_in_tmp_and_link_it gtk-layer-shell $prefix$ver
    meson install -C build
    set_current_app_clean_strip_cd gtk-layer-shell $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "librsvg" ]; then
#cargo-c
#  ver="2.63.4";
#  ver="2.63.0";
ver="2.60.2";
  if should_make librsvg $ver; then
    download_unpack_source https://github.com/GNOME/librsvg/archive/refs/tags/$ver.tar.gz librsvg librsvg-$ver 1
    meson setup -Dprefix=/app/librsvg/current --buildtype release -Dlibdir=lib -Ddocs=disabled -Dpixbuf=disabled -Dpixbuf-loader=disabled -Dtests=false build
    ninja -C build
    create_app_in_tmp_and_link_it librsvg $prefix$ver
    ninja -C build install
    set_current_app_clean_strip_cd librsvg $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "atk" ]; then
  ver="2.38.0";
  if should_make atk $ver; then
    download_unpack_source https://download.gnome.org/sources/atk/2.38/atk-2.38.0.tar.xz  atk  atk-$ver 1
    meson setup build --prefix="/app/atk/current" --libdir=lib
    create_app_in_tmp_and_link_it atk $prefix$ver
    meson install -C build
    set_current_app_clean_strip_cd atk $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libseccomp" ]; then
  ver="2.6.1";
  if should_make libseccomp $ver; then
    download_unpack_source https://github.com/seccomp/libseccomp/archive/refs/tags/v$ver.tar.gz  libseccomp  libseccomp-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/libseccomp/$prefix$ver --disable-static
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 libseccomp $prefix$ver
    make install
    set_current_app_clean_strip_cd2 libseccomp $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "dav1d" ]; then
#nasm
  ver="1.5.4";
  if should_make dav1d $ver; then
    download_unpack_source https://code.videolan.org/videolan/dav1d/-/archive/$ver/dav1d-$ver.tar.bz2 dav1d dav1d-$ver 1
    meson setup build --prefix=/app/dav1d/$prefix$ver --libdir=lib
    create_app_in_tmp_and_link_it2 dav1d $prefix$ver
    meson install -C build
    cp COPYING /app/dav1d/$prefix$ver
    set_current_app_clean_strip_cd2 dav1d $prefix$ver 1
    create_dev_package2 dav1d $prefix$ver include lib/pkgconfig
    ln -s /app/dav1d/$prefix$ver/COPYING /app/dav1d-dev/$prefix$ver/COPYING
  fi
fi
#not used, probably not usefull outside NVidia
if [ "$package" == "fs" ] || [ "$package" == "egl-wayland" ]; then
#eglexternalplatform-dev
  ver="1.1.24";
  if should_make egl-wayland $ver; then
    download_unpack_source https://github.com/NVIDIA/egl-wayland/archive/refs/tags/1.1.24.tar.gz  egl-wayland egl-wayland-$ver 1
    PKG_CONFIG_PATH=/app/wayland-protocols/current/share/pkgconfig \
      meson setup build --prefix="/app/egl-wayland/current" --libdir=lib
    create_app_in_tmp_and_link_it egl-wayland $prefix$ver
    meson install -C build
    set_current_app_clean_strip_cd egl-wayland $prefix$ver 1
  fi
fi
#for compilation only?
if [ "$package" == "fs" ] || [ "$package" == "wayland-protocols" ]; then
  ver="1.49";
  if should_make wayland-protocols $ver; then
    download_unpack_source https://gitlab.freedesktop.org/wayland/wayland-protocols/-/releases/$ver/downloads/wayland-protocols-$ver.tar.xz \
        wayland-protocols wayland-protocols-$ver 1
    PKG_CONFIG_PATH=/app/wayland/current/lib/pkgconfig  meson setup -Dprefix=/app/wayland-protocols/$prefix$ver --buildtype release _build
    meson compile -C _build
    create_app_in_tmp_and_link_it2 wayland-protocols $prefix$ver
    meson install -C _build
    set_current_app_clean_strip_cd2 wayland-protocols $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "dbus" ]; then
  ver="1.16.2";
  if should_make dbus $ver; then
    download_unpack_source https://dbus.freedesktop.org/releases/dbus/dbus-1.16.2.tar.xz dbus dbus-$ver 1
    meson setup -Dprefix=/app/dbus/current --buildtype release -Dsystemd=disabled -Dsystemd_system_unitdir=/app/dbus/current/systemd/system \
       -Dsystemd_user_unitdir=/app/dbus/current/systemd/user -Dlibdir=lib build
    ninja -C build
    create_app_in_tmp_and_link_it dbus $prefix$ver
    ninja -C build install
    mkdir /app/dbus/current/service
    cp $curdir/in/dbus/service/dbus /app/dbus/current/service
    cd /app/dbus/current/var/run/dbus
    ln -s /run/dbus/system_bus_socket system_bus_socket
    set_current_app_clean_strip_cd dbus $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "gdk-pixbuf" ]; then
  ver="2.44.8";
  if should_make gdk-pixbuf $ver; then
    download_unpack_source https://gitlab.gnome.org/GNOME/gdk-pixbuf/-/archive/2.44.8/gdk-pixbuf-2.44.8.tar.bz2 gdk-pixbuf gdk-pixbuf-$ver 1
    PKG_CONFIG_PATH=/app/glycin/current/lib/pkgconfig    meson setup -Dprefix=/app/gdk-pixbuf/current -Dlibdir=lib _build -Dtests=false
    ninja -C _build
    create_app_in_tmp_and_link_it gdk-pixbuf $prefix$ver
    ninja -C _build install
    set_current_app_clean_strip_cd gdk-pixbuf $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "glycin" ]; then
#libheif-dev
#libjxl-dev
  ver="2.2.5";
#  ver="2.2.0";
  if should_make glycin $ver; then
    download_unpack_source https://gitlab.gnome.org/GNOME/glycin/-/archive/$ver/glycin-$ver.tar.bz2 glycin glycin-$ver 1
#sed -e "s/get_option('libglycin-gtk4')/(& or get_option('glycin-thumbnailer'))/" -i meson.build
    create_app_in_tmp_and_link_it glycin $prefix$ver
    mkdir _build
    cd _build
    PKG_CONFIG_PATH=/app/gobject-introspection/current/lib/pkgconfig      meson setup -Dprefix=/app/glycin/current -Dlibdir=lib \
       -Dbuildtype=release -Dlibglycin-gtk4=false -Dtests=false \
       -Dglycin-thumbnailer=false  -Dintrospection=false       ..
    ninja -v
    ninja -C . install
    set_current_app_clean_strip_cd glycin $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "gobject-introspection" ]; then
#rnc2rng*
  ver="1.86.0";
  if should_make gobject-introspection $ver; then
    download_unpack_source https://gitlab.gnome.org/GNOME/gobject-introspection/-/archive/1.86.0/gobject-introspection-1.86.0.tar.bz2 gobject-introspection gobject-introspection-$ver 1
    meson setup -Dprefix=/app/gobject-introspection/current -Dlibdir=lib -Dtests=false _build
    ninja -C _build
    create_app_in_tmp_and_link_it gobject-introspection $prefix$ver
    ninja -C _build install
    set_current_app_clean_strip_cd gobject-introspection $prefix$ver 1
  fi
fi
#not used
if [ "$package" == "fs" ] || [ "$package" == "apple_cursor" ]; then
  ver="2.0.1";
  if should_make apple_cursor $ver; then
    download_unpack_source https://github.com/ful1e5/apple_cursor/archive/refs/tags/v2.0.1.tar.gz apple_cursor apple_cursor-$ver 1
#    meson setup build --prefix="/app/sfwbar/current"
#    create_app_in_tmp_and_link_it sfwbar $prefix$ver
#    meson install -C build
#    set_current_app_clean_strip_cd sfwbar $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "xcursor-themes" ]; then
  ver="1.0.7";
  if should_make xcursor-themese $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/data/xcursor-themes-1.0.7.tar.xz xcursor-themes xcursor-themes-$ver 1
    ./configure --prefix=/app/xcursor-themes/current --exec-prefix=/app/xcursor-themes/current
    for fileentry in Makefile handhelds/Makefile redglass/Makefile whiteglass/Makefile; do
      sed -i "s/\/usr\/share\/icons/\/app\/xcursor-themes\/current\/icons/g" $fileentry
    done
    create_app_in_tmp_and_link_it xcursor-themes $prefix$ver
    make install
    set_current_app_clean_strip_cd xcursor-themes $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "sfwbar" ]; then
#gtk-layer-shell*
#libgtk-layer-shell*
  ver="1.0_beta17";
  if should_make sfwbar $ver; then
    download_unpack_source https://github.com/LBCrion/sfwbar/archive/refs/tags/v1.0_beta17.tar.gz sfwbar sfwbar-$ver 1
#    PKG_CONFIG_PATH=/app/libxkbcommon/current/lib/pkgconfig:/app/wayland-protocols/current/share/pkgconfig \
    meson setup build --prefix="/app/sfwbar/current"
    create_app_in_tmp_and_link_it sfwbar $prefix$ver
    meson install -C build
    set_current_app_clean_strip_cd sfwbar $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "waybar" ]; then
#not used anymore
#gtkmm-3.0
  ver="0.16.0";
  if should_make waybar $ver; then
    download_unpack_source https://github.com/Alexays/Waybar/archive/refs/tags/0.16.0.tar.gz  waybar Waybar-$ver 1
    PKG_CONFIG_PATH=/app/libxkbcommon/current/lib/pkgconfig:/app/wayland-protocols/current/share/pkgconfig \
      meson setup build --prefix="/app/waybar/current"
    create_app_in_tmp_and_link_it waybar $prefix$ver
    meson install -C build
    set_current_app_clean_strip_cd waybar $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "weston" ]; then
#  ver="15.0.2";
  ver="16.0.2";
  if should_make weston $ver; then
    download_unpack_source https://gitlab.freedesktop.org/wayland/weston/-/archive/$ver/weston-$ver.tar.bz2  weston weston-$ver 1
    PKG_CONFIG_PATH=/app/wayland-protocols/current/share/pkgconfig:/app/lua/current/lib/pkgconfig:/app/xcb-util-cursor-dev/current/lib/pkgconfig \
       meson setup -Dprefix=/app/weston/current --buildtype release \
            -Dlibdir=lib build -Dbackend-pipewire=false -Dbackend-rdp=false -Dbackend-vnc=false
    #-Dremoting=false -Dpipewire=false 
    ninja -C build
    create_app_in_tmp_and_link_it weston $prefix$ver
    ninja -C build install
    set_current_app_clean_strip_cd weston $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "wayward" ]; then
  ver="1.6.0";
  if should_make wayward $ver; then
    download_unpack_source https://github.com/varmd/wayward/archive/refs/tags/v1.6.0.tar.gz  wayward wayward-$ver 1
#    PKG_CONFIG_PATH=/app/wayland-protocols/current/share/pkgconfig:/app/lua/current/lib/pkgconfig:/app/xcb-util-cursor/current/lib/pkgconfig \
       meson setup -Dprefix=/app/wayward/current --buildtype release \
            -Dlibdir=lib build
    ninja -C build
    create_app_in_tmp_and_link_it wayward $prefix$ver
    ninja -C build install
    set_current_app_clean_strip_cd wayward $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "adwaita-icon-theme" ]; then
  ver="51.0";
  if should_make adwaita-icon-theme $ver; then
    download_unpack_source https://gitlab.gnome.org/GNOME/adwaita-icon-theme/-/archive/51.0/adwaita-icon-theme-51.0.tar.bz2 adwaita-icon-theme  adwaita-icon-theme-$ver 1
#    PKG_CONFIG_PATH=/app/wayland-protocols/current/share/pkgconfig:/app/lua/current/lib/pkgconfig:/app/xcb-util-cursor/current/lib/pkgconfig \
       meson setup -Ddatadir=/app/adwaita-icon-theme/current build
#--buildtype release \
#            -Dlibdir=lib build
#    ninja -C build
    create_app_in_tmp_and_link_it adwaita-icon-theme $prefix$ver
    ninja -C build install
    set_current_app_clean_strip_cd adwaita-icon-theme $prefix$ver 1
  fi
fi
#--------------------------------------------- sound ------------------------------------------
if [ "$package" == "fs" ] || [ "$package" == "alsa-lib" ]; then
  ver="1.2.16";
  if should_make alsa-lib $ver; then
    download_unpack_source https://www.alsa-project.org/files/pub/lib/alsa-lib-1.2.16.tar.bz2  alsa-lib alsa-lib-$ver 1
    ./configure --prefix=/app/alsa-lib/current
    create_app_in_tmp_and_link_it alsa-lib $prefix$ver
    make install
    set_current_app_clean_strip_cd alsa-lib $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "alsa-utils" ]; then
  ver="1.2.16";
  if should_make alsa-utils $ver; then
    download_unpack_source https://www.alsa-project.org/files/pub/utils/alsa-utils-$ver.tar.bz2 alsa-utils alsa-utils-$ver 1
    PKG_CONFIG_PATH=/app/alsa-lib/current/lib/pkgconfig \
      ./configure --prefix=/app/alsa-utils/$prefix$ver --exec-prefix=/app/alsa-utils/$prefix$ver --with-udev-rules-dir=/app/alsa-utils/$prefix$ver/udev \
         --with-alsa-prefix=/app/alsa-lib/current/lib --includedir=/app/alsa-lib/current/include \
         --with-alsa-inc-prefix=/app/alsa-lib/current/include --enable-alsatopology
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 alsa-utils $prefix$ver
    make install
    set_current_app_clean_strip_cd2 alsa-utils $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "alsa-tools" ]; then
  ver="1.2.15";
  if should_make alsa-tools $ver; then
    download_unpack_source https://www.alsa-project.org/files/pub/tools/alsa-tools-$ver.tar.bz2 alsa-tools alsa-tools-$ver 1
    ./configure --prefix=/app/alsa-tools/$prefix$ver --exec-tools=/app/alsa-tools/$prefix$ver 
#    create_app_in_tmp_and_link_it2 alsa-tools $prefix$ver
#    make install
#    set_current_app_clean_strip_cd2 alsa-tools $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "alsa-plugins" ]; then
  ver="1.2.12";
  if should_make alsa-plugins $ver; then
    download_unpack_source https://www.alsa-project.org/files/pub/plugins/alsa-plugins-$ver.tar.bz2 alsa-plugins alsa-plugins-$ver 1
    ./configure --prefix=/app/alsa-plugins/$prefix$ver --exec-prefix=/app/alsa-plugins/$prefix$ver
    create_app_in_tmp_and_link_it2 alsa-plugins $prefix$ver
    make install
    set_current_app_clean_strip_cd2 alsa-plugins $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "pipewire" ]; then
  ver="1.6.11";
  if should_make pipewire $ver; then
    download_unpack_source https://gitlab.freedesktop.org/pipewire/pipewire/-/archive/1.6.11/pipewire-1.6.11.tar.bz2  pipewire  pipewire-$ver 1
    meson setup -Dprefix=/app/pipewire/current --buildtype release -Dtests=disabled -Dlibdir=lib build \
      -Dudevrulesdir=/app/pipewire/current/udev -Ddbus=enabled -Dlibsystemd=disabled -Dlogind=disabled -Dselinux=disabled
    ninja -C build
    create_app_in_tmp_and_link_it pipewire $prefix$ver
    ninja -C build install
#fixme symlink to libjack.so.0
    cp $curdir/in/pipewire/* /app/pipewire/current
    rm /app/pipewire/current/lib/*.a
    set_current_app_clean_strip_cd pipewire $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "pulseaudio" ]; then
  ver="17.0";
  if should_make pulseaudio $ver; then
#libsndfile-dev
#libtdb-dev
#doxygen
    download_unpack_source https://freedesktop.org/software/pulseaudio/releases/pulseaudio-17.0.tar.xz  pulseaudio  pulseaudio-$ver 1
    meson setup -Dprefix=/app/pulseaudio/$prefix$ver --buildtype release build -Dbashcompletiondir=/app/pulseaudio/$prefix$ver/completion/bash \
      -Dudevrulesdir=/app/pulseaudio/$prefix$ver/udev -Dzshcompletiondir=/app/pulseaudio/$prefix$ver/completion/zsh \
      -Dlibdir=lib -Dsystemd=disabled
    ninja -C build
    create_app_in_tmp_and_link_it2 pulseaudio $prefix$ver
    ninja -C build install
    set_current_app_clean_strip_cd2 pulseaudio $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libsndfile" ]; then
  ver="1.2.2";
  if should_make libsndfile $ver; then
    download_unpack_source https://github.com/libsndfile/libsndfile/archive/refs/tags/$ver.tar.gz libsndfile libsndfile-$ver 1
    autoreconf -vif
    ./configure --prefix=/app/libsndfile/$prefix$ver
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libsndfile $prefix$ver
    make install
    remove_duplicates_cd /app/libsndfile/$prefix$ver/share/man/man1
    set_current_app_clean_strip_cd2 libsndfile $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "flac" ]; then
  ver="1.5.0";
  if should_make flac $ver; then
    download_unpack_source https://github.com/xiph/flac/releases/download/1.5.0/flac-1.5.0.tar.xz flac flac-$ver 1
    cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=ON
    cmake --build build
    create_app_in_tmp_and_link_it2 flac $prefix$ver
    cmake --install build --prefix /app/flac/$prefix$ver
    set_current_app_clean_strip_cd2 flac $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libvorbis" ]; then
  ver="1.3.7";
  if should_make libvorbis $ver; then
    download_unpack_source https://github.com/xiph/vorbis/releases/download/v1.3.7/libvorbis-1.3.7.tar.xz libvorbis libvorbis-$ver 1
    ./configure --prefix=/app/libvorbis/$prefix$ver
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libvorbis $prefix$ver
    make install
    rm /app/libvorbis/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 libvorbis $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "opus" ]; then
  ver="1.6.1";
  if should_make opus $ver; then
    download_unpack_source https://downloads.xiph.org/releases/opus/opus-$ver.tar.gz opus opus-$ver 1
    ./configure --prefix=/app/opus/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 opus $prefix$ver
    make install
#    rm /app/opus/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 opus $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "opusfile" ]; then
  ver="0.12";
  if should_make opusfile $ver; then
    download_unpack_source https://ftp.osuosl.org/pub/xiph/releases/opus/opusfile-0.12.tar.gz opusfile opusfile-$ver 1
    ./configure --prefix=/app/opusfile/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 opusfile $prefix$ver
    make install
#    rm /app/opus/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 opusfile $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "libogg" ]; then
  ver="1.3.6";
  if should_make libogg $ver; then
    download_unpack_source https://downloads.xiph.org/releases/ogg/libogg-1.3.6.tar.xz libogg libogg-$ver 1
    ./configure --prefix=/app/libogg/$prefix$ver
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 libogg $prefix$ver
    make install
    rm /app/libogg/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd2 libogg $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "sndio" ]; then
  ver="1.11.0";
  ver="1.10.0"; #used by sdl
  if should_make sndio $ver; then
    download_unpack_source https://sndio.org/sndio-$ver.tar.gz sndio sndio-$ver 1
    ./configure --prefix=/app/sndio/$prefix$ver
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 sndio $prefix$ver
    make install
    set_current_app_clean_strip_cd2 sndio $prefix$ver 1
  fi
fi
#---------------------------------- graphic stuff ---------------------------------------
if [ "$package" == "fs" ] || [ "$package" == "crispy-doom" ]; then
  ver="7.2";
  if should_make crispy-doom $ver; then
    download_unpack_source https://github.com/fabiangreffrath/crispy-doom/archive/refs/tags/crispy-doom-7.2.tar.gz crispy-doom crispy-doom-crispy-doom-$ver 1
PKG_CONFIG_PATH=/app/sdl/261123_2.32.10/lib/pkgconfig ./autogen.sh --disable-sdl2mixer  --disable-sdl2net
    ./configure --installprefix=/app/cripsy-doom/current --disable-sdl2mixer  --disable-sdl2net
    make -j$cpu_num
#    PKG_CONFIG_PATH=/app/wayland/current/lib/pkgconfig  meson setup -Dprefix=/app/wayland-protocols/current --buildtype release _build
#    meson compile -C _build
#    create_app_in_tmp_and_link_it wayland-protocols $prefix$ver
#    meson install -C _build
#    set_current_app_clean_strip_cd wayland-protocols $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "sdl" ]; then
  ver="2.32.10";
  if should_make sdl $ver; then
    install_host_deps "cmake ninja-build libasound2-dev libpulse-dev \
    libaudio-dev libfribidi-dev libjack-dev libsndio-dev libx11-dev libxext-dev \
    libxrandr-dev libxcursor-dev libxfixes-dev libxi-dev libxss-dev libxtst-dev \
    libxkbcommon-dev libdrm-dev libgbm-dev libgl1-mesa-dev libgles2-mesa-dev \
    libegl1-mesa-dev libdbus-1-dev libibus-1.0-dev libudev-dev libthai-dev libusb-1.0-0-dev"
#          --disable-video-x11 
#          --disable-libudev --disable-dbus 
    download_unpack_source https://github.com/libsdl-org/SDL/archive/refs/tags/release-2.32.10.tar.gz sdl SDL-release-$ver 1
    ./configure --disable-rpath --enable-video-directfb --enable-directfb-shared --enable-video-kmsdrm --enable-kmsdrm-shared \
          --enable-video-opengl --enable-video-opengles --enable-video-opengles1 --enable-video-opengles2 \
          --enable-video-wayland --enable-x11-shared --enable-wayland-shared \
          --prefix=/app/sdl/current --disable-static
    make -j$cpu_num
    create_app sdl $prefix$ver
    set_current_app sdl $prefix$ver 1
    make install
    cd test
    ./configure --prefix=/app/sdl/current --with-sdl-prefix=/app/sdl/current --libexecdir=/app/sdl/current
    make -j$cpu_num
    make install
    cd /app/sdl/current/installed-tests/SDL2
    mv * ..
    cd ..
    rm -r SDL2
    cd /app/sdl/current/include/SDL2
    mv * ..
    cd ..
    rm -r SDL2
    cd /app/sdl/current
    mv installed-tests tests
    rm /app/sdl/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd sdl $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "sdl3" ]; then
  ver="3.4.20";
  if should_make sdl $ver; then
    install_host_deps "cmake ninja-build libasound2-dev libpulse-dev \
    libaudio-dev libfribidi-dev libjack-dev libsndio-dev libx11-dev libxext-dev \
    libxrandr-dev libxcursor-dev libxfixes-dev libxi-dev libxss-dev libxtst-dev \
    libxkbcommon-dev libdrm-dev libgbm-dev libgl1-mesa-dev libgles2-mesa-dev \
    libegl1-mesa-dev libdbus-1-dev libibus-1.0-dev libudev-dev libthai-dev libusb-1.0-0-dev"
    download_unpack_source https://github.com/libsdl-org/SDL/releases/download/release-$ver/SDL3-$ver.tar.gz sdl SDL3-$ver 1
    #-DSDL_UNIX_CONSOLE_BUILD=ON 
    #-DSDL_DBUS=OFF 
    #-DSDL_LIBUDEV=OFF
    cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release \
       -DSDL_KMSDRM=ON \
       -DSDL_TESTS=ON -DSDL_TEST_LIBRARY=ON -DSDL_INSTALL_TESTS=ON \
       -DSDL_STATIC=OFF -DSDL_RPATH=OFF -DSDL_IBUS=OFF -DSDL_LIBTHAI=OFF \
       -DSDL_WAYLAND=ON -DSDL_OPENGL=ON -DSDL_OPENGLES=ON \
       -DSDL_X11=ON -DSDL_X11_XRANDR_DEFAULT=ON -DSDL_XINPUT=ON
    cmake --build build
    create_app sdl $prefix$ver
    cmake --install build --prefix $output/app/sdl/$prefix$ver
    cd /app/sdl/$prefix$ver
    mkdir installed-tests
    mv libexec/installed-tests/SDL3/* installed-tests
    mv installed-tests tests
    rm -r libexec
    rm /app/sdl/$prefix$ver/lib/*.a
    set_current_app_clean_strip_cd sdl $prefix$ver 1
  fi
fi
#--------------------------------- programming languages --------------------------------
if [ "$package" == "fs" ] || [ "$package" == "jdk" ]; then
  # >1GB during installation
  ver="25-ga";
  rel="25-ga";
  if should_make jdk $ver; then
    install_host_deps "autopoint openjdk-25-jdk libasound2-dev libcups2-dev libfontconfig1-dev libx11-dev libxext-dev libxrender-dev libxrandr-dev libxtst-dev libxt-dev"
    download_unpack_source https://github.com/openjdk/jdk/archive/refs/tags/jdk-$rel.tar.gz jdk jdk-jdk-$ver 1
    chmod a+x configure
    ./configure
    make clean
    make JOBS=$cpu_num images
    create_app jdk $prefix$ver
    rsync -a build/linux-x86_64-server-release/images/jdk/* $output/app/jdk/$prefix$ver
    set_current_app_clean_strip_cd jdk $prefix$ver 0
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "chezscheme" ]; then
  ver="10.4.1";
  if should_make chezscheme $ver; then
    download_unpack_source https://github.com/cisco/ChezScheme/releases/download/v$ver/csv$ver.tar.gz chezscheme csv$ver 1
    ./configure --installprefix=$output/app/chezscheme/$prefix$ver
    make -j$cpu_num
    create_app chezscheme $prefix$ver
    make install
    remove_duplicates_cd $output/app/chezscheme/$prefix$ver/lib/csv$ver/ta6le
    set_current_app_clean_strip_cd chezscheme $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "slang" ]; then
  ver="2.3.3";
  if should_make slang $ver; then
    download_unpack_source https://www.jedsoft.org/releases/slang/slang-$ver.tar.bz2 slang slang-$ver 1
    #in theory slang has got wrong terminal description and it would be enough to import correct file from ncurses...
    #cd src/terminfo
    #part of ncurses
    #infotocap /app/ncurses/current/share/terminfo/l/linux
    #infocmp linux
    #cd ..
    #...but Ubuntu doesn't seem to do anything special, see logs inside https://launchpad.net/ubuntu/+source/slang2
    ./configure --prefix=/app/slang/current #--with-terminfo= #aix4 b&w #--with-readline=gnu
    find * -name '*.c' -type f -exec bash -c 'sed -i "s/\/bin\/sh/\/app\/busybox\/current\/bin\/sh/g" {}' \;
    make all -j$cpu_num #RPATH=
    create_app slang $prefix$ver
    set_current_app slang $prefix$ver 1
    make install
    set_current_app_clean_strip_cd slang $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "vala" ]; then
#vala
  ver="0.56.19";
  if should_make vala $ver; then
    download_unpack_source https://gitlab.gnome.org/GNOME/vala/-/archive/$ver/vala-$ver.tar.bz2 vala vala-$ver 1
    ./autogen.sh
    PKG_CONFIG_PATH=/app/gobject-introspection/current/lib/pkgconfig:/app/graphviz/current/lib/pkgconfig \
        ./configure --prefix=/app/vala/$prefix$ver PACKAGE_VERSION=$ver
    make -j$cpu_num
    create_app_in_tmp_and_link_it2 vala $prefix$ver
    make install
    set_current_app_clean_strip_cd2 vala $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "python" ]; then
#  ver="3.15.0";
  ver="3.14.0";
  if should_make python $ver; then
    download_unpack_source https://github.com/python/cpython/archive/refs/tags/v$ver.tar.gz cpython cpython-$ver 1
    ./configure --prefix=/app/python/current --enable-shared
    make all -j$cpu_num
    create_app_in_tmp_and_link_it python $prefix$ver
    make install
    set_current_app_clean_strip_cd python $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "ruby" ]; then
#current
  ver="4.0.10";
#libyaml-dev
  if should_make ruby $ver; then
    download_unpack_source https://cache.ruby-lang.org/pub/ruby/4.0/ruby-$ver.tar.gz ruby ruby-$ver 1
    ./configure --prefix=/app/ruby/current --enable-rpath --disable-install-static-library
    make -j$cpu_num
    create_app_in_tmp_and_link_it ruby $prefix$ver
    make install
    set_current_app_clean_strip_cd ruby $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "perl" ]; then
  ver="5.44.0";
  if should_make perl $ver; then
    download_unpack_source https://www.cpan.org/src/5.0/perl-$ver.tar.gz perl perl-$ver 1
    ./Configure -d -Dprefix=/app/perl/current -e
    make -j$cpu_num
    create_app_in_tmp_and_link_it perl $prefix$ver
    ./perl -Ilib -I. installperl --destdir=/
    remove_duplicates_cd /tmp/installit/bin
    set_current_app_clean_strip_cd perl $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "node" ]; then
  ver="26.10.0";
  if should_make node $ver; then
    download_unpack_source https://github.com/nodejs/node/archive/refs/tags/v26.10.0.tar.gz node node-$ver 1
    ./configure --prefix=$output/app/node/$prefix$ver --ninja
    make all -j$cpu_num
    create_app node $prefix$ver
    make install
    set_current_app_clean_strip_cd node $prefix$ver 1
  fi
fi
if [ "$package" == "fs2" ] || [ "$package" == "php" ]; then
#work in progress
#libsqlite3-dev
  ver="8.5.11";
  if should_make php $ver; then
    install_host_deps "re2c"
    download_unpack_source https://github.com/php/php-src/archive/refs/tags/php-8.5.11.tar.gz php php-src-php-$ver 1
    autoconf
    ./configure --prefix=/app/php/current
    make all -j$cpu_num
    create_app_in_tmp_and_link_it php $prefix$ver
    make install
#    set_current_app_clean_strip_cd php $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "v" ]; then
#work in progress
  ver="0.5.2";
  if should_make v $ver; then
     [ -d /tmp/doit/v ] || mkdir /tmp/doit/v
      cd /tmp/doit
     git clone https://github.com/vlang/v.git
     cd v
    make -j$cpu_num
    create_app_in_tmp_and_link_it v $prefix$ver
    cp v /tmp/installit
#    set_current_app_clean_strip_cd v $prefix$ver 1
  fi
fi
if [ "$package" == "fs2" ] || [ "$package" == "fpc" ]; then
#Free Pascal Compiler
#work in progress
  ver="3.2.2";
  if should_make fpc $ver; then
    download_unpack_source http://downloads.freepascal.org/fpc/dist/3.2.2/source/fpc-3.2.2.source.tar.gz fpc fpc-$ver 1
#    autoconf
#    ./configure --prefix=$output/app/v/$prefix$ver
#    make all -j$cpu_num
#    create_app v $prefix$ver
#    make install
#    set_current_app_clean_strip_cd php $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "lua" ]; then
  ver="5.5.0";
  ver="5.4.0";
#fixme
  if should_make lua $ver; then
    download_unpack_source https://www.lua.org/ftp/lua-$ver.tar.gz lua lua-$ver 1
    make linux
    create_app lua $prefix$ver
    make install INSTALL_TOP=/app/lua/$prefix$ver
    mkdir /app/lua/current/lib/pkgconfig
    cp $curdir/in/lua/lua54.pc /app/lua/current/lib/pkgconfig
    cp $curdir/in/lua/lua54.pc /app/lua/current/lib/pkgconfig/lua.pc
    set_current_app_clean_strip_cd lua $prefix$ver 1
    mkdir /tmp/doit
    cd /tmp/doit
    download_unpack_source https://sourceforge.net/projects/luabinaries/files/$ver/Docs%20and%20Sources/lua-${ver}_Sources.tar.gz/download lua$ver lua54 1
    cd src
    make -f Makefile.tecmake
    cp ../lib/Linux612_64/*.so /app/lua/$prefix$ver/lib
    cp ../lib/Linux612_64/*.a /app/lua/$prefix$ver/lib
  fi
fi
# ---------------------------- compiling and dev tools -------------------------------
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "asciidoctor" ]; then
  ver="2.0.26";
  if should_make asciidoctor $ver; then
    download_unpack_source https://github.com/asciidoctor/asciidoctor/archive/refs/tags/v$ver.tar.gz asciidoctor asciidoctor-$ver 1
    create_app asciidoctor $prefix$ver
    set_current_app asciidoctor $prefix$ver 1
    rsync -a bin/ /app/asciidoctor/$prefix$ver/bin
    rsync -a lib/ /app/asciidoctor/$prefix$ver/lib
    rsync -a man/ /app/asciidoctor/$prefix$ver/man1
    rm /app/asciidoctor/$prefix$ver/man1/*.adoc
    set_current_app_clean_strip_cd asciidoctor $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "pkg-config" ]; then
  ver="0.29.2";
  if should_make pkg-config $ver; then
    download_unpack_source https://pkgconfig.freedesktop.org/releases/pkg-config-$ver.tar.gz pkg-config pkg-config-$ver 1
    ./configure --prefix=/app/pkg-config/$prefix$ver
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 pkg-config $prefix$ver
    make install
    remove_duplicates_cd /app/pkg-config/$prefix$ver/bin
    set_current_app_clean_strip_cd2 pkg-config $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "bison" ]; then
  ver="3.8";
  if should_make bison $ver; then
    download_unpack_source https://ftp.gnu.org/gnu/bison/bison-$ver.tar.xz bison bison-$ver 1
    ./configure --prefix=/app/bison/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 bison $prefix$ver
    make install
    rm -r -f /app/bison/$prefix$ver/lib # only one a file, disable-static doesn't work?
    set_current_app_clean_strip_cd2 bison $prefix$ver 1
#    create_dev_package2 efivar $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "flex" ]; then
  ver="2.7.14";
  if should_make flex $ver; then
    download_unpack_source https://github.com/westes/flex/archive/refs/tags/v$ver.tar.gz flex flex-$ver 1
    ./autogen.sh
    ./configure --prefix=/app/flex/$prefix$ver --disable-static
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 flex $prefix$ver
    make install
    rm /app/flex/$prefix$ver/lib/*.a # disable-static doesn't work?
    mv /app/flex/$prefix$ver/share/doc/flex/COPYING /app/flex/$prefix$ver
    set_current_app_clean_strip_cd2 flex $prefix$ver 1
#    create_dev_package2 efivar $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "ninja" ]; then
  ver="1.13.2";
  if should_make ninja $ver; then
    download_unpack_source https://github.com/ninja-build/ninja/archive/refs/tags/v$ver.tar.gz ninja ninja-$ver 1
    cmake -S . -B build -DBUILD_TESTING=OFF
    cmake --build build
    create_app_in_tmp_and_link_it2 ninja $prefix$ver
    cmake --install build --prefix /app/ninja/$prefix$ver
    set_current_app_clean_strip_cd2 ninja $prefix$ver 1
#    ./autogen.sh
#    ./configure --prefix=/app/flex/$prefix$ver --disable-static
#    make all -j$cpu_num
#    create_app_in_tmp_and_link_it2 flex $prefix$ver
#    make install
#    mv /app/flex/$prefix$ver/share/doc/flex/COPYING /app/flex/$prefix$ver
#    create_dev_package2 efivar $prefix$ver include lib/pkgconfig share/man/man3
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "meson" ]; then
  ver="1.12.1";
  if should_make meson $ver; then
    download_unpack_source https://github.com/mesonbuild/meson/archive/refs/tags/$ver.tar.gz meson meson-$ver 1
    ./packaging/create_zipapp.py --outfile meson.pyz --interpreter '/usr/bin/env python3' .
    create_app meson $prefix$ver
    cp meson.pyz /app/meson/$prefix$ver
    set_current_app_clean_strip_cd meson $prefix$ver
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "hwdata" ]; then
  ver="0.414";
  if should_make hwdata $ver; then
    download_unpack_source https://github.com/vcrhonek/hwdata/archive/refs/tags/v$ver.tar.gz hwdata hwdata-$ver 1
    ./configure --prefix=/app/hwdata/$prefix$ver
    create_app_in_tmp_and_link_it2 hwdata $prefix$ver
    make install
    set_current_app_clean_strip_cd2 hwdata $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "make" ]; then
  ver="4.4.1";
  if should_make make $ver; then
    download_unpack_source https://ftp.gnu.org/gnu/make/make-4.4.1.tar.gz  make  make-$ver 1
    ./configure --prefix=/app/make/current
    make -j$cpu_num
    create_app_in_tmp_and_link_it make $prefix$ver
    make install
    set_current_app_clean_strip_cd make $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "cmake" ]; then
  ver="4.5.0";
  if should_make cmake $ver; then
    download_unpack_source https://github.com/Kitware/CMake/releases/download/v4.5.0/cmake-4.5.0.tar.gz cmake  cmake-$ver 1
    ./configure --prefix=/app/cmake/current
    make -j$cpu_num
    create_app_in_tmp_and_link_it cmake $prefix$ver
    make install
#there are multiple licenses
#    rm /app/cmake/current/doc/cmake-4.5/LICENSE.rst
    set_current_app_clean_strip_cd cmake $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "git" ]; then
  ver="2.55.0";
  if should_make git $ver; then
    install_host_deps "gettext asciidoc docbook2x"
    download_unpack_source https://www.kernel.org/pub/software/scm/git/git-$ver.tar.xz git git-$ver 1
    ./configure
    make -j$cpu_num all doc info NO_RUST=1
    create_app git $prefix$ver
    set_current_app git $prefix$ver 1
    make prefix=/app/git/current install install-doc install-html install-info NO_RUST=1
    set_current_app_clean_strip_cd git $prefix$ver 1
    remove_duplicates_cd $output/app/git/$prefix$ver/bin
    remove_duplicates_cd $output/app/git/$prefix$ver/libexec/git-core
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "tecmake" ]; then
  ver="4.20";
  if should_make tecmake $ver; then
    download_unpack_source https://www.tecgraf.puc-rio.br/tecmake/download/tecmake.tar.gz tecmake . 1
    create_app tecmake $prefix$ver
    cp * /app/tecmake/$prefix$ver
    set_current_app_clean_strip_cd tecmake $prefix$ver 1
  fi
fi
# ---------------------------- experiments -----------------------------
if [ "$package" == "fs" ] || [ "$package" == "xf86-input-libinput" ]; then
  ver="1.5.0";
  if should_make xf86-input-libinput $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/driver/xf86-input-libinput-$ver.tar.xz xf86-input-libinput xf86-input-libinput-$ver 1
    PKG_CONFIG_PATH=/app/xlibre-xserver/current/lib/pkgconfig    ./configure --prefix=/app/xf86-input-libinput/current
    make -j$cpu_num
    create_app_in_tmp_and_link_it xf86-input-libinput $prefix$ver
    make install
    set_current_app_clean_strip_cd xf86-input-libinput $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "xf86-input-synaptics" ]; then
  ver="1.10.0";
  if should_make xf86-input-synaptics $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/driver/xf86-input-synaptics-$ver.tar.xz xf86-input-synaptics xf86-input-synaptics-$ver 1
    PKG_CONFIG_PATH=/app/xlibre-xserver/current/lib/pkgconfig    ./configure --prefix=/app/xf86-input-synaptics/current
    make -j$cpu_num
    create_app_in_tmp_and_link_it xf86-input-synaptics $prefix$ver
    make install
    set_current_app_clean_strip_cd xf86-input-synaptics $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "xf86-input-vmmouse" ]; then
  ver="13.2.0";
  if should_make xf86-input-vmmouse $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/driver/xf86-input-vmmouse-$ver.tar.xz xf86-input-vmmouse xf86-input-vmmouse-$ver 1
    PKG_CONFIG_PATH=/app/xlibre-xserver/current/lib/pkgconfig    ./configure --prefix=/app/xf86-input-vmmouse/current
    make -j$cpu_num
    create_app_in_tmp_and_link_it xf86-input-vmmouse $prefix$ver
    make install
    set_current_app_clean_strip_cd xf86-input-vmmouse $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "xf86-input-mouse" ]; then
  #configure: error: This is not the mouse driver you are looking for. Use evdev or libinput.
  ver="2.0.0";
  if should_make xf86-input-mouse $ver; then
    download_unpack_source https://xorg.freedesktop.org/archive/individual/driver/xf86-input-mouse-$ver.tar.xz xf86-input-mouse xf86-input-mouse-$ver 1
    PKG_CONFIG_PATH=/app/xlibre-xserver/current/lib/pkgconfig    ./configure --prefix=/app/xf86-input-mouse/current
    make -j$cpu_num
    create_app_in_tmp_and_link_it xf86-input-mouse $prefix$ver
    make install
    set_current_app_clean_strip_cd xf86-input-mouse $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "volk" ]; then
  ver="1.4.350";
  if should_make volk $ver; then
    download_unpack_source https://github.com/zeux/volk/archive/refs/tags/$ver.tar.gz volk volk-$ver 1
    cmake -D CMAKE_BUILD_TYPE=Release -DVOLK_INSTALL=ON \
      -D CMAKE_INSTALL_PREFIX=/app/volk/current \
      -D CMAKE_SKIP_INSTALL_RPATH=ON .
    make -j$cpu_num
    create_app_in_tmp_and_link_it volk $prefix$ver
    make install
    set_current_app_clean_strip_cd volk $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "kitty" ]; then
#golang-go
  ver="0.49.2";
  if should_make kitty $ver; then
    download_unpack_source https://github.com/kovidgoyal/kitty/archive/refs/tags/v0.49.2.tar.gz kitty kitty-$ver 1
    ./dev.sh build
    create_app kitty $prefix$ver
    mkdir /app/kitty/$prefix$ver/bin
    cp kitty/launcher/kitty /app/kitty/$prefix$ver/bin
    set_current_app_clean_strip_cd kitty $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "autoconf" ]; then
  ver="2.73";
  if should_make autoconf $ver; then
    download_unpack_source https://ftp.gnu.org/gnu/autoconf/autoconf-2.73.tar.xz autoconf autoconf-$ver 1
    ./configure --prefix=/app/autoconf/$prefix$ver
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 autoconf $prefix$ver
    make install
    set_current_app_clean_strip_cd2 autoconf $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "automake" ]; then
  ver="1.18";
  if should_make automake $ver; then
    download_unpack_source https://ftp.gnu.org/gnu/automake/automake-$ver.tar.xz automake automake-$ver 1
    ./configure --prefix=/app/automake/$prefix$ver
    make all -j$cpu_num
    create_app_in_tmp_and_link_it2 automake $prefix$ver
    make install
    remove_duplicates_cd /app/automake/$prefix$ver/bin
    rm /app/automake/$prefix$ver/share/automake-$ver/COPYING
    set_current_app_clean_strip_cd2 automake $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "xorriso" ]; then
  ver="1.5.8";
  if should_make xorriso $ver; then
    download_unpack_source https://www.gnu.org/software/xorriso/xorriso-$ver.pl02.tar.gz xorriso xorriso-$ver 1
    mkdir $out/xorriso/xorriso-$ver-build
    cd $out/xorriso/xorisso-$ver-build
    ../xorriso-$ver/configure --prefix=$output/app/xorriso/$prefix$ver
    make -j$cpu_num
    create_app xorriso $prefix$ver
    make install
    set_current_app_clean_strip_cd xorriso $prefix$ver 1
  fi
fi
if [ "$package" == "fs2" ] || [ "$package" == "fsmin2" ] || [ "$package" == "mcnosandbox" ]; then
  ver="4.8.33";
  if should_make mc $ver; then
    if [ ! -d "/app" ]; then
      echo "MC is exception. You need link from /app to the PLLINUX /app. This will be removed in the future"
      cd /
      sudo ln -s $output/app app
      cd $curdir
    fi
    install_host_deps "libglib2.0-dev libslang2-dev libgpm-dev"
    download_unpack_source https://ftp.osuosl.org/pub/midnightcommander/mc-$ver.tar.xz mc mc-$ver 1

    # prefix value is later put into installed and binary files, which makes installation sometimes problematic
    # there were different options tried (even changing string in all files, but... it was not possible in binaries)
#    pwdd=$(pwd)
#    pwdd=${pwdd//\//\\/}
#    newcmd="s/$pwdd\/..\/..\/..\/app\/mc\/$prefix$ver/\/app\/mc\/$prefix$ver/g"
#    find ../../../app/$packagename/$prefix$ver -name "*.sh" -exec bash -c "echo \"executing on {}\" && sed -i \"$newcmd\" {}" \;
#    find ../../../app/$packagename/$prefix$ver -name "*.csh" -exec bash -c "echo \"executing on {}\" && sed -i \"$newcmd\" {}" \;
#--exec-prefix=$(pwd)/../../../app/mc/$prefix$ver
#--prefix=$(pwd)/../../../app/mc/$prefix$ver --exec-prefix=/usr/mc
#--prefix=/usr/mc 
#--exec-prefix=/usr/mc
#--prefix=/app/mc/$prefix$ver
# sandbox would be clean solution, but for now I have gcc crash
#    mkdir $(pwd)/../../../app/mc/$prefix$ver/bin
#    mkdir $(pwd)/../../../app/mc/$prefix$ver/sbin
#    mkdir $(pwd)/../../../app/mc/$prefix$ver/etc
#    mkdir $(pwd)/../../../app/mc/$prefix$ver/usr
#    bwrap --ro-bind /bin bin \
#          --ro-bind /sbin sbin \
#          --dev /dev \
#          --bind $(pwd)/../../../app/mc/$prefix$ver/etc etc \
#          --bind $(pwd)/../../../app/mc/$prefix$ver/usr usr/mc \
#          --ro-bind /usr/lib usr/lib \
#          --ro-bind /usr/bin usr/bin \
#          --ro-bind /usr/sbin usr/sbin \
#          --ro-bind /lib lib \
#          --ro-bind /lib64 lib64 \
#          --bind . src \
#          --chdir /src \
#          --tmpfs /tmp \
#          /usr/bin/make install
    ./configure --disable-vfs -without-gpm-mouse --prefix=/app/mc/$prefix$ver --exec-prefix=/app/mc/$prefix$ver --bindir=/app/mc/$prefix$ver/bin
    make all -j$cpu_num
    # need to install to /app/mc/current
    create_app mc $prefix$ver
#    cd /app/mcnosandbox
#    rm current
#    ln -s $prefix$ver current
#    cd $out/mc/mc-$ver
    make install
#    cd $output/app/mcnosandbox/$prefix$ver/bin
#    ln -s /app/bash/current/bin/bash bash
#    ln -s /app/busybox/current/bin/sh sh
#    cd $output/app/mc/$prefix$ver
#    mkdir usr
#    cd usr
#    mkdir share
#    cd share
#    ln -s /app/ncurses/current/share/terminfo terminfo
#    cp $curdir/in/mc/mc $output/app/mcnosandbox/$prefix$ver
#    set_current_app_clean_strip_cd mcnosandbox $prefix$ver 1
  fi
fi
#
# musl libc
#
#if [ "$package" == "fs2" ] || [ "$package" == "pciids" ]; then
  # https://pci-ids.ucw.cz/
  # could be used by pciutils, they have own version inside
#  ver="20260815";
#  if should_make pciids $ver; then
#    download_unpack_source https://pci-ids.ucw.cz/v2.2/pci.ids.xz pci.ids.$ver pci.ids 1
#    create_app pciids $prefix$ver
#    cd $curdir
#    cp download/pci.ids.$ver-pci.ids.xz $output/app/pciids/$prefix$ver
#    set_current_app_clean_strip_cd pciids $prefix$ver 1
#  fi
#fi
#if [ "$package" == "fs2" ] || [ "$package" == "man-db" ]; then
  #we don't need it in this moment? groff enough?
  #work in progress
#  ver="2.13.1";
#  if should_make man-db $ver; then
#    install_host_deps "autopoint libpipeline-dev"
#    download_unpack_source https://gitlab.com/man-db/man-db/-/archive/$ver/man-db-$ver.tar.bz2 man-db man-db-$ver 1
#    ./bootstrap
#    ./configure --prefix=$output/app/man-db/$prefix$ver
#    make -j$cpu_num
#    create_app man-db $prefix$ver
#    make install
#    set_current_app_clean_strip_cd man-db $prefix$ver 1
#  fi
#fi
#if [ "$package" == "fs2" ] || [ "$package" == "syslog-ng" ]; then
#  ver="4.12.0";
#  if should_make syslog-ng $ver; then
#    download_unpack_source https://github.com/syslog-ng/syslog-ng/releases/download/syslog-ng-$ver/syslog-ng-$ver.tar.gz syslog-ng syslog-ng-$ver 1
#    mkdir $out/syslog-ng/syslog-ng-$ver-build
#    cd $out/syslog-ng/syslog-ng-$ver-build
#    ../syslog-ng-$ver/configure --prefix=$output/app/syslog-ng/$prefix$ver
#    make -j$cpu_num
#    create_app syslog-ng $prefix$ver
#    make install
#    set_current_app_clean_strip_cd syslog-ng $prefix$ver 1
#  fi
#fi
#if [ "$package" == "fs2" ] || [ "$package" == "eudev" ]; then
#  ver="3.2.15";
#  if should_make eudev $ver; then
#    download_unpack_source https://github.com/eudev-project/eudev/archive/refs/tags/v$ver.tar.gz eudev eudev-$ver 1
#    install_host_deps "gperf"
#    ./autogen.sh
#    ./configure --prefix=$output/app/eudev/$prefix$ver
#    make -j$cpu_num
#    create_app eudev $prefix$ver
#    make install
#    set_current_app_clean_strip_cd eudev $prefix$ver 1
#  fi
#fi
#if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "libgbm" ]; then
#this is extraction. should we use mesa implementation?
 # ver="1.0.9";
#  if should_make libgbm $ver; then
#    download_unpack_source https://github.com/glfs-book/libgbm/archive/refs/tags/1.0.9.tar.gz libgbm libgbm-$ver 1
#    meson setup -Dprefix=/app/libgbm/current _build -Dlibdir=lib
#    meson compile -C _build
#    create_app libgbm $prefix$ver
#    set_current_app libgbm $prefix$ver 1
#    meson install -C _build
#    set_current_app_clean_strip_cd libgbm $prefix$ver 1
#  fi
#fi
#if [ "$package" == "fs" ] || [ "$package" == "fsmin" ] || [ "$package" == "linuxfb" ]; then
#  ver="1";
#  if should_make linuxfb $ver; then
#    download_unpack_source https://github.com/roddehugo/linuxfb/archive/refs/heads/master.zip linuxfb linuxfb-master 1
#    make -j$cpu_num
#    create_app linuxfb $prefix$ver
#    for fileentry in fbinfo fbmmap vconsole; do
#      cp $fileentry $output/app/linuxfb/$prefix$ver
#    done
#    set_current_app_clean_strip_cd linuxfb $prefix$ver 1
#  fi
#fi
#if [ "$package" == "fs" ] || [ "$package" == "grub-dejavu-fonts" ]; then
#  ver="2.37";
#  if should_make grub-dejavu-fonts $ver; then
#    download_unpack_source https://github.com/dejavu-fonts/dejavu-fonts/releases/download/version_2_37/dejavu-fonts-ttf-2.37.tar.bz2 dejavu-fonts dejavu-fonts-ttf-$ver 1
#    create_app grub-dejavu-fonts $prefix$ver
#    cd ttf
#    grub-mkfont -s 16 -o $output/app/grub-dejavu-fonts/$prefix$ver/DejaVuSansMono.pf2 DejaVuSansMono.ttf
#    grub-mkfont -s 16 -o $output/app/grub-dejavu-fonts/$prefix$ver/DejaVuSans.pf2 DejaVuSans.ttf
#    set_current_app_clean_strip_cd grub-dejavu-fonts $prefix$ver 0
#  fi
#fi
#----------------------------------------- Wayland stuff - Hyprland -------------------------
if [ "$package" == "fs" ] || [ "$package" == "hyprcursor" ]; then
#libcairo-dev libzip-dev libtomlplusplus-dev librsvg2-dev
  ver="0.1.13";
  if should_make hyprcursor $ver; then
    download_unpack_source https://github.com/hyprwm/hyprcursor/archive/refs/tags/v0.1.13.tar.gz hyprcursor hyprcursor-$ver 1
    cmake --no-warn-unused-cli -DCMAKE_BUILD_TYPE:STRING=Release -DCMAKE_INSTALL_PREFIX:PATH=/app/hyprcursor/current \
      -DBUILD_TESTS=OFF \
      -D CMAKE_PREFIX_PATH="/app/hyprlang/current;/app/hyprutils/current" \
      -S . -B ./build -G Ninja
    cd build
    ln -s /app/hyprutils/current/lib/libhyprutils.so.13 .
    cd ..
    cmake --build ./build --config Release --target all -j$cpu_num
    create_app_in_tmp_and_link_it hyprcursor $prefix$ver
    cmake --install build
    set_current_app_clean_strip_cd hyprcursor $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "hyprwayland-scanner" ]; then
  ver="0.4.6";
  if should_make hyprwayland-scanner $ver; then
    #libpugixml-dev
    download_unpack_source https://github.com/hyprwm/hyprwayland-scanner/archive/refs/tags/v$ver.tar.gz hyprwayland hyprwayland-scanner-$ver 1
    cmake -DCMAKE_INSTALL_PREFIX=/app/hyprwayland-scanner/current -B build
    cmake --build build -j $cpu_num
    create_app_in_tmp_and_link_it hyprwayland-scanner $prefix$ver
    cmake --install build
    set_current_app_clean_strip_cd hyprwayland-scanner $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "hyprutils" ]; then
  ver="0.14.2";
  if should_make hyprutils $ver; then
    download_unpack_source https://github.com/hyprwm/hyprutils/archive/refs/tags/v$ver.tar.gz hyprutils hyprutils-$ver 1
    cmake --no-warn-unused-cli -DCMAKE_BUILD_TYPE:STRING=Release -DCMAKE_INSTALL_PREFIX:PATH=/app/hyprutils/current -S . -B ./build
    cmake --build ./build --config Release --target all -j $cpu_num
    create_app_in_tmp_and_link_it hyprutils $prefix$ver
    cmake --install build
    set_current_app_clean_strip_cd hyprutils $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "hyprwire" ]; then
#  ver="0.3.1";
#cannot be compiled ?https://github.com/hyprwm/hyprwire/issues/20
#append_range with insert like in Debian?
# todo: add files from in : https://en.cppreference.com/cpp/container/vector/append_range
#some ideas from https://github.com/ironexperiment/Hyprland-on-debian-trixie/blob/main/patches/hyprwire-append_range-gcc14-compat.patch
  ver="0.3.0";
  if should_make hyprwire $ver; then
    download_unpack_source https://github.com/hyprwm/hyprwire/archive/refs/tags/v$ver.tar.gz hyprwire hyprwire-$ver 1
    cmake   -B build      -D CMAKE_PREFIX_PATH="/app/hyprutils/current" -DCMAKE_INSTALL_PREFIX:PATH=/app/hyprwire/current -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF
#fixme - change sed -r with sed -i
    find * \
        -name '*.cpp' \
        -type f -exec bash -c 'echo "{}" && cat "{}" | sed -r "s/(.*).append_range\((.*)\)(.*)/{auto\&\& _r = \2; \1\.insert(\1\.end\(\), _r\.begin\(\), _r\.end\(\)); }/" > "{}.2" && rm {} && mv {}.2 {} ' \;
    cmake --build build  -j$cpu_num
    create_app_in_tmp_and_link_it hyprwire $prefix$ver
    cmake --install build
    set_current_app_clean_strip_cd hyprwire $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "hyprlang" ]; then
  ver="0.6.8";
  if should_make hyprlang $ver; then
    download_unpack_source https://github.com/hyprwm/hyprlang/archive/refs/tags/v0.6.8.tar.gz hyprlang hyprlang-$ver 1
    cmake -DCMAKE_BUILD_TYPE:STRING=Release -DCMAKE_INSTALL_PREFIX:PATH=/app/hyprlang/current \
      -D CMAKE_PREFIX_PATH="/app/hyprutils/current" \
      -S . -B ./build
    create_app_in_tmp_and_link_it hyprlang $prefix$ver
    cmake --build ./build --config Release --target all -j$cpu_num
    create_app_in_tmp_and_link_it hyprlang $prefix$ver
    cmake --install build
    set_current_app_clean_strip_cd hyprlang $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "aquamarine" ]; then
  #libseat-dev libinput-dev libdisplay-info-dev hwdata libpixman-1-dev
  ver="0.15.1";
  if should_make aquamarine $ver; then
    download_unpack_source https://github.com/hyprwm/aquamarine/archive/refs/tags/v0.15.1.tar.gz aquamarine aquamarine-$ver 1
    PATH=$PATH:/app/hyprwayland-scanner/current/bin && cmake --no-warn-unused-cli \
      -DCMAKE_BUILD_TYPE:STRING=Release -DCMAKE_INSTALL_PREFIX:PATH=/app/aquamarine/current \
      -D CMAKE_PREFIX_PATH="/app/hyprutils/current;/app/hyprwayland-scanner/current" \
      -S . -B ./build
    cmake --build ./build --config Release --target all -j$cpu_num
    create_app_in_tmp_and_link_it aquamarine $prefix$ver
    cmake --install build
    set_current_app_clean_strip_cd aquamarine $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "hyprgraphics" ]; then
  ver="0.5.1";
#libmagic-dev
  if should_make hyprgraphics $ver; then
    download_unpack_source https://github.com/hyprwm/hyprgraphics/archive/refs/tags/v0.5.1.tar.gz hyprgraphics hyprgraphics-$ver 1
    cmake -DCMAKE_BUILD_TYPE:STRING=Release -DCMAKE_INSTALL_PREFIX:PATH=/app/hyprgraphics/current \
      -S . -B ./build \
      -D CMAKE_PREFIX_PATH="/app/hyprutils/current"
    create_app_in_tmp_and_link_it hyprgraphics $prefix$ver
    cmake --build ./build --config Release --target all -j$cpu_num
    create_app_in_tmp_and_link_it hyprgraphics $prefix$ver
    cmake --install build
    set_current_app_clean_strip_cd hyprgraphics $prefix$ver 1
  fi
fi
# ----------------------------------- other Wayland libs ----------------------------
if [ "$package" == "fs" ] || [ "$package" == "graphviz" ]; then
  ver="16.1.0";
  if should_make graphviz $ver; then
    download_unpack_source https://gitlab.com/api/v4/projects/4207231/packages/generic/graphviz-releases/16.1.0/graphviz-16.1.0.tar.xz graphviz graphviz-$ver 1
        ./configure --prefix=/app/graphviz/current
    make -j$cpu_num
    create_app_in_tmp_and_link_it graphviz $prefix$ver
    make install
    set_current_app_clean_strip_cd graphviz $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "yyjson" ]; then
  ver="0.13.0";
  if should_make yyjson $ver; then
    download_unpack_source https://github.com/ibireme/yyjson/archive/refs/tags/0.13.0.tar.gz yyjson yyjson-$ver 1
    cmake -DCMAKE_BUILD_TYPE:STRING=Release -DCMAKE_INSTALL_PREFIX:PATH=/app/yyjson/current \
      -DBUILD_SHARED_LIBS=true -S . -B ./build 
    create_app_in_tmp_and_link_it yyjson $prefix$ver
    cmake --build ./build --config Release --target all -j$cpu_num
    create_app_in_tmp_and_link_it yyjson $prefix$ver
    cmake --install build
    set_current_app_clean_strip_cd yyjson $prefix$ver 1
  fi
fi
# ------------------------------------ Wayland composers - main apps -------------------------
if [ "$package" == "fs" ] || [ "$package" == "sway" ]; then
  ver="1.12";
  if should_make sway $ver; then
    download_unpack_source https://github.com/swaywm/sway/archive/refs/tags/1.12.tar.gz  sway sway-$ver 1
    PKG_CONFIG_PATH=/app/wlroots/current/lib/pkgconfig:/app/wayland/current/lib/pkgconfig:/app/libdrm/current/lib/pkgconfig:/app/libxkbcommon/current/lib/pkgconfig \
       meson setup -Dprefix=/app/sway/current --buildtype release \
             -Dsd-bus-provider=libelogind \
            -Dlibdir=lib build
    ninja -C build
    create_app_in_tmp_and_link_it sway $prefix$ver
    ninja -C build install
    set_current_app_clean_strip_cd sway $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "woodland" ]; then
#libgdk-pixbuf-2.0
#libstb-dev
#libwlroots-0.18-dev
  ver="2.1.1";
  if should_make woodland $ver; then
    download_unpack_source https://github.com/DiogenesN/woodland/archive/refs/tags/v2.1.1.tar.gz woodland woodland-$ver 1
    chmod +x ./configure
    PREFIX=/app/woodland/current ./configure
    make -j$cpu_num
    create_app_in_tmp_and_link_it woodland $prefix$ver
    make install PREFIX=/app/woodland/current
    set_current_app_clean_strip_cd woodland $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "fwm" ]; then
  ver="0.6.0";
  ver="0.5.0";
  if should_make fwm $ver; then
#libavcodec-dev libavformat-dev libavutil-dev libswresample-dev
#libswscale-dev
#libbox2d-dev
    download_unpack_source https://github.com/iluaii/fwm/archive/refs/tags/v$ver.tar.gz  fwm fwm-$ver 1
    cmake -DCMAKE_BUILD_TYPE:STRING=Release -DCMAKE_INSTALL_PREFIX:PATH=/app/fwm/current \
        -D CMAKE_PREFIX_PATH="/app/pipewire/current;/app/libdrm/current;/app/libxkbcommon/current;/app/wayland/current;/app/xwayland/current;/app/wlroots/current"      -S . -B ./build 
    cmake --build ./build --config Release --target all -j$cpu_num
    create_app_in_tmp_and_link_it fwm $prefix$ver
    cmake --install build
    set_current_app_clean_strip_cd fwm $prefix$ver 1
  fi
fi
if [ "$package" == "fs" ] || [ "$package" == "wayfire" ]; then
#libglm-dev
#libyyjson-dev
#doctest
  ver="0.11.0";
  if should_make wayfire $ver; then
    download_unpack_source https://github.com/WayfireWM/wayfire/archive/refs/tags/v0.11.0.tar.gz wayfire wayfire-$ver 1
    cd subprojects
    for DIRNAME in wf-config wf-json wf-touch wf-utils wlroots wlroots-vkfx; do
        if [ ! -f "$DIRNAME/meson.build" ]; then      rm -r $DIRNAME; fi
    done
    git clone https://github.com/WayfireWM/wf-config.git
    git clone https://github.com/WayfireWM/wf-json.git
    git clone https://github.com/WayfireWM/wf-touch.git
    git clone https://github.com/WayfireWM/wf-utils.git
#    git clone https://gitlab.freedesktop.org/wlroots/wlroots.git
#    git clone https://gitlab.freedesktop.org/ammen99/wlroots
    cd ..
    PKG_CONFIG_PATH=/app/libxml2/current/lib/pkgconfig:/app/wlroots/current/lib/pkgconfig:/app/wayland/current/lib/pkgconfig:/app/libdrm/current/lib/pkgconfig:/app/libxkbcommon/current/lib/pkgconfig:/app/pixman/current/lib/pkgconfig:/app/wayland-protocols/current/share/pkgconfig \
        meson setup -Dprefix=/app/wayfire/current --buildtype release -Dtests=disabled -Dxwayland=disabled -Dvulkan_effects=false \
       -Dlibdir=lib -Duse_system_wfconfig=disabled build
#-Duse_system_wlroots=enabled build
    ninja -C build
    create_app_in_tmp_and_link_it wayfire $prefix$ver
    ninja -C build install
    set_current_app_clean_strip_cd wayfire $prefix$ver 1
  fi
fi
#compilation problem
if [ "$package" == "fs" ] || [ "$package" == "hyprland" ]; then
#work in progress
#  ver="0.56.2";
  ver="0.55.0";
  if should_make hyprland $ver; then
#udis86*
#glslang-dev
#libeis*
#mupraser*
#libre2*
#lcms2*
#libxcb-errors*
#libxcb-icccm4-dev
    download_unpack_source https://github.com/hyprwm/Hyprland/archive/refs/tags/v$ver.tar.gz hyprland Hyprland-$ver 1
    cmake --no-warn-unused-cli -DCMAKE_BUILD_TYPE:STRING=Release -DNO_SYSTEMD:STRING=true  -B build \
      -D CMAKE_PREFIX_PATH="/app/lua/current;/app/libxcb/current;/app/hyprwayland-scanner/current;/app/aquamarine/current;/app/hyprlang/current;/app/hyprcursor/current;/app/hyprutils/current;/app/hyprgraphics/current;/app/xkbcommon/current;/app/wayland-protocols/current;/app/libinput/current;/app/hyprwire/current"

    sed -i "s/\+ filename/\+ std::string\(filename\)/" hyprctl/src/main.cpp

    PATH=$PATH:/app/hyprwire/current/bin:/app/hyprwayland-scanner/current/bin  &&   cmake --build build  --config Release --target all -j$cpu_num
    create_app_in_tmp_and_link_it hyprland $prefix$ver
#    make install PREFIX=/app/bzip2/$prefix$ver
#    set_current_app_clean_strip_cd hyprland $prefix$ver 1
  fi
fi
# ------------------------------------------ PGP ---------------------------------
if [ "$package" == "fs" ] || [ "$package" == "libgpg-error" ]; then
  ver="1.61";
  if should_make libgpg-error $ver; then
    download_unpack_source https://gnupg.org/ftp/gcrypt/libgpg-error/libgpg-error-${ver}.tar.bz2 libgpg-error libgpg-error-$ver 1
    ./configure --prefix=$output/app/libgpg-error/$prefix$ver --enable-install-gpg-error-config
    make all -j$cpu_num
    create_app libgpg-error $prefix$ver
    make install
    set_current_app_clean_strip_cd libgpg-error $prefix$ver 1
  fi
fi
# PGP
if [ "$package" == "fs" ] || [ "$package" == "libgcrypt" ]; then
  ver="1.12.2";
  if should_make libgcrypt $ver; then
    download_unpack_source https://gnupg.org/ftp/gcrypt/libgcrypt/libgcrypt-${ver}.tar.bz2 libgcrypt libgcrypt-$ver 1
    ./configure --prefix=$output/app/libgcrypt/$prefix$ver --with-libgpg-error-prefix=$output/app/libgpg-error/current
    make all -j$cpu_num
    create_app libgcrypt $prefix$ver
    make install
    set_current_app_clean_strip_cd libgcrypt $prefix$ver 1
  fi
fi
# PGP
if [ "$package" == "fs" ] || [ "$package" == "libassuan" ]; then
  ver="3.0.2";
  if should_make libassuan $ver; then
    download_unpack_source https://gnupg.org/ftp/gcrypt/libassuan/libassuan-${ver}.tar.bz2 libassuan libassuan-$ver 1
    ./configure --prefix=$output/app/libassuan/$prefix$ver --with-libgpg-error-prefix=$output/app/libgpg-error/current
    make all -j$cpu_num
    create_app libassuan $prefix$ver
    make install
    set_current_app_clean_strip_cd libassuan $prefix$ver 1
  fi
fi
# PGP
if [ "$package" == "fs" ] || [ "$package" == "libksba" ]; then
  ver="1.8.0";
  if should_make libksba $ver; then
    download_unpack_source https://gnupg.org/ftp/gcrypt/libksba/libksba-${ver}.tar.bz2 libksba libksba-$ver 1
    ./configure --prefix=$output/app/libksba/$prefix$ver --with-libgpg-error-prefix=$output/app/libgpg-error/current
    make all -j$cpu_num
    create_app libksba $prefix$ver
    make install
    cp COPYING $output/app/libksba/$prefix$ver
    set_current_app_clean_strip_cd libksba $prefix$ver 1
  fi
fi
# PGP
if [ "$package" == "fs" ] || [ "$package" == "npth" ]; then
  ver="1.8";
  if should_make npth $ver; then
    download_unpack_source https://gnupg.org/ftp/gcrypt/npth/npth-${ver}.tar.bz2 npth npth-$ver 1
    ./configure --prefix=$output/app/npth/$prefix$ver --enable-install-npth-config
    make all -j$cpu_num
    create_app npth $prefix$ver
    make install
    set_current_app_clean_strip_cd npth $prefix$ver 1
  fi
fi
# PGP
if [ "$package" == "fs" ] || [ "$package" == "gnupg" ]; then
  ver="2.5.21";
  if should_make gnupg $ver; then
    download_unpack_source https://gnupg.org/ftp/gcrypt/gnupg/gnupg-${ver}.tar.bz2 gnupg gnupg-$ver 1
    ./configure --with-libgpg-error-prefix=$output/app/libgpg-error/current \
      --with-libgcrypt-prefix=$output/app/libgcrypt/current \
      --with-libassuan-prefix=$output/app/libassuan/current \
      --with-ksba-prefix=$output/app/libksba/current \
      --with-npth-prefix=$output/app/npth/current \
      --prefix=$output/app/gnupg/$prefix$ver
    make all -j$cpu_num
    create_app gnupg $prefix$ver
    make install
    #fixme: some errors
    set_current_app_clean_strip_cd gnupg $prefix$ver 1
  fi
fi



#zlib-ng
