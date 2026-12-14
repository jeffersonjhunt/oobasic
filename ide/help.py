"""The IDE's help text, BASIC.TXT, from help.txt (docs/basic-ide.md, section 6), checked; oodos's mkhelp.py then makes
BASIC.HLP from it, the file D-Flat's help box reads.

    python3 -I ide/help.py help.txt IBMRES.ASM GWDATA.ASM basic.c [utils.c...] OUT.TXT
    python3 -I ide/help.py --lint PART.TXT NAMES.TXT     # a part alone; NAMES.TXT the other pages' names, a line each

help.txt is D-Flat's help text (mkhelp.py's first comment has the format: "<name>" starts a page, then its title line
and its text), with these, which BASIC.TXT keeps for mkhelp.py:

  - "{WORD}" is a link to the page WORD, shown as WORD; "{text|NAME}" a link to NAME shown as text. mkhelp.py makes
    each D-Flat's "[..text]<NAME>" (from OODOS 2.8; oobasic#1: one tool makes every book's links); this script checks
    them.
  - "[=]WORD, WORD" among a page's first lines: the words that find it in OODOS's HELP (HELP UNDO), for pages that
    aren't found by their names (a keyword's page is: its name is its word). mkhelp.py keeps them out of the text.

and one it makes:

  - The index: HelpIndex, the page Shift+F1 opens, names its parts, and the parts after it list every page but
    themselves, each part at most 45 links (D-Flat's help box keeps 50 a page) in 20 rows (what it shows unscrolled), chained by Prev and Next.

The keyword pages (each word of OOBASIC's own table, RESLST and RESLSX in IBMRES.ASM, and the pages KEYWORDS adds)
are chained A to Z by Prev and Next, and the error pages ("Error N") by number, where a page names no Prev or Next
of its own.

It fails, saying where, unless: each word of OOBASIC's table has a page (ALIAS: the page of a word written another
way); each error of GWDATA.ASM's ERRTAB has its page, "Error N", whose title starts with the message; each item of
the C files' menus (its ID; its title written, NULL or an array's name) and each of their dialogs (its name) has a
page; each page has text; no two pages have one name (D-Flat takes names without case); each link names a page; a
page has at most 50 links; a name is at most 29 characters and holds no "?" (D-Flat's wild card); no text line starts
with "<"; a line shows at most 70 characters and holds at most 150 with its links made. mkhelp.py counts a line with
{} links as wide as it shows; any other line's width less 4 for each "[" and less each "<...>", so such a line with
"[" or "<" that aren't a link's gets blanks at its end to make up for it, so its page is wide enough.

Copyright (c) 2024–2026 Jefferson J. Hunt. Released under the MIT License.
"""
import re
import sys

# Words of OOBASIC's table whose page has another name.
ALIAS = {"GO TO": "GOTO", "SPC(": "SPC", "TAB(": "TAB"}
# Keyword pages for forms that aren't words of the table by themselves.
KEYWORDS = ["INPUT$", "LINE INPUT", "ON ERROR", "DEF FN", "DEF SEG", "DEF USR"]
# D-Flat's own commands the IDE's menus take (commands.h), and dialogs of D-Flat's the IDE opens.
DFLAT_DIALOGS = ["FileOpen", "SaveAs", "SearchTextDB", "ReplaceTextDB", "InputBoxDB", "Windows", "Display",
                 "CompareDB"]
PART_LINKS = 45
PART_ROWS = 20                          # the rows D-Flat's help box shows before it scrolls
MAX_LINKS = 50
MAX_WIDTH = 70


def fail(msg):
    sys.exit("help.py: " + msg)


def table_words(ibmres):
    """OOBASIC's reserved words, from RESLST and RESLSX's Q and QF lines."""
    return re.findall(r'^\s+QF?\s+"([^"]+)"', ibmres, re.M)


def table_errors(gwdata):
    """ERRTAB's messages by number: 1 up, then 50 up after "WEND without WHILE" (30), as ERRTAB counts them."""
    body = gwdata[gwdata.index("ERRTAB:"):]
    body = body[:body.index("\n\n")]
    errs = {}
    for msg, num in re.findall(r'\.byte\s+"([^"]*)", 0\s*;\s*(\d+)', body):
        if msg != "?":
            errs[int(num)] = msg
    return errs


def menu_names(basic_c):
    """The IDs of basic.c's menu items, and its dialogs' names."""
    # (NULL: a title filled in later; a name: a title kept in an array, changed as Basic runs)
    ids = re.findall(r'SELECTION\(\s*(?:"[^"]*"|NULL|[a-z_]\w*),\s*(ID_\w+)', basic_c)
    dbs = re.findall(r'DIALOGBOX\(\s*(\w+)\s*\)', basic_c)
    return ids, dbs


