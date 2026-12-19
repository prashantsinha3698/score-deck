#!/usr/bin/env python3
"""Writes Sources/ScoreDeckCore/CatalogueWikidata.swift: each club's number on Wikidata, where the app looks up its manager.

Run it after catalogue.py, then read the pairs it prints. Anything marked <<< is a guess a person must check.
Needs no key. It sends one request for each country, with a pause between them.
"""
import json, subprocess, time
import catalogue as C

LANDS = {"PL": "Q145 wd:Q21 wd:Q25", "PD": "Q29", "BL1": "Q183", "SA": "Q38", "FL1": "Q142 wd:Q235", "DED": "Q55 wd:Q29999", "PPL": "Q45", "BSA": "Q155"}
# Where likeness picks the wrong one.
FIXED = {"160": "Q483020", "6851": "Q1051013"}  # Paris Saint-Germain and Paris FC
QUERY = """SELECT ?c ?links ?espn (GROUP_CONCAT(DISTINCT ?n; separator="|") AS ?names) WHERE { VALUES ?land { wd:%s } VALUES ?t { wd:Q476028 wd:Q103229495 }
?c wdt:P17 ?land ; wdt:P31 ?t ; wikibase:sitelinks ?links . FILTER(?links > 18) ?c rdfs:label|skos:altLabel ?n . FILTER(LANG(?n) IN ("en", "mul", "es")) OPTIONAL { ?c wdt:P13590 ?espn } } GROUP BY ?c ?links ?espn"""

def ask(query):
    for _ in range(5):
        reply = subprocess.run(["curl", "-s", "-A", "ScoreDeck catalogue script", "-H", "Accept: application/sparql-results+json", "--data-urlencode", "query=" + query, "https://query.wikidata.org/sparql"], capture_output=True, text=True).stdout
        try: return json.loads(reply)["results"]["bindings"]
        except ValueError: time.sleep(20)
    raise SystemExit("Wikidata did not answer")

def main():
    clubs = [line.strip().split("|") for line in open(f"{C.ROOT}/Sources/ScoreDeckCore/CatalogueClubs.swift") if line.count("|") >= 6 and "///" not in line]
    pools = {}
    for code, land in LANDS.items():
        pools[code] = {row["c"]["value"].split("/")[-1]: {k: v["value"] for k, v in row.items()} for row in ask(QUERY % land)}
        time.sleep(3)
    pools["ELC"], found = pools["PL"], {}
    for code, pool in pools.items():
        ours = {c[2]: [c[4]] + [n.strip() for n in c[6].split(",") if len(n.strip()) > 3] for c in clubs if c[0] == code}
        scored = sorted(((max(C.alike(a, b) for a in names for b in row["names"].split("|")), int(row["links"]), espn, item) for espn, names in ours.items() for item, row in pool.items()), reverse=True)
        known, used = {row["espn"]: item for item, row in pool.items() if "espn" in row}, set(FIXED.values())
        for score, _, espn, item in scored:
            if espn in found or item in used: continue
            found[espn] = FIXED.get(espn) or known.get(espn) or item
            used.add(found[espn])
            print(code, ours[espn][0], found[espn], pool[found[espn]]["names"].split("|")[0], "" if score >= 2 or espn in FIXED or espn in known else "<<<")
    rows = " ".join(f"{espn}:{item}" for espn, item in sorted(found.items(), key=lambda pair: int(pair[0])))
    lines, line = [], ""
    for word in rows.split():
        if len(line) + len(word) > 180: lines.append(line); line = ""
        line = f"{line} {word}".strip()
    with open(f"{C.ROOT}/Sources/ScoreDeckCore/CatalogueWikidata.swift", "w") as file:
        file.write('// Written by scripts/managers.py. Run that again instead of editing this.\n\nextension Catalogue {\n    /// Each club\'s number on Wikidata, by its ESPN number.\n    static let wikidata: [String: String] = Dictionary(uniqueKeysWithValues: """\n        '
                   + " \\\n        ".join(lines + [line]) + '\n        """.split(separator: " ").map { pair in\n            let part = pair.split(separator: ":")\n            return (String(part[0]), String(part[1]))\n        })\n}\n')

if __name__ == "__main__": main()
