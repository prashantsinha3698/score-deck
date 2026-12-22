#!/usr/bin/env python3
"""Writes Sources/ScoreDeckCore/CatalogueNations.swift: every national football team, with ESPN's numbers for its men's and women's sides.

    python3 scripts/nations.py

ESPN's lists of the teams in each continent's qualifying say which confederation a country belongs to. Run it when a country joins or leaves.
"""
import concurrent.futures, gzip, json, pathlib, ssl, urllib.request

BASE = "https://site.api.espn.com/apis/site/v2/sports/soccer/"
MEN = {"UEFA": ["fifa.worldq.uefa", "uefa.nations"], "CONMEBOL": ["fifa.worldq.conmebol"], "CONCACAF": ["fifa.worldq.concacaf", "concacaf.nations.league"],
       "CAF": ["fifa.worldq.caf", "caf.nations_qual"], "AFC": ["fifa.worldq.afc", "afc.cupq", "afc.asian.cup"], "OFC": ["fifa.worldq.ofc"]}
WOMEN = ["uefa.w.nations", "uefa.weuro", "fifa.wwc", "fifa.wworldq.uefa", "fifa.friendly.w"]
# The name most people use, where ESPN has another.
NAMES = {"Bosnia-Herzegovina": "Bosnia and Herzegovina", "Congo DR": "DR Congo", "Kyrgyz Republic": "Kyrgyzstan", "Brunei Darussalam": "Brunei", "Sao Tome and Principe": "São Tomé and Príncipe", "Sao Tome E Principe": "São Tomé and Príncipe",
         "US Virgin Islands": "U.S. Virgin Islands"}
ALIASES = {"United States": "USA, US, America, USMNT, USWNT", "Türkiye": "Turkey", "Netherlands": "Holland", "Ivory Coast": "Côte d'Ivoire", "Czechia": "Czech Republic", "Cape Verde": "Cabo Verde", "South Korea": "Korea Republic", "North Korea": "Korea DPR",
           "Republic of Ireland": "Ireland", "Chinese Taipei": "Taiwan", "United Arab Emirates": "UAE", "Eswatini": "Swaziland", "North Macedonia": "Macedonia", "Timor-Leste": "East Timor", "China": "China PR"}


def teams(slug):
    try:
        import certifi
        context = ssl.create_default_context(cafile=certifi.where())
    except ImportError:
        context = ssl.create_default_context(cafile="/etc/ssl/cert.pem")
    request = urllib.request.Request(f"{BASE}{slug}/teams?limit=500", headers={"User-Agent": "ScoreDeck", "Accept-Encoding": "gzip"})
    data = urllib.request.urlopen(request, context=context, timeout=40).read()
    root = json.loads(gzip.decompress(data) if data[:2] == b"\x1f\x8b" else data)
    return [(t["team"]["id"], NAMES.get(t["team"]["displayName"].strip(), t["team"]["displayName"].strip()), t["team"]["abbreviation"]) for t in root["sports"][0]["leagues"][0]["teams"]]


slugs = [s for group in MEN.values() for s in group] + WOMEN
with concurrent.futures.ThreadPoolExecutor(4) as pool:
    found = dict(zip(slugs, pool.map(teams, slugs)))
men = {}
for place, lists in MEN.items():
    for slug in lists:
        for number, name, short in found[slug]:
            men.setdefault(name, (number, short, place))
men.setdefault("Russia", ("454", "RUS", "UEFA"))
women = {}
for slug in WOMEN:
    for number, name, _ in found[slug]:
        women.setdefault(name, number)
missing = [name for name in women if name not in men and name != "Catalunya"]
assert not missing and len(men) > 200 and len(women) > 100, (missing, len(men), len(women))
lines = [f"{place}|{number}|{women.get(name, '')}|{name}|{short}|{ALIASES.get(name, '')}" for name, (number, short, place) in sorted(men.items(), key=lambda item: (list(MEN).index(item[1][2]), item[0]))]
path = pathlib.Path(__file__).parent.parent / "Sources/ScoreDeckCore/CatalogueNations.swift"
path.write_text('extension Catalogue {\n    /// Made by scripts/nations.py: confederation | ESPN\'s number, men | women | name | short name | other names.\n    static let nationList = """\n' + "\n".join("    " + line for line in lines) + '\n    """\n}\n')
print(len(men), "countries,", sum(1 for name in men if name in women), "with a women's side")
