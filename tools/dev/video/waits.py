"""Waiting times cut from a take, for the video editors (the user, 2027-01-02):
what moves stays at real speed, a picture that stands still is shown briefly.

A stretch is still when nothing but a blinking cursor changes in it: a 1/50 s
with BIG changed pixels or more moves, and so do FEW changed ones within a
second (the pointer, typing)."""
BIG, FEW, FPS = 300, 5, 50
AFTER = 10                                  # 1/50 s kept before the next movement


def still(changed):
    """The still stretches [(start, end)] of CHANGED, the changed pixels per 1/50 s."""
    n, half = len(changed), FPS // 2
    total = [0]
    for c in changed:
        total.append(total[-1] + (c > 0))
    moves = [c >= BIG or c > 0 and total[min(n, i + half)] - total[max(0, i - half)] >= FEW
             for i, c in enumerate(changed)]
    out, start = [], 0
    for i in range(n + 1):
        if i == n or moves[i]:
            if i > start:
                out.append((start, i))
            start = i + 1
    return out


def timeline(changed, need=0, hold=0.8, read=()):
    """The take's 1/50 s to show, in order. A still stretch lasts at most HOLD s, one
    with a mark of READ [(1/50 s, seconds)] its seconds. NEED (1/50 s, the voice's
    line): all of them longer, up to their own length, until the scene is that long."""
    parts = []
    for a, b in still(changed):
        own = max([hold] + [s for at, s in read if a <= at <= b])
        parts.append((a, b, int(own * FPS)))

    def keep(extra):
        return [min(b - a, k + extra) for a, b, k in parts]

    moving = len(changed) - sum(b - a for a, b, _ in parts)
    extra = 0
    while moving + sum(keep(extra)) < min(need, len(changed)):
        extra += 1
    cut = set()
    for (a, b, _), k in zip(parts, keep(extra)):
        last = min(AFTER, k // 2)           # the start of the still, and its last moments
        cut.update(range(a + k - last, b - last))
    return [i for i in range(len(changed)) if i not in cut]
