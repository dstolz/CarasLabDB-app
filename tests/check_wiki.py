#!/usr/bin/env python3
"""Check the app's wiki (the folder wiki/) against itself and against the app's source.

    python tests/check_wiki.py                      # prints "check_wiki: OK (...)"
    python tests/check_wiki.py --write-shortcuts    # writes wiki/Keyboard-Shortcuts.md again
    python tests/check_wiki.py --self-test          # each check finds the fault made for it

wiki/ holds exactly what the GitHub wiki holds: one Markdown file per page,
_Sidebar.md, _Footer.md, and help-topics.json, the map the app's Help (F1)
reads (CarasLabDBApp.helpUrl). Checked, without the network:

  * every topic the app names is in the map, and every window opens one;
  * every entry of the map, and every link inside the wiki, leads to a page
    and a heading that exist (a heading's anchor is made as GitHub makes it);
  * every page is in _Sidebar.md;
  * every label written in bold is a text of the app's source, so a button
    that is renamed is renamed here too;
  * Keyboard-Shortcuts.md is what showShortcutHelp.m lists, and every
    shortcut in the other pages is in one of its lists;
  * nothing that must not be public: an IPv4 address, an e-mail address, a
    Google document, a network path, an animal's id that is no example.

Standard library only. Exit 0 when all is well, 1 with one line per problem.
"""
import glob
import json
import os
import re
import sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHORTCUTS = "Keyboard-Shortcuts"
# The windows, in the order of the shortcut page: the name in showShortcutHelp, the
# file that takes its keys, the heading and the page about it.
WINDOWS = [
    ("main", "CarasLabDBApp", "The main window", "The-Main-Window"),
    ("login", "loginDialog", "Signing in", "Starting-the-App#sign-in"),
    ("form", "pFormDialog", "Forms", "Adding-and-Editing-Records#how-the-forms-work"),
    ("project", "showProjectEditor", "Project", "Adding-and-Editing-Records#projects"),
    ("tags", "showTagEditor", "Tags", "Tags-and-Variables#tags"),
    ("variables", "showVariableEditor", "Variables", "Tags-and-Variables#variables"),
    ("retract", "showRetractDialog", "Retract", "Correcting-and-Retracting#retract"),
    ("husbandry", "showHusbandryEntry", "Daily husbandry", "Daily-Husbandry"),
    ("fileaccess", "showFileAccessDialog", "File location", "Files-on-Lab-Storage#locate-a-file"),
    ("findfile", "showFindFileDialog", "Find missing files", "Files-on-Lab-Storage#find-missing-files"),
    ("transfer", "showFileTransferDialog", "Copy or move files", "Files-on-Lab-Storage#copy-or-move-files"),
    ("copies", "showArtifactCopyDialog", "Copies of a file", "Files-on-Lab-Storage#copies-of-a-file"),
    ("disposition", "showFileDispositionDialog", "File disposition", "Files-on-Lab-Storage#file-disposition"),
    ("scandirs", "showScanDirectoriesDialog", "Scan directories", "Scan-Directories"),
    ("integrity", "showIntegrityReport", "Integrity report", "Integrity-Report"),
    ("chat", "showChatWindow", "Ask the database", "Ask-the-Database"),
    ("export", "exportToWorkspace", "Export to workspace", "Export-and-Custom-SQL#export-a-table"),
]
KEYS = re.compile(r"((?:Ctrl\+(?:Shift\+)?)?(?:F1|[A-Z?]|Enter(?: / Tab)?|Esc|Delete|Up)) {2,}(.*)")
FORBIDDEN = [
    ("an IPv4 address", re.compile(r"\b\d{1,3}(?:\.\d{1,3}){3}\b")),
    ("an e-mail address", re.compile(r"[\w.+-]+@[\w-]+\.[\w.]+")),
    ("a Google document", re.compile(r"(?:docs|drive|sheets)\.google\.com|/spreadsheets/|/document/d/")),
    ("a network path", re.compile(r"(?<!\\)\\\\[A-Za-z0-9]")),
    ("an animal's id that is no example",
     re.compile(r"\bSUBJ-ID-(?!0(?:12[0-9]|421)\b)\d+")),
]


def slug(heading):
    """The anchor GitHub gives a heading (before a repeated one gets its -1, -2, ...)."""
    text = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", heading.strip())     # a link's text
    text = re.sub(r"[`*]", "", text).lower()
    return re.sub(r"[^\w\- ]", "", text).replace(" ", "-")


def without_code(text):
    """TEXT without its code: neither a heading, a link nor a label is looked for in it."""
    return re.sub(r"`[^`\n]*`", "", re.sub(r"^```.*?^```", "", text, flags=re.S | re.M))


