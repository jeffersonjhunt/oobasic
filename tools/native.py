"""OOBASIC's native-mode check. This project's own.

    python3 -I native.py LINK SHIFTA SHIFTB

The interpreter was first a 6502's and runs in the 65816's native mode, its registers 8 bits, its data bank the
workspace's and its code in two banks of their own. The assembler takes a 6502 habit that breaks there, or a JSR to the
other code bank, without a word; this doesn't. LINK, SHIFTA and SHIFTB are three links of the program (the Makefile's),
each a .a and a .b (the two code banks' images), a .map and a .lbl: the program's, one with code bank A a page higher
and one with code bank B a page higher. The code is disassembled, REP and SEP followed, and it fails on:

  - an absolute operand that data is read or written by that moves with a code bank: a table in code read through the
    data bank (OOBASIC.INC's CS, TABY, LDYX and LDXY read it long);
  - any other absolute data operand that isn't in the workspace's RAM;
  - a JSR or JMP whose target moves with the other code bank, or is outside its own bank's code; and any word of a
    bank's tables that moves with the other bank: FARCALL.ASM's A_NAME or B_NAME is wanted;
  - a long operand outside both code banks and the far RAM, but JSL to OS_CALL ($00F800) and the OO-AP's registers
    ($F85000-$F8507F, OEMAP.ASM's);
  - JMP (abs) or JMP [abs]: native mode reads the vector from bank 0 (OOBASIC.INC's JMPI);
  - TXS but in OOBASIC.INC's TXSS, TCS, or XCE: the stack's page and the mode are the start's;
  - an opcode the program never uses (BRK, COP, WDM, STP, WAI): data in code.

JMP (abs,X) and JSR (abs,X) read the program bank, where their tables are. A JSR to SYNCHR (SYNCHB in bank B) is
followed by its byte. BIT abs isn't held to the RAM: $2C is also the skip over the next two bytes. Exits 1 if there is
any problem, each a line.
"""
import re
import sys

# Mode per opcode, the 65816's. imp acc imm(m) imm(x) imm8 dp dpx dpy ind(dp) idx(dp,x) idy(dp),y idl[dp]
# ily[dp],y sr sry abs abx aby al alx ind(abs) aix(abs,x) ial[abs] rel rell blk
ROWS = """
brk idx imm8 sr  dp  dp  dp  idl imp imm acc imp abs abs abs al
rel idy ind  sry dp  dpx dpx ily imp aby acc imp abs abx abx alx
jsr idx jsl  sr  dp  dp  dp  idl imp imm acc imp abs abs abs al
rel idy ind  sry dpx dpx dpx ily imp aby acc imp abx abx abx alx
imp idx wdm  sr  blk dp  dp  idl imp imm acc imp jmp abs abs al
rel idy ind  sry blk dpx dpx ily imp aby imp imp jml abx abx alx
imp idx per  sr  dp  dp  dp  idl imp imm acc imp jind abs abs al
rel idy ind  sry dpx dpx dpx ily imp aby imp imp aix abx abx alx
rel idx rell sr  dp  dp  dp  idl imp imm imp imp abs abs abs al
rel idy ind  sry dpx dpx dpy ily imp aby imp imp abs abx abx alx
immx idx immx sr dp  dp  dp  idl imp imm imp imp abs abs abs al
rel idy ind  sry dpx dpx dpy ily imp aby imp imp abx abx aby alx
immx idx imm8 sr dp  dp  dp  idl imp imm imp imp abs abs abs al
rel idy ind  sry pei dpx dpx ily imp aby imp imp ial abx abx alx
immx idx imm8 sr dp  dp  dp  idl imp imm imp imp abs abs abs al
rel idy ind  sry pea dpx dpx ily imp aby imp imp jsrx abx abx alx
"""
MODES = [m for row in ROWS.split("\n") if row for m in row.split()]
assert len(MODES) == 256
FIXED = {"imp": 1, "acc": 1, "brk": 2, "imm8": 2, "wdm": 2, "dp": 2, "dpx": 2, "dpy": 2, "ind": 2, "idx": 2,
         "idy": 2, "idl": 2, "ily": 2, "sr": 2, "sry": 2, "pei": 2, "rel": 2, "abs": 3, "abx": 3, "aby": 3,
         "jsr": 3, "jmp": 3, "jind": 3, "aix": 3, "jsrx": 3, "ial": 3, "rell": 3, "per": 3, "pea": 3, "blk": 3, "al": 4,
         "alx": 4, "jsl": 4, "jml": 4}
DATA_ABS = ("abs", "abx", "aby")
DATA_LONG = ("al", "alx")
NOT_DATA = {0x20, 0x4C, 0xF4}  # JSR, JMP abs, PEA (abs's mode table entries that aren't data)
NEVER = {0x00: "BRK", 0x02: "COP", 0x42: "WDM", 0xDB: "STP", 0xCB: "WAI"}
CODE_SEGS = {"A": ("HARNESS", "CODE"), "B": ("CODEB",)}
TABLE_SEGS = {"A": ("RODATA",), "B": ("RODATAB",)}
RAM_SEGS = ("DATA",)
OS_CALL = 0x00F800
OOAP = range(0xF85000, 0xF85080)  # the OO-AP's own registers, module 5's block (OEMAP.ASM)


