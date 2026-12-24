; Disk routines the kernal's file code calls: jump table entries (through
; the disk driver's vectors) and driver entries. Not for the driver itself,
; whose own routines carry these names.
GetBlock        = $C1E4
PutBlock        = $C1E7
GetDirHead      = $C247
PutDirHead      = $C24A
.ifdef IN_BLOCK0                ; (the C128's code in RAM block 0: through
        .import B0ReadBuff, B0WriteBuff, B0Get1st, B0GetNxt     ; gate128.s)
ReadBuff        = B0ReadBuff
WriteBuff       = B0WriteBuff
.else
ReadBuff        = $903C
WriteBuff       = $903F
.endif
BlkAlloc        = $C1FC
FreeBlock       = $C2B9
GetFreeDirBlk   = $C1F6
OpenDisk        = $C2A1
