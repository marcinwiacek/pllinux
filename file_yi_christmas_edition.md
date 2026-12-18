[Prev page](file_yj_milestone16.md) [Next page]

# Christmas Edition

Google is making app sideloading problematic (this can make in practise Android closed and can be reason for antitrust cases),
public available AI models are specially limited or becoming more expensive (and we still see a lot of rumours about market collapse+surprises from people
thinking, that knowledge doesn't matter or everything is given for free), there are some signs of RAM/SSD price drops... and PLLinux goes further.

This time:

1. we can compile some packages inside system (using **doit** command)
2. system is recognizing and mounting memories with ext2-ext4, vfat, exfat and ntfs partitions (the last one is using new kernel 7.x driver replacing old ntfs-3g)
3. boot script is able to automatically load kernel modules
4. the whole image contains updated list of packages and compressed man files
5. ALSA is fine (we have sound)
6. it was tested with some DOS apps (dosbox-x engine allows for playing with classics)
7. we can use Android modemss

On top of it there are many other smaller and bigger improvements. System is working better and the whole architecture is showing clear,
which software is old, bloated or simply inefective. And honestly speaking - I have seen some OSes claiming dropping old layers
and getting big improvements and I think, that Linux could also profit, when it will be written with GUI as main target and console/command line
and POSIX compatibility created as addin only (some old compatilibity layer).

Some random notes:

1. mounting LUKS, ReFS and APFS will be investigated. The same with MTP devices (probably libmtp will be used)
2. latest XWayland seems to make problems (that's why we ship with older version)
3. MTP connections are resolved in very bad way
4. some kernel modules are not loaded automatically - big, big shame (strategy for handling CDROM and some other must be redefined in the future)

[Prev page](file_yj_milestone16.md) [Next page]