def segments(mapfile):
    """name -> (start, end): the map's segment list (the run addresses), each with bytes."""
    segs = {}
    for l in open(mapfile):
        m = re.match(r"(\w+)\s+([0-9A-F]{6})\s+([0-9A-F]{6})\s+([0-9A-F]{6})", l)
        if m and int(m.group(4), 16):
            segs[m.group(1)] = (int(m.group(2), 16), int(m.group(3), 16))
    return segs


def labels(lblfile):
    out = {}
    for l in open(lblfile):
        m = re.match(r"al ([0-9A-F]+) \.(\w+)", l)
        if m:
            out.setdefault(m.group(2), int(m.group(1), 16))
    return out


def near(lbl, addr):
    best = None
    for n, v in lbl.items():
        if v <= addr and (best is None or v > best[1]):
            best = (n, v)
    return "%s+%d" % (best[0], addr - best[1]) if best and addr != best[1] else (best[0] if best else "?")


class Bank:
    def __init__(self, name, link, own, other):
        self.name = name
        self.data, self.own, self.other = (open(f + "." + name.lower(), "rb").read() for f in (link, own, other))


def check(bank, banks, segs, lbl, out):
    count = 0
    synchr = lbl["SYNCHR" if bank.name == "A" else "SYNCHB"]
    base = bank.base

    def inside(names, addr):
        return any(segs[n][0] <= addr <= segs[n][1] for n in names if n in segs)

    for name in CODE_SEGS[bank.name]:
        if name not in segs:
            continue
        pc, end = segs[name]
        m16, x16, last = False, False, []
        while pc <= end:
            off = pc - base
            op = bank.data[off]
            mode = MODES[op]
            n = FIXED.get(mode) or (3 if (mode == "imm" and m16) or (mode == "immx" and x16) else 2)
            raw = bank.data[off + 1:off + n]
            opd = int.from_bytes(raw, "little")
            own = bank.own[off + 1:off + n] != raw
            other = bank.other[off + 1:off + n] != raw
            why = None
            if op in NEVER:
                why = "%s: data in code?" % NEVER[op]
            elif op in (0x6C, 0xDC):
                why = "JMP %s: native mode reads the vector from bank 0 (JMPI)" % ("(abs)" if op == 0x6C else "[abs]")
            elif op == 0x9A and last[-3:] != [0xC2, 0x10, 0xAA]:
                why = "TXS outside TXSS"
            elif op in (0x1B, 0xFB):
                why = "%s: the stack and the mode are the start's" % ("TCS" if op == 0x1B else "XCE")
            elif mode in DATA_ABS and op not in NOT_DATA:
                if own or other:
                    why = "absolute operand $%04X into code: a table read through DBR (CS)" % opd
                elif not inside(RAM_SEGS, opd) and op != 0x2C:
                    why = "absolute operand $%04X outside the workspace's RAM" % opd
            elif mode in DATA_LONG or mode in ("jsl", "jml"):
                if not (mode == "jsl" and opd == OS_CALL) and not (mode in DATA_LONG and (inside(("FARRAM",), opd) or opd in OOAP)):
                    if not any(b.base <= opd < b.base + len(b.data) for b in banks):
                        why = "long operand $%06X outside both code banks" % opd
                    elif mode in ("jsl", "jml") and not inside(CODE_SEGS["A"] + CODE_SEGS["B"], opd):
                        why = "%s $%06X: not code" % (mode.upper(), opd)
            elif mode in ("jsr", "jmp"):
                if other or not own or not inside(CODE_SEGS[bank.name], (pc & 0xFF0000) | opd):
                    why = "%s $%04X: outside this bank's code" % (mode.upper(), opd)
            elif other and n == 3:
                why = "operand $%04X moves with the other code bank" % opd
            if why:
                out.append("%s %s $%06X %s: %s" % (bank.name, name, pc, near(lbl, pc), why))
            count += 1
            if op == 0xC2:
                m16 |= bool(raw[0] & 0x20)
                x16 |= bool(raw[0] & 0x10)
            elif op == 0xE2:
                m16 &= not (raw[0] & 0x20)
                x16 &= not (raw[0] & 0x10)
            elif op == 0x28:  # PLP: the macros' (JMPI) give back the 8-bit widths they found
                m16 = x16 = False
            last = (last + [op] + list(raw))[-4:]
            pc += n
            if op == 0x20 and (base & 0xFF0000) | opd == synchr:
                pc += 1
        if pc != end + 1:
            out.append("%s %s: the disassembly ran past the segment's end" % (bank.name, name))
    for name in TABLE_SEGS[bank.name]:
        for a in range(segs[name][0], segs[name][1] + 1):
            if bank.data[a - base] != bank.other[a - base]:
                out.append("%s %s $%06X %s: moves with the other code bank" % (bank.name, name, a, near(lbl, a)))
    return count


def main():
    if len(sys.argv) != 4:
        sys.exit("usage: native.py LINK SHIFTA SHIFTB")
    link, sa, sb = sys.argv[1:]
    segs, lbl = segments(link + ".map"), labels(link + ".lbl")
    banks = [Bank("A", link, sa, sb), Bank("B", link, sb, sa)]
    for b in banks:
        b.base = segs["CODE" if b.name == "A" else "CODEB"][0] & 0xFF0000
    out = []
    counts = [check(b, banks, segs, lbl, out) for b in banks]
    for l in out:
        print(l)
    print("native.py: %d instructions in code bank A, %d in B, %d problems" % (counts[0], counts[1], len(out)))
    return 1 if out else 0


if __name__ == "__main__":
    sys.exit(main())
