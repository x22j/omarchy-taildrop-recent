# Sourced by bin/watch, bin/open and bin/prune.
#
# A file's identity: device, inode, size, modification time and birth time
# (both to the nanosecond), as "dev:ino:size:mtime:btime". Device and inode
# alone are not enough: when a file is deleted, the filesystem is free to give
# its inode number to the next file created, so a new file saved under the
# same name can come back with the same device and inode. Its birth and
# modification times still differ. Where the filesystem doesn't record birth
# times, btime reads 0.000000000 and the other fields carry the check.
#
# A symlink has no identity here: xdg-open would follow it to another file.
# Prints nothing and fails if the path isn't a regular file.
identity() {
  [[ -f $1 && ! -L $1 ]] || return 1
  stat -c '%d:%i:%s:%.9Y:%.9W' -- "$1" 2>/dev/null
}
