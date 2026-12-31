#!/usr/bin/env python3
"""The second trial for GU Help (docs/design/GU_HELP.md): on the topics of docs/help/en.txt, a word index against a
small neural network that picks the topic, on questions neither has seen. No part of a build. Needs numpy.
The network's shape (hashed bag of words, two buckets a word, one hidden layer of ReLU, a class for each topic) is
that of the router of c64-llm by Emrah Diril, https://github.com/ediril/c64-llm (MIT); written anew here, in numpy,
in floating point, without its quantisation."""
import collections
import math
import os
import random
import re
import sys
import zlib

import numpy as np

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
STOP = set("a an the of to in on for and or is are be do does did how what where which who can i my me it its this "
           "that with from by as at no not when why there if you your will have has get so but into than then they them "
           "was were s t don doesn isn cannot am want would like please could should one some any".split())
SYN = """unmount eject umount|delete erase remove undelete deinstall|stick usb thumbdrive|bigger larger enlarge resize size|
colour color colours colors|theme look|browser browse web internet website|board bbs bulletin|favourites favourite bookmark|
file files document documents|error errors fault|check validate damaged corrupt broken|turbo speed fast slow faster|clock time date|
program application app software|pane panes window windows|hibernate sleep|font fonts typeface letters|reu memory ram|
pc computer windows mac|printer printing print|folder directory|basic prg game|language translate|upgrade update version|
key keys shortcut shortcuts hotkey|icon icons|list listing|install installation|trash waste bin|disk floppy image|drive drives""".replace("\n", "")


def stem(w):
    for e in ("ing", "ers", "er", "ed", "es", "s"):
        if w.endswith(e) and len(w) - len(e) >= 3:
            w = w[:-len(e)]
            break
    if len(w) > 3 and w[-1] == w[-2]:
        w = w[:-1]
    return w.rstrip("e") if len(w) > 3 else w


def words(s):
    return [stem(w) for w in re.findall(r"[a-z0-9]+", s.lower()) if w not in STOP]


GROUPS = [{stem(w) for w in g.split()} for g in SYN.split("|")]


def topics():
    out = []
    for part in re.split(r"(?m)^\[", open(os.path.join(ROOT, "docs", "help", "en.txt")).read())[1:]:
        name, rest = part.split("]", 1)
        head, text = rest.split("text:\n", 1)
        f = dict(x.split("=", 1) for x in head.strip().split("\n"))
        out.append((name, f["title"], [a.strip() for a in f["ask"].split(";")], text))
    return out


T = topics()
NAMES = [t[0] for t in T]


class Index:
    def __init__(self):
        self.tf = []
        for _n, title, ask, text in T:
            c = collections.Counter(words(text))
            for a in [title] + ask:
                for w in set(words(a)):
                    c[w] += 4
            self.tf.append(c)
        self.df = collections.Counter(w for c in self.tf for w in c)
        self.mean = sum(sum(c.values()) for c in self.tf) / len(T)

    def scores(self, q):
        want = {}
        for w in words(q):
            want[w] = 1
            for g in GROUPS:
                if w in g:
                    for x in g:
                        want.setdefault(x, .5)
        s = np.zeros(len(T))
        for i, c in enumerate(self.tf):
            n = sum(c.values())
            for w, k in want.items():
                if w in c:
                    s[i] += k * math.log(1 + (len(T) - self.df[w] + .5) / (self.df[w] + .5)) * c[w] * 2.2 / (c[w] + 1.2 * (.5 + .5 * n / self.mean))
        return s

    def known(self, q):
        w = words(q)
        return sum(x in self.df or any(x in g for g in GROUPS) for x in w), len(w)


