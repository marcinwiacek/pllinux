[Prev page](file_yj_milestone16.md) [Next page]

# Christmas Edition

Google is making app sideloading problematic (this can make in practise Android closed and can be reason for antitrust cases),
public available AI models are specially limited or becoming more expensive (and we still see a lot of rumours about market collapse+surprises from people
thinking, that knowledge doesn't matter or everything is given for free), there are some signs of RAM/SSD price drops.

World is changing. Caravana is going further and... PLLinux is going further too.

This time:

1. we can compile some packages inside system (using **doit** command)
2. system is recognizing and mounting memories with ext2-ext4, vfat, exfat and ntfs partitions (the last one is using new kernel 7.x driver replacing old ntfs-3g)
3. boot script is able to automatically load kernel modules, **plllinux** has got much improved support for modules dependencies
4. it's possible to make file check for all paritions at once or optimalize them (**fsck.ext4 -D** and **e4defrag**)
5. the whole image contains updated list of packages and compressed man files (+ removed a lot of a files)
6. ALSA is fine (we have sound)
7. it was tested with some DOS apps (dosbox-x engine allows for playing with classics. unfortunately there is bitter pill and dialogs for opening files
need to be updated)
8. we can use Android modems
9. we have preparation for sudo and many future elements

On top of it there are many smaller and bigger improvements. System is working better and the whole architecture is showing clear,
which software is old, bloated or simply ineffective. And honestly speaking - I have seen some OSes claiming dropping old layers
and getting big improvements and I think, that Linux could profit, when it will be written with GUI as main target and console/command line
and POSIX compatibility created as addin only (some old compatilibity layer).

Some random notes:

1. mounting LUKS, ReFS and APFS will be investigated. The same with MTP devices (probably libmtp will be used)
2. latest XWayland seems to make problems (that's why we ship with older version)
3. some kernel modules are not loaded automatically - big, big shame (strategy for handling CDROM and some other must be redefined in the future
and big point is for example, whether modules.alias could be splitted)
4. kernel param CONFIG_MODPROBE_PATH seems not to do anything

[Prev page](file_yj_milestone16.md) [Next page]