def parse(text):
    """The pages: (name, head lines, title, body lines), from D-Flat's help text; ';' lines dropped."""
    pages, cur = [], None
    for n, line in enumerate(text.split("\n"), 1):
        if line.startswith(";"):
            continue
        if line.startswith("<end>"):
            break
        if line.startswith("<"):
            if ">" not in line:
                fail("line %d: a page's name with no '>'" % n)
            cur = {"name": line[1:line.index(">")], "head": [], "title": None, "body": [], "line": n}
            pages.append(cur)
            continue
        if cur is None:
            if line.strip():
                fail("line %d: text before the first page" % n)
            continue
        if cur["title"] is None:
            if line.startswith("["):
                cur["head"].append(line)
            else:
                cur["title"] = line
            continue
        cur["body"].append(line)
    for p in pages:
        while p["body"] and not p["body"][-1].strip():
            p["body"].pop()
    return pages


LINK = re.compile(r"\{([^{}|]+)(?:\|([^{}]+))?\}")


def expand(line):
    """{WORD} and {text|NAME} made D-Flat's links; the targets named."""
    targets = []

    def one(m):
        shown, name = m.group(1), m.group(2) or m.group(1)
        targets.append(name)
        return "[..%s]<%s>" % (shown, name)
    return LINK.sub(one, line), targets


def shown(line):
    """What D-Flat shows of a line: its links' text."""
    return re.sub(r"\[\.\.([^\]]*)\]<[^>]*>", r"\1", line)


def mk_width(line):
    """mkhelp.py's width of a line (its '\\n' counted)."""
    width = len(line) + 1 - 4 * line.count("[")
    at = line.find("<")
    while at >= 0:
        gt = line.find(">", at)
        if gt < 0:
            break
        width -= gt - at + 1
        at = line.find("<", gt)
    return width


def padded(line):
    """The line with blanks at its end, if mkhelp.py would count it narrower than it shows."""
    short = len(shown(line)) + 1 - mk_width(line)
    return line + " " * short if short > 0 else line


def page_text(p):
    out = ["<%s>" % p["name"]] + p["head"] + [p["title"]] + p["body"]
    return "\n".join(out)


def chain(pages, names):
    """Prev and Next through `names`' pages, in that order, where a page has none of its own."""
    by = {p["name"]: p for p in pages}
    for i, n in enumerate(names):
        p = by[n]
        if any(h.startswith("[<<]") or h.startswith("[>>]") for h in p["head"]):
            continue
        if i:
            p["head"].append("[<<]<%s>" % names[i - 1])
        if i + 1 < len(names):
            p["head"].append("[>>]<%s>" % names[i + 1])


def index_parts(pages, keyword_names, error_pages):
    """The index's parts: the keywords in four columns, then the rest by title in two, PART_LINKS links a part."""
    def entry_key(s):
        return re.sub(r"[^A-Z0-9 ]", "", s.upper()) or s

    kw = sorted(keyword_names, key=lambda n: (entry_key(n), n))
    errs = [(p["name"], "%s %s" % (p["name"].split()[1], p["title"].split(" (error")[0])) for p in error_pages]
    rest = sorted(((p["name"], p["title"]) for p in pages if p["name"] not in set(keyword_names)
                   and p not in error_pages), key=lambda e: entry_key(e[1]))
    parts = []

    def cut(entries, label, cols, colw, shown_of):
        per = min(PART_LINKS, cols * PART_ROWS)
        for at in range(0, len(entries), per):
            chunk = entries[at:at + per]
            first, last = shown_of(chunk[0]), shown_of(chunk[-1])
            rows = (len(chunk) + cols - 1) // cols
            body = [""]
            for r in range(rows):
                line = " "
                for c in range(cols):
                    i = c * rows + r
                    if i >= len(chunk):
                        break
                    name, text = chunk[i]
                    cell = "[..%s]<%s>" % (text, name)
                    line += cell + " " * max(1, colw - len(text))
                body.append(line.rstrip())
            parts.append({"label": "%s: %s to %s" % (label, first, last), "body": body})

    cut([(n, n) for n in kw], "Statements, functions and operators", 4, 16, lambda e: e[1])
    cut(rest, "The IDE and topics", 2, 33, lambda e: e[1].split(",")[0].split(" (")[0][:20])
    cut(errs, "Errors", 2, 34, lambda e: e[1].split()[0])
    out = []
    for i, part in enumerate(parts):
        out.append({"name": "Index %d" % (i + 1), "head": [], "title": "Index, part %d of %d" % (i + 1, len(parts)),
                    "body": [" " + part["label"]] + part["body"], "line": 0, "label": part["label"]})
    return out


def lint(src, known):
    """A part of help.txt checked alone: its pages' text, widths and links (to its own pages or those in `known`)."""
    with open(src, encoding="ascii") as f:
        pages = parse(f.read())
    with open(known, encoding="ascii") as f:
        have = {l.strip() for l in f if l.strip()} | {p["name"] for p in pages}
    for p in pages:
        if not p["title"] or not any(l.strip() for l in p["body"]):
            fail("page %s: no title or no text" % p["name"])
        for l in p["body"]:
            l, targets = expand(l)
            for t in targets:
                if t not in have:
                    fail("page %s: a link to %r, which isn't a page" % (p["name"], t))
            if l.startswith("<") or "{" in l or "}" in l or len(shown(l)) > MAX_WIDTH or len(l) > 150:
                fail("page %s: a line starts with '<', has a stray brace, or is too long: %r" % (p["name"], l))
        if sum(l.count("{") for l in p["body"]) > MAX_LINKS:
            fail("page %s: too many links" % p["name"])
    print("help.py: %d pages, no faults" % len(pages))


