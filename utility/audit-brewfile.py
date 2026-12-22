# processes the brewfile and checks it against the public Homebrew API
#   to see if any of the formulae have been dropped. Entries that are
#   missing, disabled, or capped at an older macOS fail the audit, since any
#   of those stops `brew bundle` on a new Mac; deprecated ones (still
#   installable, but on the way out) only print a warning.


import os
import sys
import json
import http.client
import re
import time

os.chdir(os.path.dirname(os.path.abspath(__file__)))

brewfile_contents = open("../install_lists/Brewfile", "r").read()

# patterns for things to allow if they're not found in the list (for taps and things)
#   could get fancy and try to follow the taps and see if they're there, but ain't
#   nobody got time for that and I only use a few non-standard taps.
#   NB these are regex prefixes (re.match), not globs - an earlier version
#   wrote them glob-style ('^font-*'), where the * quantified the preceding
#   character and matched more than intended. font-* is gone entirely:
#   homebrew/cask-fonts merged into the main cask API in 2024, so fonts get
#   audited for real now.
allow = [
    r"^sjml/sjml/",
    r"^rcmdnk/file/",
    r"^melonamin/formulae/",
    r"^ttscoff/thelab/",
    r"^updatest/tap/",
]

brews = []
casks = []
mapps = []

for line in brewfile_contents.splitlines():
    line = line.strip()
    if len(line) == 0 or line[0] == "#":
        continue
    elements = line.split()
    if elements[0] == "brew":
        if elements[1].endswith(","):
            elements[1] = elements[1][:-1]
        brews.append(elements[1][1:-1])
    elif elements[0] == "cask":
        if elements[1].endswith(","):
            elements[1] = elements[1][:-1]
        casks.append(elements[1][1:-1])
    elif elements[0] == "mas":
        id = elements[-1]
        app_name = re.findall(r"^mas\s'([^']*)'", line)[0]
        mapps.append([app_name, id])
    else:
        pass
        # print("skipping", elements[0])


def get_url(server, url):
    hc = http.client.HTTPSConnection(server)
    hc.request("GET", url)
    resp = hc.getresponse()
    code = resp.getcode()
    if code != 200:
        raise RuntimeError(f"Could not load remote URL: {url}, status code {code}")
    return resp.read().decode("utf-8")

# a week: fresh enough to catch renames/removals, without re-downloading
#   ~30MB of catalog on every run. Delete the cached files to force a
#   fresh fetch sooner.
MAX_CACHE_AGE = 7 * 24 * 60 * 60

def get_catalog(path, url):
    stale = (
        not os.path.exists(path)
        or time.time() - os.path.getmtime(path) > MAX_CACHE_AGE
    )
    if stale:
        data = get_url("formulae.brew.sh", url)
        with open(path, "w") as fout:
            fout.write(data)
    else:
        with open(path, "r") as fin:
            data = fin.read()
    return data

formulae_json = get_catalog("./formula.json", "/api/formula.json")
cask_json = get_catalog("./cask.json", "/api/cask.json")

formula_map = {}
for f in json.loads(formulae_json):
    formula_map[f['name']] = f
    for name in (f.get('aliases') or []) + (f.get('oldnames') or []):
        formula_map.setdefault(name, f)

cask_map = {}
for c in json.loads(cask_json):
    cask_map[c['token']] = c
    for name in (c.get('old_tokens') or []):
        cask_map.setdefault(name, c)

print(f"🕵️  Checking Brewfile with {len(brews)} formulae and {len(casks)} casks...")

errs = []
warnings = []

def check_allowed(string):
    for r in allow:
        if re.match(r, string):
            return True
    return False

# the newest macOS an entry installs on, or None if it has no upper limit.
#   Homebrew only sets one once something has broken on a later release, so
#   any limit at all means a new Mac can't install it.
def macos_limit(entry):
    for req in entry.get("requirements") or []:  # formulae
        if req["name"] == "maximum_macos":
            return req["version"]
    limit = (entry.get("depends_on") or {}).get("maximum_macos")  # casks
    return ", ".join(limit["<="]) if limit else None

def check_entry(kind, name, catalog):
    if check_allowed(name):
        return
    entry = catalog.get(name)
    if entry is None:
        errs.append([kind, name])
    elif entry.get("disabled"):
        errs.append([kind, f"{name} (disabled: {entry.get('disable_reason')})"])
    elif macos_limit(entry):
        errs.append([kind, f"{name} (won't install on macOS newer than {macos_limit(entry)})"])
    elif entry.get("deprecated"):
        note = f"deprecated: {entry.get('deprecation_reason')}"
        if entry.get("disable_date"):
            note += f"; disabled on {entry['disable_date']}"
        warnings.append([kind, f"{name} ({note})"])

for b in brews:
    check_entry("brew", b, formula_map)
for c in casks:
    check_entry("cask", c, cask_map)

print(f"🕵️  Checking {len(mapps)} app listings against the Mac App Store...")
for a in mapps:
    results_json = get_url("itunes.apple.com", f"/lookup?id={a[1]}")
    results = json.loads(results_json)
    if results['resultCount'] == 0:
        errs.append(["mas", a[0]])

print()
for w in warnings:
    print(f"⚠️  {w[0]} {w[1]}")
if len(errs) == 0:
    print("🎉  Brewfile is legit!")
else:
    print("🙈  Brewfile's got issues.")
    for e in errs:
        print(f"❌  {e[0]} {e[1]}")
    sys.exit(len(errs))
