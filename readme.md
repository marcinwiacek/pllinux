[Next page](file_yz_milestone0.md)

*"...I'm doing a (free) operating system (just a hobby, won't be big and
professional like GNU) for Intel and AMD CPU clones. This has been
brewing since April..."*

This is project with operating system built around Linux kernel and Bubblewrap (bwrap) with extra separating apps in the main filesystem (something like in NixOS, but done differently).

The main goal is to create stable, independent from politic and strange decisions platform, which could be good start point for future developments (AI maybe too).
Well known and audited tools are merged here without different typical problems. You can download and start ready to use software (without magic shell commands and any tricks) or compile everything on your own PC, if you want (with few clicks and pause for coffee).

New device? System will just configure it or download driver (like with Windows Update). 

Standard options for setting fonts or arranging desktop icons? Not hidden anymore. 

Big SSD or huge amount of expensive RAM? Not required for daily tasks.

**ISO files**

* [Download on mwiacek.com](https://mwiacek.com/zips/pllinux) (updated from time to time)
* [Release notes to Technology Preview from 29 Nov 2026](file_yk_tp_release_notes.md)

**Starting ISO**

Secure Boot needs to be disabled now (in the future it will be added) and UEFI is required (be realistic: not sure, if anybody needs old BIOS support).
Users and passwords: root/root, user/user, user2/user2, user3/user3.

VirtualBox seems to be abandomed (info from Dec 2026), but... gives the best results now.

You can try to use QEMU too:

**qemu-system-x86_64 -cdrom iso.iso -m 4098 -bios /usr/share/OVMF/OVMF_CODE.fd**

(Note: it will be much slower)

Sep 2026: [pllinux script](doit/in/pllinux/pllinux) can clone partition created inside ISO into new ext4 partition (there is available partitioning, formatting and copying, in the future there will be of course added support for setting up UEFI menu and fat32 UEFI partition)

Oct/Nov/Dec 2026: full installation procedure is working (with/without LUKS)

**Size**

16 Jun 2026: PLLINUX filesystem needs 127MB and place for compiling 27GB.

![Memory](docfiles/2026/jun_memory.png)

8 Sep 2026: quite funtional system needs around 320MB in disk (it can be bigger with extra packages), place for compiling 28,5GB  (this is mainly for saving some elements for example for kernel compilation and doesn't include few GB in /tmp, where majority of things is compiled) 
and around 140MB in RAM after start

28 Nov: ISO hast got ca. 1,9 GB.

**Important points**

  1. providing full possible experience and freedom with free apps and free licenses - giving them higher priority, when they're so good like other solutions, etc.
  2. simplicity for devs and users - easy to audit scripts & system structure, no unnecessary updates for existing binaries and apps (like in NixOS), etc.
  3. splitting apps and users in different way than in typical Linux distributions (gives much more security and flexibility) - you can provide and show other apps to other users, package scripts run in the sanbdbox without access to user files,
upgrades and rollbacks are much easier, etc.
  4. reproducible and reliable results and consistency - apps dependencies must be always clearly defined and things running in one installation will work on the other, all systems actions will be done in clearly defined user specified time, etc.
  5. decreasing resources usage to minimum - using tmpfs where possible, eliminating bloat processes, etc.
  6. providing real support for people with disabilities
  7. using modern version of tools (for example wget2 instead of wget) and leaving various decisions to the user without forcing them to anything - if utils-rs will be packaged, there will be always proposed original GNU utils as well, etc.

When this is not enough, I invite to reading short text [Why PLLinux?](https://mwiacek.com/www/?q=node/642) or some more detailed description in the [Technology Preview Release notes](file_yk_tp_release_notes.md).

When you still think, this is just utopia, look on screens below - is it possible with your Linux?

![Memory](docfiles/2026/jun_mc_root.png)

![Memory](docfiles/2026/jun_mc_user.png)

**Project phases**

* Phase 1 (in progress) - preparing stable core infrastructure and platform
* Phase 2 - implementing nice end-user tools (web browser, editor, IDE, games etc.) looking at least so good like in Lunduke OS
* Phase 3 - going into deep future

**Plans**

Currently in early alpha. Some things are already done and some still todo:

 * [Milestone 0 - more deep initial info](file_yz_milestone0.md)
 * [Milestone 1 - development environment, booting process, filesystem structure, core components, rebooting](file_yy_milestone1.md)
 * [Milestone 2 - mounting USB devices](file_yx_milestone2.md)
 * [Milestone 3 - app folder structure, network, dynamic linking and interpreters (again), packages, system in this moment](file_yw_milestone3.md)
 * [Milestone 4 - real packet manager](file_yv_milestone4.md)
 * [Milestone 5 - new packages and options](file_yu_milestone5.md)
 * [Milestone 6 - hacking ld-linux-x86-64.ld.so2 / dynamic loader searching for apps inside /app](file_yt_milestone6.md)
 * [Milestone 7 - Creating booting ISO image](file_ys_milestone7.md)
 * [Milestone 8 - SSD writes, localization, manual pages, configurator](file_yr_milestone8.md)
 * [Milestone 9 - correct man, configurator with dialog, partitioning, device manager](file_yq_milestone9.md)
 * [Milestone 10 - logging, scheduler, kernel modules, boot sequence](file_yp_milestone10.md)
 * [Milestone 11 - mounting CD, design decisions, shebang, booting with encryption](file_yo_milestone11.md)
 * [Milestone 12 - software compiling, graphic drivers and SDL/framebuffer support, creating packages - let's optimalize it](file_yn_milestone12.md)
 * [Milestone 14 - Wayland or X11? Improving old ideas, /bin/sh hell](file_ym_milestone14.md)
 * [Milestone 15 - one step back, two forward](file_yl_milestone15.md)
 * [Technology Preview Release notes](file_yk_tp_release_notes.md)
 * [Milestone 16 - let's start real development, sound, network fun](file_yj_milestone16.md)
 * Milestone 17 - real hardware tests, compatibility with AMD/Intel/Nvidia, Yubiko and smart cards compatibility, etc.
 * Milestone 18 - dbus? AppArmor? SeLinux? more packages, matrioszka (compiling PLLinux from PLLinux) and reliable offline builds from host (with docker?),
checking signatures, etc.
 * Milestone 19 - installation with Secure Boot, firmware and CPU microcode, CVE database, etc.
 * Milestone 20 - packages with optional config (for example installing some localization only or removing a files),
impossible things (like deleting to trash or firewall per process), quotas, managed installation, SMART logging, schedule "older than", etc.
 * Milestone 21 - predictable network devices names, limiting CPU, RAM, bandwidth with user sessions, BASH completion, etc.
 * Milestone 22 - graphic apps, etc.
 * Milestone 23 - using modern technology for example to provide speed-to-text options or translating texts (possibly with some OFFLINE generative AI models, which don't sell the rest of your privacy)
 * Milestone 24 - opening some research for future optimalizations (is it possible to decrease context switches number? Can be kernel size decreased? etc.)
 * Milestone 25 - big party?

This can change without earlier notice.

One note: main author of PLLINUX was preparing Open Source software before year 2000 (additionally was working for companies like Google, HP, banks or telecommunication providers) and various gaps in current builds are connected mainly with time available for the project.

**Important dates**

  * 22 Dec 2026 - few big "mature" elements finally working like should (dbus, udev, NetworkManager) and PLLinux is becoming real system for real usage
  * 13 Dec 2026 - it's possible to run DOS programs
  * 11 Dec 2026 - first sound (with ALSA, Pipewire still not ready)
  * 1 Dec 2026 - first packages preparation inside system (bash, pciutils)
  * 29 Nov 2026 - first public ISO released
  * 27 Nov 2026 - first compiling bigger app inside system
  * 25 Nov 2026 - finalizing readme.md files from all packages
  * 10 Nov 2026 - PLLinux enters Wayland world (labwc)
  * 2 Nov 2026 - first working setup with X11 window manager (JWM)
  * 25 Oct 2026 - first successfull X11/X11 app start
  * 18 Oct 2026 - first "Hello world" with gcc
  * 15 Oct 2026 - OpenGL (+many examples from SDL2 and SDL3) works at least with software rendering
  * 5 Oct 2026 - first complete booting with LUKS2 encryption
  * 23 Sep 2026 - first working boot chain with GRUB (partition without encryption)
  * 13 and 14 Sep 2026 - there are visible first effects with **rsyslog** and **crond**
  * 13 Aug 2026 - system first time cloned itself ("installed") from PLLinux administration script. This is huge step into full working installation 
process - we have disk partitioning, selecting partition for installation and installing, we still need setting up UEFI partition/menu and
encryption for main filesystem.
  * 22 July 2026 - creating first working ISO
  * 18 July 2026 - first version of own dynamic loader IS WORKING!
  * 9 July 2026 - package manager and [first package online in the freshmeat.net / sourceforge.net](https://sourceforge.net/projects/pllinux/files/)
  * 22 June 2026 - making GitHub repo public (with tested script for distribution building)
  * 16 April 2026 - start

**Building and starting system from the partition (in the host system)**

  1. install Debian "Trixie" (build script is created inside it; probably any last Debian/Ubuntu distribution should work without changes)
  2. create and mount new EXT4 partition
  3. point this partition in the [build script doit.sh](doit/doit.sh)
  4. add your user to group with number 10000 (I name it normally pllinuxhost)
  5. run [build script doit.sh](doit/doit.sh) (it can ask sometimes for sudo for dependiences) with settings inside for compiling "fs" or "fsmin" package
  6. add PLLINUX to the GRUB (create [file /etc/grub.d/40_custom](docfiles/2026/40_custom) with correct UUID for new filesystem get with **sudo blkid**)
  7. (if necessary) increase resolution in /etc/default/grub (GRUB_GFXMODE=1920x1080 or something similar)
  8. execute **update-grub** command
  9. restart and have fun (users: root/root, user/user, user2/user2)

Notes:

  * Secure Boot needs to be disabled now (in the future it will be added)
  * UEFI required (be realistic: not sure, if anybody needs old BIOS support)
  * creating the whole system doesn't need very expensive hardware - even few years old laptop, mini PC or desktop
should be enough, when it's not from the lowest entry level (16GB or typical correctly working Intel i5 / i7 / i9 or Ryzen 5 / 7 system allows for creating everything max. in few hours/days and I'm using for example [GEM12](https://mwiacek.com/www/?q=node/628))

**Building ISO from the system partition (in the host system)**

  1. prepare PLLinux system partition using instructions from the previous chapter (**Building and starting system...**)
  2. setup "isofile" param in the [build script doit.sh](doit/doit.sh)
  4. run [build script doit.sh](doit/doit.sh) with the iso "package" inside

Note: it can need xorriso (**sudo apt-get install xorriso**) and eventually some Grub packages (**sudo apt-get install grub-pc-bin**)

**Building packages from PLLinux itself**

Some elements already written and available in package **doit** ([see Milestone 16](file_yj_milestone16.md))

**How can I help?**

  1. proposing new ideas - it's never too late for them
  2. showing this project to other people - good party must be big & nothing helps more than testers, users and developers
  3. submitting bugs - project is very early stage, but don't be shy, when have something to say
  4. further updates for existing dynamic loader or making other development - always welcome (mainly C or Bash shell scripting now)
  5. packaging software - always welcome (needs mainly Bash shell scripting now)

**Is generative AI allowed here?**

We have tons of marketing and sloop now, but... even the best AI  it's currently just like pen or hammer - can be used in good or bad way.

AI created things must be clear for humans, technicaly good/perfect and without license problems. And internal AI models must be really usefull and the best OFFLINE - we don't want to increase economic/technology dependency from concrete company or country.

If you want to discuss it, you can always ping me.

**Does it have sense to build another OS?**

Especially young people should learn, how to make different things... in other case they will be never able to check and control, what is provided by AI (and this knowledge will be probably very usefull as long we will see ARM, Risc-V or X86).

You can join project, where everything is done in six days or... go a little different path and be part of something audited for years (I speak about PLLinux components now). The last way seems to be better and allows for implementhing things never available/possible in the NixOS, Debian, Omarchy, Arch or Ubuntu (example: we will not discuss for weeks or months, if file or variable should have name a or b, but will just try all possible options).

And remember: good engineering work is always good (and good engineers don't need to think about loosing job when they increase their skills every day).

**But it can be copied by AI**

It doesn't matter.

Note: models can't copy human brain(s) staying after PLLinux, and these brains can create something even better especially when will see how good were things already done by them.

**Why not Rust or systemd?**

I answered many times, will answer again - good solution must prove with numbers and maturity, that it's really good & we don't care about marketing here (saying 100x "but it's Rust" will not help in anything).

All things matter: number od dependencies, resources usage, compilation time, carefull using AI, updates frequency, ABI stability, developers reactions for bugs and problems, etc.

**But you don't have code of conduct**

We make engineer work here, not politics. And people normally understand what is bad and good. It doesn't need bureaucracy and describing on
many pages (like some software licenses) - bad things are never welcome and this should be enough.

**Contact**

Use for example GitHub or marcin ( at ) mwiacek ( dot ) com. I'm not answering very fast, but in the end it always happens.

[Next page](file_yz_milestone0.md)
