# Mounts the NAS NFS share to N:.
function Mount-Nfs {
    umount.exe -f N: 2>$null | Out-Null
    mount.exe -o nolock \\192.168.100.3\volume2\dinhani N:
}
