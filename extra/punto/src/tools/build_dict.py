#!/usr/bin/env python3
"""Build a punto .dict file from a FrequencyWords list ("word count" per line).

Words are stored as the Linux keycodes that type them in their own layout, so
the daemon can look up raw keystrokes without converting them to text.

Format (little endian):
  header  "PNTD" u32 version, u32 nwords, u32 tri_dim, u32 blob_size
  u32     offsets[nwords]       -> into blob, sorted by key bytes
  u8      tri[tri_dim^3]        -> trigram cost, 1/8 bit
  blob    per word: u8 tier, keycodes..., 0     (offset points at keycodes)
"""
import argparse
import math
import struct

# Linux keycodes of the letter keys (same physical keys for both layouts).
ROW_Q = list(range(16, 28))   # q w e r t y u i o p [ ]
ROW_A = list(range(30, 42))   # a s d f g h j k l ; ' `
ROW_Z = list(range(44, 53))   # z x c v b n m , .
KEYS = ROW_Q + ROW_A + ROW_Z
INDEX = {k: i + 1 for i, k in enumerate(KEYS)}   # matches key_index() in layouts.c
DIM = 34

EN = "qwertyuiop[]asdfghjkl;'`zxcvbnm,."
RU = "йцукенгшщзхъфывапролджэёячсмитьбю"
LAYOUT = {
    "en": {c: k for c, k in zip(EN, KEYS) if c.isalpha() or c == "'"},
    "ru": {c: k for c, k in zip(RU, KEYS)},
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("lang", choices=LAYOUT)
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--limit", type=int, default=0, help="use only the top N words")
    ap.add_argument("--extra", help="extra words (whitespace separated, # comments)")
    a = ap.parse_args()
    cmap = LAYOUT[a.lang]

    words = {}
    with open(a.src, encoding="utf-8", errors="replace") as f:
        for rank, line in enumerate(f):
            if a.limit and rank >= a.limit:
                break
            parts = line.split()
            if len(parts) != 2 or not parts[1].isdigit():
                continue
            w = parts[0].lower()
            if a.lang == "en" and (w.startswith("'") or w.endswith("'")):
                continue
            if any(c not in cmap for c in w) or len(w) > 47:
                continue
            keys = bytes(cmap[c] for c in w)
            if keys not in words:
                words[keys] = (rank, int(parts[1]))

    if a.extra:
        with open(a.extra, encoding="utf-8") as f:
            for line in f:
                for w in line.split("#")[0].split():
                    w = w.lower()
                    if all(c in cmap for c in w):
                        # Rank 3000: known, but not "very common".
                        words.setdefault(bytes(cmap[c] for c in w), (3000, 0))

    tri = [0.0] * DIM ** 3
    for keys, (rank, freq) in words.items():
        if not freq:
            continue
        wgt = 1.0 + math.log10(max(freq, 1))
        seq = [0, 0] + [INDEX[k] for k in keys] + [0]
        for i in range(len(seq) - 2):
            tri[(seq[i] * DIM + seq[i + 1]) * DIM + seq[i + 2]] += wgt

    alpha = 0.05
    cost = bytearray(DIM ** 3)
    for ab in range(DIM * DIM):
        row = tri[ab * DIM:(ab + 1) * DIM]
        total = sum(row) + alpha * DIM
        for c in range(DIM):
            bits = -math.log2((row[c] + alpha) / total)
            cost[ab * DIM + c] = min(255, round(bits * 8))

    order = sorted(words)
    blob = bytearray()
    offsets = []
    for keys in order:
        blob.append(min(255, words[keys][0] // 200))
        offsets.append(len(blob))
        blob += keys + b"\0"

    with open(a.dst, "wb") as f:
        f.write(struct.pack("<4sIIII", b"PNTD", 1, len(order), DIM, len(blob)))
        f.write(struct.pack(f"<{len(offsets)}I", *offsets))
        f.write(cost)
        f.write(blob)
    print(f"{a.dst}: {len(order)} words, {len(blob) + len(cost) + 4 * len(order) + 20} bytes")


if __name__ == "__main__":
    main()