def anchors(text):
    found, seen = [], {}
    for line in re.sub(r"^```.*?^```", "", text, flags=re.S | re.M).splitlines():
        m = re.match(r"#{1,6} +(.*?)#* *$", line)
        if m:
            s = slug(m[1])
            n = seen.get(s, 0)
            seen[s] = n + 1
            found.append(f"{s}-{n}" if n else s)
    return found


def shortcut_lists(source):
    """{window: [(keys, what it does)]} and the lines every window has, from showShortcutHelp.m."""
    lists = {}
    for name, body in re.findall(r'case "(\w+)"\s*lines = \[(.*?)"\];', source, flags=re.S):
        rows = []
        for line in re.findall(r'"((?:[^"]|"")*)"', body + '"'):
            line = line.replace('""', '"')
            if not line:
                break                       # notes follow
            m = KEYS.fullmatch(line)
            if m:
                rows.append([m[1], m[2]])
            elif line.startswith("     ") and rows:
                rows[-1][1] += " " + line.strip()
            else:
                break
        lists[name] = [tuple(row) for row in rows]
    common = source[source.rindex("lines = [lines;"):]
    return lists, [m.groups() for m in map(KEYS.fullmatch, re.findall(r'"([^"]*)"', common)) if m]


def shortcut_page(source):
    lists, common = shortcut_lists(source)

    def table(rows):
        return ["| Keys | What they do |", "|---|---|"] + [
            f"| `{keys}` | {what.replace('|', chr(92) + '|')} |" for keys, what in rows]

    out = ["# Keyboard shortcuts", "",
           "The same lists as in the app: **Shortcuts** (Ctrl+?) shows the one of the window",
           "you are in.", "",
           "A key acts while no text box has the cursor. Click a list or a button first, or",
           "press Tab to leave the box.", "",
           "## Every window", "", *table(common), ""]
    for name, _, heading, page in WINDOWS:
        out += [f"## {heading}", "", f"[More about it]({page})", "", *table(lists[name]), ""]
    return "\n".join(out[:-1]) + "\n"


def read_all():
    def read(path):
        with open(path, encoding="utf-8") as f:
            return f.read().replace("\r\n", "\n")
    wiki = {os.path.basename(p)[:-3]: read(p) for p in glob.glob(os.path.join(REPO, "wiki", "*.md"))}
    app = {os.path.basename(p)[:-2]: read(p) for p in glob.glob(os.path.join(REPO, "@CarasLabDBApp", "*.m"))}
    topics = json.loads(read(os.path.join(REPO, "wiki", "help-topics.json")))["topics"]
    return wiki, app, topics


def problems(wiki, app, topics):
    bad = []
    pages = {name: anchors(text) for name, text in wiki.items() if not name.startswith("_")}
    lists, common = shortcut_lists(app["showShortcutHelp"])

    # the map, and the topics the app names
    keys = [t["topic"] for t in topics]
    for k in sorted({k for k in keys if keys.count(k) > 1}):
        bad.append(f"help-topics.json: {k} is there twice")
    for t in topics:
        if set(t) != {"topic", "page", "anchor", "label"} or not all(isinstance(v, str) and v for v in t.values()):
            bad.append(f"help-topics.json: {t} is not a topic, page, anchor and label")
        elif t["page"] not in pages:
            bad.append(f"help-topics.json: {t['topic']}: no page {t['page']}")
        elif t["anchor"] not in pages[t["page"]]:
            bad.append(f"help-topics.json: {t['topic']}: {t['page']} has no heading #{t['anchor']}")
    for name, source in sorted(app.items()):
        code = "\n".join(line for line in source.splitlines() if not line.lstrip().startswith("%"))
        for k in sorted(set(re.findall(r'"(app(?:\.[a-z]+)+)"', code)) - set(keys)):
            bad.append(f"{name}.m names the topic {k}, which is not in help-topics.json")
    for name, file, _, _ in WINDOWS:
        m = re.search(r"function onKey(?:Press)?\(.*?\n\s*function ", app[file], flags=re.S)
        if not m or not re.search(r'key == "f1"\n\s*(?:CarasLabDBApp\.openHelp\(|obj\.onHelp\(\))', m[0]):
            bad.append(f"{file}.m: F1 does not open the help of window '{name}'")
    if set(lists) != {w[0] for w in WINDOWS}:
        bad.append("the windows of showShortcutHelp.m are not those of WINDOWS here")

    # links
    listed = set()
    for name, text in sorted(wiki.items()):
        for target in re.findall(r"\]\(([^)\s]+)\)", without_code(text)):
            if re.match(r"https://", target):
                continue
            page, _, anchor = target.partition("#")
            page = page or name
            if name == "_Sidebar":
                listed.add(page)
            if page not in pages:
                bad.append(f"{name}: the link {target} leads to no page")
            elif anchor and anchor not in pages[page]:
                bad.append(f"{name}: the link {target} leads to no heading")
    for name in sorted(set(pages) - listed):
        bad.append(f"{name} is not in _Sidebar.md")

    # labels and shortcuts are the app's
    source = "\n".join(line for text in app.values() for line in text.splitlines()
                       if not line.lstrip().startswith("%"))
    known = {k for rows in [*lists.values(), common] for k, _ in rows} | {"Ctrl+?"}
    for name in sorted(pages):
        prose = without_code(wiki[name])
        for label in sorted(set(re.findall(r"\*\*(.+?)\*\*", prose, flags=re.S))):
            label = " ".join(label.split())
            if not re.search(r"""["'(]""" + re.escape(label) + r"""(?:["':)]| \()""", source) \
                    and f'"{label}' not in source:
                bad.append(f"{name}: **{label}** is no text of the app")
        for k in sorted(set(re.findall(r"Ctrl\+(?:Shift\+)?(?:Enter|Delete|Up|[A-Z?])", prose)) - known):
            bad.append(f"{name}: {k} is in no list of shortcuts")
    if wiki.get(SHORTCUTS) != shortcut_page(app["showShortcutHelp"]):
        bad.append(f"{SHORTCUTS}.md is not what showShortcutHelp.m lists "
                   "(python tests/check_wiki.py --write-shortcuts)")

    for name, text in sorted(wiki.items()):
        for what, pattern in FORBIDDEN:
            for m in pattern.finditer(text):
                bad.append(f"{name}: {what}: {m[0]}")
    return bad