class Net:
    """BUCKETS -> HIDDEN (ReLU) -> topics; trained with Adam on titles, askings and pieces of the texts."""
    BUCKETS, HIDDEN = 1024, 24

    def bag(self, ws):
        v = np.zeros(self.BUCKETS, np.float32)
        for w in ws:
            v[zlib.crc32(w.encode()) % self.BUCKETS] += 1
            v[zlib.crc32(b"2" + w.encode()) % self.BUCKETS] += 1
        return v

    def __init__(self, seed):
        r, rng = random.Random(seed), np.random.default_rng(seed)
        self.w1 = rng.normal(0, .1, (self.BUCKETS, self.HIDDEN)).astype(np.float32)
        self.b1 = np.zeros(self.HIDDEN, np.float32) + .1
        self.w2 = rng.normal(0, .1, (self.HIDDEN, len(T))).astype(np.float32)
        self.b2 = np.zeros(len(T), np.float32)
        base = [(words(a), i, 3) for i, t in enumerate(T) for a in [t[1]] + t[2]]
        base += [(words(s), i, 1) for i, t in enumerate(T) for s in re.split(r"[.:;\n]", t[3]) if len(words(s)) > 1]
        base = [(w, i) for w, i, n in base if w for _ in range(n)]
        par = [self.w1, self.b1, self.w2, self.b2]
        m, v = [np.zeros_like(p) for p in par], [np.zeros_like(p) for p in par]
        for step in range(1, 2501):
            xs, ys = [], []
            for w, i in r.choices(base, k=128):
                w = [x for x in w if r.random() > .2] or w
                w = [r.choice(sorted(g)) if r.random() < .3 and (g := next((g for g in GROUPS if x in g), None)) else x for x in w]
                if r.random() < .2:
                    w = w + [r.choice(r.choice(base)[0])]
                xs.append(self.bag(w))
                ys.append(i)
            x, y = np.array(xs), np.array(ys)
            h = np.maximum(0, x @ self.w1 + self.b1)
            o = h @ self.w2 + self.b2
            p = np.exp(o - o.max(1, keepdims=True))
            p /= p.sum(1, keepdims=True)
            p[np.arange(len(y)), y] -= 1
            p /= len(y)
            gh = (p @ self.w2.T) * (h > 0)
            grads = [x.T @ gh, gh.sum(0), h.T @ p, p.sum(0)]
            for k, g in enumerate(grads):
                g = g + 1e-4 * par[k]
                m[k] = .9 * m[k] + .1 * g
                v[k] = .999 * v[k] + .001 * g * g
                par[k] -= (.004 if step < 1800 else .001) * (m[k] / (1 - .9 ** step)) / (np.sqrt(v[k] / (1 - .999 ** step)) + 1e-8)

    def scores(self, q):
        return np.maximum(0, self.bag(words(q)) @ self.w1 + self.b1) @ self.w2 + self.b2


def questions():
    out = []
    for line in open(os.path.join(ROOT, "docs", "help", "questions.txt")):
        if line.strip() and line[0] != "#":
            q, w = line.strip().split("|")
            out.append((q, w.split(",") if w else []))
    return out


def norm(s):
    e = np.exp(s - s.max())
    return e / e.sum()


def main():
    qs = questions()
    ours, foreign = [q for q in qs if q[1]], [q[0] for q in qs if not q[1]]
    for _q, w in ours:
        assert all(x in NAMES for x in w), w
    index = Index()
    nets = [Net(s) for s in range(3)]
    ways = {"index": index.scores}
    ways.update({"network, start %d" % (n + 1): net.scores for n, net in enumerate(nets)})
    ways["index and network 1"] = lambda q: norm(index.scores(q)) + norm(nets[0].scores(q))
    print("%d topics, %d questions, %d foreign" % (len(T), len(ours), len(foreign)))
    for name, f in ways.items():
        one = three = 0
        miss = []
        for q, w in ours:
            top = [NAMES[i] for i in np.argsort(-f(q), kind="stable")[:3]]
            one += top[0] in w
            three += any(x in w for x in top)
            if not any(x in w for x in top):
                miss.append("%s -> %s" % (q, top[0]))
        print("%-22s first %d, among three %d" % (name, one, three))
        if "-v" in sys.argv:
            print("   " + "\n   ".join(miss))
    no = lambda q: (lambda k, n: 2 * k <= n)(*index.known(q))
    print("half or more unknown: %d of %d foreign, %d of ours" % (sum(map(no, foreign)), len(foreign), sum(no(q) for q, _w in ours)))
    p = [norm(nets[0].scores(q)).max() for q in foreign]
    print("network 1 more than half sure of a foreign one: %d" % sum(x > .5 for x in p))


if __name__ == "__main__":
    main()
