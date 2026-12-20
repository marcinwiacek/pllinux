[Prev page](file_yk_tp_release_notes.md) [Next page]

# Milestone 16

# Let's start real development

doit.sh in the Debian helped a lot in creating all packages and it's still updated, but... how to implement the same things inside PLLinux
and make it working for users without write access to /app?

Let's compare:

![Alt text](docfiles/2026/dec_doit_host.jpg)

![Alt text](docfiles/2026/dec_doit_pllinux.jpg)

Host version had few iterations for many packages and initially just created directory inside /app and started all configuration and compilation commands inside folder in disk.
Later it was replaced with using tmpfs, making link from folder in /app to the tmpfs and "installing" files there, preparing all updates and after all copying final version
on the real disk.

In the working system user normally cannot write anything to /app... but all configuration files expect, that this is target folder. This is unfortunate situation and here
again helps bwrap:

![Alt text](docfiles/2026/dec_doit_pllinux_bwrap.jpg)

Normal flow works this way:

1. (if necessary) we download file to the "download" folder - it happens in the end after having the whole file in the tmpfs and broken downloads are ignored
2. unpack installation file from "download" folder to the tmpfs (tmp_work_dir in the script)
3. (if necessary) make source code updates
4. run in sandbox configuration, compilation and installation commands (installation is done into tmpfs into folder specified by tmp_install_dir and commands "think",
that it's located inside /app)
5. (if necessary) make package cleanups
6. "install" things from the tmpfs to the folder pointed by user (it doesn't go to real /app)
7. make cleanups

After few days problems normally happen, because:

1. some dev tool app is not available or
2. because poor written software expects something in /usr or /bin or other known location or
3. there are used tools, which need external libs currently blocked by dynamic loader as part of security (there must good solution for this found)

There are some standards, for example:

1. GCC
2. make
3. cmake
4. ninja
5. meson

etc.

They all must be correctly supported. Add into it some bugs and there is a lot of fun, for example:

![Alt text](docfiles/2026/nov_bug.jpg)

(if you don't see: after setting moduledir in "legal" way, first path character is somehow lost in action)

But challenges are connected also with performance - how to force gcc and other tools to caching all settings?

# Sound

1. ALSA
2. Jack
3. PulseAudio
4. Pipewire

and others.

A lot is showing, that modern Linux needs just ALSA (to communicate with kernel modules) and Pipewire (which should reimplement or replace Jack and PulseAudio).
There is still OSS status unclear, but it can be probably emulated by ALSA too (I'm not sure).

ALSA is quite easy - you add kernel modules, maybe some generic config and... (this was not so trival) you need to initialize device after system start.

Pipewire is merging different sources.

During work it was required to improve kernel modules handling and starting them automatically:

![Alt text](docfiles/2026/dec_module.png)

![Alt text](docfiles/2026/dec_autoload.jpg)

PLLinux in the end see progress also in other screens, for example it's finally possible to see, when was modified source of installed software:

![Alt text](docfiles/2026/dec_old_new1.png)

![Alt text](docfiles/2026/dec_old_new2.png)

The biggest question in this area is: is source not modified because source it's perfect or because project is abandomed or... is PLLinux packaging lazy?

# Network fun

List of supported devices is growing - next in the queue is RNDIS (Android USB tethering) and Wifi.

Initial PLLinux implementation was done with busybox and IP4 DHCP server. It worked with eth0, but was not able to find anything with usb0 (yes, I have rndis_host and cdc_ether modules).
And now:

1. dhclient known from old Ubuntu is end-of-life
2. dhcpcd seems to be short-term solution (it could eventually cover things together with iw)
3. NetworkManager seems to be the most complete, but doesn't work on first shot

After few tries I was able to start NetworkManager with services (it required correctly configured DBUS visible from GDBUS), unfortunately with or without
ifupdown plugin it always showed, that my devices cannot be managed.

![Alt text](docfiles/2026/dec_nm.png)

In this moment I don't know what to say. In moment like these I'm very happy, that AI will remove from marketing incompetent "programmers", who are
making dependencies from dependencies from dependiences. Idea is maybe good (udev could potentially change devices names and inform about it, etc. etc.),
but I don't have it and probably don't need it and don't want it ([updates to mdev will be probably still more than enough](https://gitlab.alpinelinux.org/alpine/mdev-conf/-/blob/master/mdev.conf.in?ref_type=heads)).

Currently I will say even more - with PLLinux you can see quite good, what is dependent from what and "modern" elements are quite always more bloated or worse
(I had and have many problems with Wayland and systemd seems to be too problematic) and even rattle seems to be too much hyped although have difficult syntax and it looks partially for me like
something with added unit tests + unclear explanation (additionally people found already some bugs inside).

Please note, that even DBUS looks very interesting after this research - it starts normally one "system" bus and buses for "sessions" (theoretically it could give 7 extra daemons for
7 consols) + you can make private one per running app. It's nightmare and I'm not surprised with these vibe-coded OSes without old layers, which start in miliseconds
(no, no, it doesn't mean, that I want to abandom PLLinux - it's still my first platform for the future now and even long-created projects like Haiku cannot change it).

And how will it end? Should I try alternatives to NetworkManager? Or try eudev?

So many questions and no answers.

[Prev page](file_yk_tp_release_notes.md) [Next page]