def main(argv):
    if len(argv) == 3 and argv[0] == "--lint":
        return lint(argv[1], argv[2])
    if len(argv) < 5:
        sys.exit("usage: help.py help.txt IBMRES.ASM GWDATA.ASM basic.c [utils.c...] OUT.TXT")
    src, ibmres, gwdata, c_files, out = argv[0], argv[1], argv[2], argv[3:-1], argv[-1]
    with open(src, encoding="ascii") as f:
        pages = parse(f.read())
    with open(ibmres, encoding="latin-1") as f:
        words = table_words(f.read())
    with open(gwdata, encoding="latin-1") as f:
        errors = table_errors(f.read())
    ids, dbs = [], []
    for c_file in c_files:
        with open(c_file, encoding="latin-1") as f:
            i, d = menu_names(f.read())
        ids += i
        dbs += d
    if len(words) < 150 or len(errors) < 50:
        fail("the tables read too short: %d words, %d errors" % (len(words), len(errors)))

    names = [p["name"] for p in pages]
    seen = {}
    for p in pages:
        key = p["name"].upper()
        if key in seen:
            fail("line %d: page %s named twice (line %d), as D-Flat takes names" % (p["line"], p["name"], seen[key]))
        seen[key] = p["line"]
        if len(p["name"]) > 29 or "?" in p["name"] or not p["name"]:
            fail("line %d: page name %r: at most 29 characters, no '?'" % (p["line"], p["name"]))
        if not p["title"]:
            fail("line %d: page %s has no title" % (p["line"], p["name"]))
        if not any(l.strip() for l in p["body"]):
            fail("line %d: page %s has no text" % (p["line"], p["name"]))
    have = set(names)
    keyword_names = []
    for w in words:
        n = ALIAS.get(w, w)
        if n not in have:
            fail("OOBASIC's word %s has no page %s" % (w, n))
        if n not in keyword_names:
            keyword_names.append(n)
    for n in KEYWORDS:
        if n not in have:
            fail("no page %s" % n)
        keyword_names.append(n)
    error_pages = []
    by = {p["name"]: p for p in pages}
    for num in sorted(errors):
        n = "Error %d" % num
        if n not in have:
            fail("error %d, %s, has no page %s" % (num, errors[num], n))
        if not by[n]["title"].startswith(errors[num]):
            fail("page %s's title should start %r" % (n, errors[num]))
        error_pages.append(by[n])
    for n in ids + dbs + DFLAT_DIALOGS + ["BASIC", "HelpIndex", "KeysHelp", "Errors"]:
        if n not in have:
            fail("no page %s (a menu item, a dialog or a page the IDE opens)" % n)

    # The index, then the chains.
    parts = index_parts([p for p in pages if p["name"] != "HelpIndex"], keyword_names, error_pages)
    hi = by["HelpIndex"]
    hi["body"] = [l for l in hi["body"]] + [""] + [" {%s|%s}" % (pt["label"], pt["name"]) for pt in parts]
    pages += parts
    chain(pages, ["HelpIndex"] + [pt["name"] for pt in parts])
    chain(pages, sorted(keyword_names, key=lambda n: (re.sub(r"[^A-Z0-9 ]", "", n.upper()), n)))
    chain(pages, [p["name"] for p in error_pages])

    have = {p["name"] for p in pages}
    lines = []
    for p in pages:
        body, links = [], 0
        for raw in p["body"]:
            l, targets = expand(raw)    # (the line as mkhelp.py makes it, checked here)
            for t in targets:
                if t not in have:
                    fail("page %s: a link to %r, which isn't a page" % (p["name"], t))
            if l.startswith("<"):
                fail("page %s: a line starts with '<': %r" % (p["name"], l))
            if len(shown(l)) > MAX_WIDTH or len(l) > 150:
                fail("page %s: a line too long (%d shown): %r" % (p["name"], len(shown(l)), shown(l)))
            if "{" in l or "}" in l:
                fail("page %s: a '{' or '}' that isn't a link: %r" % (p["name"], l))
            links += l.count("[..")
            body.append(raw if targets else padded(raw))
        if links > MAX_LINKS:
            fail("page %s: %d links, D-Flat's help box keeps %d" % (p["name"], links, MAX_LINKS))
        if len(p["title"]) > MAX_WIDTH:
            fail("page %s: its title is too long" % p["name"])
        p["body"] = body
        lines.append(page_text(p))
    with open(out, "w", encoding="ascii", newline="\n") as f:
        f.write("; BASIC.TXT, made by help.py from help.txt: edit that, not this\n")
        f.write("\n".join(lines) + "\n<end>\n")
    print("help.py: %d pages (%d keywords, %d errors, %d index parts)" % (len(pages), len(keyword_names),
                                                                           len(error_pages), len(parts)))


if __name__ == "__main__":
    main(sys.argv[1:])