def self_test():
    for heading, anchor in [("Copy or move files", "copy-or-move-files"), ("What's new?", "whats-new"),
                            ("Export → WS", "export--ws"), ("`lab.event` & more", "labevent--more"),
                            ("A [link](Home) here", "a-link-here"), ("snake_case - x", "snake_case---x")]:
        assert slug(heading) == anchor, (heading, slug(heading))
    assert anchors("# A\n```\n# no\n```\n## A\n### A ##\n") == ["a", "a-1", "a-2"]

    wiki, app, topics = read_all()
    assert problems(wiki, app, topics) == [], problems(wiki, app, topics)

    def faulty(expected, page=None, add="", file=None, old="", new="", more_topics=()):
        w, a = dict(wiki), dict(app)
        if page:
            w[page] = w.get(page, "") + add
        if file:
            assert old in a[file], (file, old)
            a[file] = a[file].replace(old, new)
        found = problems(w, a, topics + list(more_topics))
        assert any(expected in p for p in found), (expected, found)

    faulty("leads to no page", "Home", "\n[x](No-Such-Page)\n")
    faulty("leads to no heading", "Home", "\n[x](Glossary#nothing)\n")
    faulty("is not in _Sidebar.md", "Orphan", "# Orphan\n")
    faulty("is no text of the app", "Home", "\n**Frobnicate…**\n")
    faulty("is no text of the app", file="buildUI", old='"Husbandry…"', new='"Renamed…"')
    faulty("is in no list of shortcuts", "Home", "\nCtrl+Shift+Q\n")
    faulty("is not what showShortcutHelp.m lists", file="showShortcutHelp",
           old="Refresh the current tab", new="Something else")
    faulty("which is not in help-topics.json", file="showTagEditor", old='"app.tags"', new='"app.nothing"')
    faulty("does not open the help", file="showTagEditor", old='key == "f1"', new='key == "f2"')
    faulty("no page Nowhere", more_topics=[{"topic": "app.x", "page": "Nowhere", "anchor": "x", "label": "x"}])
    faulty("has no heading #x", more_topics=[{"topic": "app.x", "page": "Home", "anchor": "x", "label": "x"}])
    faulty("is there twice", more_topics=[topics[0]])
    faulty("an IPv4 address", "Home", "\n10.1.2.3\n")
    faulty("an e-mail address", "Home", "\nsomeone@example.org\n")
    faulty("a Google document", "Home", "\nhttps://docs.google.com/x\n")
    faulty("a network path", "Home", "\n\\\\server\\share\n")
    faulty("no example", "Home", "\nSUBJ-ID-0777\n")
    print("check_wiki: self-test OK")


def main():
    if sys.argv[1:] == ["--self-test"]:
        self_test()
        return 0
    if sys.argv[1:] == ["--write-shortcuts"]:
        with open(os.path.join(REPO, "@CarasLabDBApp", "showShortcutHelp.m"), encoding="utf-8") as f:
            page = shortcut_page(f.read().replace("\r\n", "\n"))
        with open(os.path.join(REPO, "wiki", SHORTCUTS + ".md"), "w", encoding="utf-8", newline="\n") as f:
            f.write(page)
        return 0
    if sys.argv[1:]:
        sys.exit(__doc__)
    wiki, app, topics = read_all()
    bad = problems(wiki, app, topics)
    for line in bad:
        print(line)
    if bad:
        return 1
    print(f"check_wiki: OK ({len(wiki) - 2} pages, {len(topics)} topics)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
