; The C128's task slots (src/kernal/task128.s; docs/design/C128.md, "Tasks
; and hibernation"): two REU banks each, in the C64's eight.
TASK_BANK_A     = 19            ; + slot: RAM block 1
TASK_BANK_B     = 23            ; + slot: block 0, the picture
TASK_REQ        = $E600         ; REU bank 1 (task.s REQ)
REU_STASH_FF00  = $80           ; execute on a write to $FF00, C128 -> REU
