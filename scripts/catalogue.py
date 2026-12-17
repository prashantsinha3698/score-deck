#!/usr/bin/env python3
"""Writes Sources/ScoreDeckCore/CatalogueClubs.swift: every football club ScoreDeck can follow, with each service's own id.

Run it each August, when clubs go up and down, then read the pairs it prints. The services spell names differently
("Barça", "Barcelona", "FC Barcelona"), so it pairs them by likeness within one league and a person must check the result.
Needs the football-data and PitchAPI keys in .env. Takes about a minute, because football-data allows 10 requests a minute.
"""
import difflib, json, os, re, sys, time, unicodedata
os.environ.setdefault("SSL_CERT_FILE", "/etc/ssl/cert.pem")  # Python from python.org has no certificates of its own
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LEAGUES = [("PL", "eng.1", "l_4WFCIZ"), ("PD", "esp.1", "l_0ErfuF"), ("BL1", "ger.1", "l_1Isor4"), ("SA", "ita.1", "l_0ALvwF"), ("FL1", "fra.1", "l_3FJFUl"),
           ("DED", "ned.1", "l_4H43wr"), ("PPL", "por.1", "l_4QexZg"), ("ELC", "eng.2", "l_4DWyTT"), ("BSA", "bra.1", "l_1D8Xrl")]
# What each club is called where likeness is not enough.
SAME = {"atleti": "atletico madrid", "barca": "barcelona", "psg": "paris saint germain", "mineiro": "atletico mg", "paranaense": "athletico pr", "athletico paranaense": "athletico pr", "hsv": "hamburg",
        "hamburger": "hamburg", "1 koln": "cologne", "bayern": "bayern munich", "bayern munchen": "bayern munich", "inter": "internazionale", "rennes": "stade rennais", "qpr": "queens park rangers",
        "amadora": "estrela", "estrela da amadora": "estrela", "vitoria": "vitoria", "m gladbach": "borussia monchengladbach", "sittard": "fortuna sittard", "az": "az alkmaar", "den haag": "ado den haag",
        "lyon": "lyon", "olympique lyon": "lyon", "santander": "racing santander", "vitoria sc": "vitoria de guimaraes", "sl benfica": "benfica", "nec": "nec nijmegen", "ajax": "ajax amsterdam"}

def plain(name):
    text = unicodedata.normalize("NFKD", name.replace("ø", "o")).encode("ascii", "ignore").decode().lower()
    text = " ".join(re.sub(r"[^a-z0-9]+", " ", text).split())
    if text in SAME: return SAME[text]
    text = " ".join(w for w in text.split() if w not in ("fc", "sc", "afc", "ac", "as", "rc", "cd", "c", "d", "sv", "vfb", "tsg", "aj")) or text
    return SAME.get(text, text)
def alike(a, b):
    a, b = plain(a), plain(b)
    return 2 if a == b else 1 + len(min(a, b, key=len)) / 100 if a in b or b in a else difflib.SequenceMatcher(None, a, b).ratio()
def pair(ours, theirs):
    """Best matches first, each used once."""
    found, used = {}, set()
    for score, a, b in sorted(((max(alike(x, names) for x in ours[a]), a, b) for a in ours for b, names in theirs.items()), reverse=True):
        if a not in found and b not in used: found[a] = (b, score); used.add(b)
    return found

def main():
    keys = dict(line.strip().split("=", 1) for line in open(f"{ROOT}/.env") if "=" in line and not line.startswith("#"))
    key = lambda part: next(v.strip(" \"'") for k, v in keys.items() if part in k.lower())
    def get(url, **headers):
        return json.load(urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "ScoreDeck/1.0", **headers}), timeout=40))
    rows, doubtful = [], []
    for code, espn, pitch in LEAGUES:
        clubs = {t["id"]: t for t in get(f"https://api.football-data.org/v4/competitions/{code}/teams", **{"X-Auth-Token": key("football")})["teams"]}
        theirs = {t["team"]["id"]: t["team"]["displayName"] for t in get(f"https://site.api.espn.com/apis/site/v2/sports/soccer/{espn}/teams?limit=60")["sports"][0]["leagues"][0]["teams"]}
        live = {}
        for match in get(f"https://api.pitchapi.dev/v1/leagues/{pitch}/matches?status=all", **{"X-API-KEY": key("pitch")})["data"]["matches"]:
            for side in ("home_team", "away_team"): live[match[side]["id"]] = match[side]["name"]
        names = {i: [t["shortName"], t["name"]] for i, t in clubs.items()}
        a, b = pair(names, theirs), pair(names, live)
        print(f"\n{code}: {len(clubs)} clubs, {len(theirs)} at ESPN, {len(live)} at PitchAPI")
        for i, club in sorted(clubs.items(), key=lambda c: theirs.get(a.get(c[0], ("",))[0], "")):
            e, p = a.get(i, ("", 0)), b.get(i, ("", 0))
            name = theirs.get(e[0], club["shortName"])
            print(f"  {club['name']:38} {name:28} {live.get(p[0], '?')}")
            if min(e[1], p[1]) < 0.8: doubtful.append(f"{club['name']} = {name} = {live.get(p[0], '?')}")
            # Two clubs have only "RC " and "CD ", which say nothing.
            tla = club["tla"] or ""
            club["tla"] = tla if tla == tla.strip() else name[:3].upper()
            also = ", ".join(dict.fromkeys(n for n in (club["shortName"], club["name"], club["tla"]) if n and n != name))
            rows.append(f"{code}|{i}|{e[0]}|{p[0]}|{name}|{club['tla'] or ''}|{also}")
        time.sleep(7)
    print("\nCheck these:\n  " + "\n  ".join(doubtful))
    with open(f"{ROOT}/Sources/ScoreDeckCore/CatalogueClubs.swift", "w") as file:
        file.write("// Written by scripts/catalogue.py. Run that again instead of editing this.\n\nextension Catalogue {\n"
                   "    /// League | football-data.org | ESPN | PitchAPI | name | short name | other names\n    static let clubs = \"\"\"\n"
                   + "".join(f"    {row}\n" for row in rows) + "    \"\"\"\n}\n")

if __name__ == "__main__": main()
