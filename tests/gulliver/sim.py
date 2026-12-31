"""GUlliver's modules on a 6502 emulator (py65): Sim builds them with a stub, calls
their routines, and answers for what is outside (hooks: a label the program jumps
to, done in Python)."""
import os
import subprocess

from py65.devices.mpu6502 import MPU

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "src", "gulliver")
CFG = """MEMORY { ZP: start = $80, size = $60; M: start = $0400, size = $4000, file = %O; B: start = $5000, size = $1000; }
SEGMENTS { ZEROPAGE: load = ZP, type = zp; CODE: load = M, type = ro; RODATA: load = M, type = ro; LIST: load = M, type = ro, optional = yes; FILES: load = M, type = ro, optional = yes; TEXT: load = M, type = ro, optional = yes; MENU: load = M, type = ro, optional = yes; PCFONT: load = M, type = ro, optional = yes; LOW: load = B, type = bss, optional = yes; PAGES: load = B, type = bss, optional = yes; BSS: load = B, type = bss; }
"""


class Sim:
    """MODULES: names in src/gulliver (or SRC). HOOKS: names imported by them -> a function
    of the processor. USED: what the test calls or reads (so that it is linked)."""

    def __init__(self, name, modules, hooks, used, src=SRC, zero=()):
        out = os.path.join(ROOT, "build", "gulliver", name)
        os.makedirs(out, exist_ok=True)

        def at(n):
            return os.path.join(out, n)
        with open(at("stub.s"), "w") as f:
            f.write('        .segment "CODE"\n')
            for h in hooks:
                f.write("        .export %s\n%s:     nop\n        rts\n" % (h, h))
            for z in zero:                      # (a variable of another module, 0; as a routine it stops)
                f.write("        .export %s\n%s:     .byte 0\n" % (z, z))
            for n, u in enumerate(used):
                f.write("        .import %s\n        .export use%d\nuse%d = %s\n" % (u, n, n, u))
        with open(at("t.cfg"), "w") as f:
            f.write(CFG)
        objects = []
        for source, to in [(os.path.join(src, m + ".s"), at(os.path.basename(m) + ".o")) for m in modules] + [(at("stub.s"), at("stub.o"))]:
            subprocess.run(["ca65", "-g", "-I", src, "-I", os.path.join(ROOT, "src", "inc"), "-o", to, source], check=True)
            objects.append(to)
        subprocess.run(["ld65", "-C", at("t.cfg"), "-Ln", at("t.lbl"), "-o", at("t.bin"), *objects], check=True)
        labels = {p[2].lstrip("."): int(p[1], 16) for p in (line.split() for line in open(at("t.lbl")))}
        self.lbl = {u: labels["use%d" % n] for n, u in enumerate(used)}
        self.hooks = {labels[h]: f for h, f in hooks.items()}
        self.code = open(at("t.bin"), "rb").read()
        self.fresh()

    def fresh(self):
        """The machine as at the start: nothing may rely on memory being zero."""
        self.c = MPU()
        self.m = self.c.memory
        self.m[0x02:0xE0] = [0xAA] * 0xDE
        self.m[0x5000:0x6000] = [0xAA] * 0x1000
        self.m[0x400:0x400 + len(self.code)] = self.code

    def call(self, name, a=0, x=0, y=0, most=5000000):
        c, m = self.c, self.m
        c.sp, c.a, c.x, c.y, c.pc = 0xFD, a, x, y, self.lbl[name]
        m[0x1FF] = 0xFF
        m[0x1FE] = 0xFE
        until = c.processorCycles + most
        while c.pc != 0xFFFF:
            hook = self.hooks.get(c.pc)
            if hook:
                hook(c)
            c.step()
            if c.processorCycles > until:
                raise RuntimeError("%s hangs at $%04X" % (name, c.pc))
        return c.a, c.x, bool(c.p & 1)

    def text(self, name):
        a = self.lbl[name]
        return bytes(self.m[a:self.m.index(0, a)]).decode("latin1")

    def put(self, name, text):
        a, b = self.lbl[name], text.encode("latin1") + b"\0"
        self.m[a:a + len(b)] = b

    def word(self, a):
        return self.m[a] + 256 * self.m[a + 1]
