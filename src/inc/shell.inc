; gush as the shell (#81): bits of the information block's guSafe (info.s;
; its bits 7 and 6 are the safe start's). A task's snapshot holds the
; block, so each task has its own.
SHELL_SET       = $20           ; SETTINGS.INI start=gush (init.s, once)
SHELL_ON        = $10           ; EnterDeskTop starts gush (load.s): set by
                                ; init.s and by gush's start (vars.s) with
                                ; SHELL_SET, off by exit (cmds.s) and in a
                                ; new task (task.s)
SHELL_RAN       = $08           ; gush ran since the cold start (vars.s)
