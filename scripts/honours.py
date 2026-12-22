#!/usr/bin/env python3
"""Writes the titles won by every team ScoreDeck can follow: Sources/ScoreDeckCore/HonoursData.swift and data/honours.txt.

    python3 scripts/honours.py [folder]

It reads the tables on Wikipedia's competition pages, one page at a time (about four minutes). Pages are kept in the folder, if one is given, and read from there the next time.
Run it when a competition ends. It stops if a table's count of titles and its list of years disagree, or if a page no longer has the table, and it prints any
team that has lost a title since the last run. Installed copies of ScoreDeck read data/honours.txt from GitHub once a week, so pushing that file is enough to update them.

Wikipedia's text is under CC BY-SA 4.0. See NOTICE.
"""
import datetime, json, pathlib, re, ssl, sys, time, unicodedata, urllib.error, urllib.parse, urllib.request
from html.parser import HTMLParser

ROOT = pathlib.Path(__file__).resolve().parent.parent
CORE = ROOT / "Sources/ScoreDeckCore"
UEFA = {"PL", "ELC", "PD", "BL1", "SA", "FL1", "DED", "PPL"}
# Competition | page | how to read it | the table's columns: winner, years, count. Kinds: "team" has a row for each winner, "year" a row for each season.
ENGLAND, SPAIN, GERMANY, ITALY, FRANCE, HOLLAND, PORTUGAL, BRAZIL = {"PL", "ELC"}, {"PD"}, {"BL1"}, {"SA"}, {"FL1"}, {"DED"}, {"PPL"}, {"BSA"}
RULES = [
    ("cricket/odi-world-cup", "Cricket World Cup", "team", ("Team", "Titles"), "cricket"),
    ("cricket/t20-world-cup", "Men's T20 World Cup", "team", ("Team", "Best performance"), "cricket"),
    ("cricket/champions-trophy", "ICC Champions Trophy", "year", ("Champions", "Year"), "cricket"),
    ("cricket/test-championship", "World Test Championship", "year", ("Champions", "WTC Cycle"), "cricket"),
    ("cricket/asia-cup", "Asia Cup", "year", ("Champion", "Season"), "cricket"),
    ("cricket/odi-world-cup", "Women's Cricket World Cup", "year", ("Winners", "Year"), "cricket-women"),
    ("cricket/t20-world-cup", "Women's T20 World Cup", "year", ("Winner", "Year"), "cricket-women"),
    ("cricket/asia-cup", "Women's Asia Cup", "year", ("Champion", "Season"), "cricket-women"),
    ("cricket/ipl", "Indian Premier League", "team", ("Team", "Winners"), "ipl"),
    ("cricket/wpl", "Women's Premier League (cricket)", "year", ("Winner", "Year"), "wpl"),
    ("cricket/bbl", "Big Bash League", "team", ("Team", "Winning season(s)", "Total"), "bbl"),
    ("cricket/wbbl", "Women's Big Bash League", "team", ("Team", "Winning season(s)", "Total"), "wbbl"),
    ("cricket/psl", "Pakistan Super League", "team", ("Team", "Seasons won", "Title(s)"), "psl"),
    ("cricket/sa20", "SA20", "team", ("Team", "Seasons won"), "sa20"),
    ("cricket/hundred", "The Hundred (cricket)", "year", ("Winner", "Season"), "hundred"),
    ("cricket/hundred-women", "The Hundred (cricket)", "year", ("Winner", "Season"), "hundred-women"),
    ("cricket/cpl", "Caribbean Premier League", "team", ("Team(s)", "Seasons won", "Title(s)"), "cpl"),
    ("cricket/ilt20", "International League T20", "year", ("Winners", "Season"), "ilt20"),
    ("cricket/mlc", "Major League Cricket", "year", ("Winner", "Season"), "mlc"),
    ("cricket/bpl", "Bangladesh Premier League", "team", ("Teams", "Champion(s)"), "bpl"),
    ("football/world-cup", "FIFA World Cup", "team", ("Team", "Titles"), "nation"),
    ("football/euro", "UEFA European Championship", "team", ("Team", "Years won", "Title(s)"), "nation"),
    ("football/copa-america", "Copa América", "team", ("Team", "Title(s)"), "nation"),
    ("football/nations-league", "UEFA Nations League", "team", ("Team", "Winners"), "nation"),
    ("football/africa-cup", "Africa Cup of Nations", "team", ("Team", "Winners"), "nation"),
    ("football/asian-cup", "AFC Asian Cup", "team", ("Team", "Champions"), "nation"),
    ("football/gold-cup", "CONCACAF Gold Cup", "team", ("Team", "Champions"), "nation"),
    ("football/oceania-cup", "OFC Men's Nations Cup", "team", ("Team", "Winner"), "nation"),
    ("football/world-cup", "FIFA Women's World Cup", "team", ("Team", "Title(s)"), "nation-women"),
    ("football/euro", "UEFA Women's Championship", "year", ("Winners", "Year"), "nation-women"),
    ("football/copa-america", "Copa América Femenina", "team", ("Team", "Titles"), "nation-women"),
    ("football/nations-league", "UEFA Women's Nations League", "team", ("Team", "Winners"), "nation-women"),
    ("football/asian-cup", "AFC Women's Asian Cup", "year", ("Champions", "Year"), "nation-women"),
    ("football/champions-league", "UEFA Champions League", "team", ("Club", "Seasons won", "Title(s)"), UEFA),
    ("football/europa-league", "UEFA Europa League", "team", ("Club", "Years won", "Winners"), UEFA),
    ("football/conference-league", "UEFA Conference League", "team", ("Club", "Years won", "Winners"), UEFA),
    ("football/cup-winners-cup", "UEFA Cup Winners' Cup", "team", ("Club", "Years won", "Titles"), UEFA),
    ("football/super-cup", "List of UEFA Super Cup winners", "team", ("Club", "Years won", "Winners"), UEFA),
    ("football/club-world-cup", "FIFA Club World Cup", "team", ("Club", "Years won", "Titles"), UEFA | BRAZIL),
    ("football/libertadores", "Copa Libertadores", "team", ("Club", "Seasons won", "Titles"), BRAZIL),
    ("football/england", "List of English football champions", "team", ("Club", "Winning seasons", "Winners"), ENGLAND),
    ("football/fa-cup", "List of FA Cup finals", "year", ("Winners", "Season"), ENGLAND),
    ("football/league-cup", "EFL Cup", "team", ("Team", "Years won", "Winners"), ENGLAND),
    ("football/spain", "List of Spanish football champions", "year", ("Winners", "Season"), SPAIN),
    ("football/copa-del-rey", "List of Copa del Rey finals", "year", ("Winners", "Season"), SPAIN),
    ("football/germany", "List of German football champions", "team", ("Club", "Winning seasons", "Winners"), GERMANY),
    ("football/dfb-pokal", "DFB-Pokal", "team", ("Club", "Winning years", "Winners"), GERMANY),
    ("football/italy", "List of Italian football champions", "team", ("Club", "Winning seasons", "Champions"), ITALY),
    ("football/coppa-italia", "Coppa Italia", "team", ("Club", "Winning years", "Winners"), ITALY),
    ("football/france", "List of French football champions", "team", ("Club", "Winning seasons", "Winners"), FRANCE),
    ("football/coupe-de-france", "Coupe de France", "team", ("Club", "Years won", "Winners"), FRANCE),
    ("football/netherlands", "List of Dutch football champions", "team", ("Club", "Winning years", "Winner"), HOLLAND),
    ("football/knvb-cup", "KNVB Cup", "team", ("Club", "Winning years", "Titles"), HOLLAND),
    ("football/portugal", "List of Portuguese football champions", "team", ("Club", "Winning years", "Winners"), PORTUGAL),
    ("football/taca-de-portugal", "Taça de Portugal", "team", ("Club", "Winning years", "Winners"), PORTUGAL),
    ("football/brazil", "Campeonato Brasileiro Série A", "team", ("Club", "Years won", "Titles"), BRAZIL),
    ("football/copa-do-brasil", "Copa do Brasil", "team", ("Club", "Years won", "Winners"), BRAZIL),
    ("basketball/nba", "List of NBA champions", "team", ("Team", "Year(s) won", "Wins"), "nba"),
    ("f1/constructors", "List of Formula One World Constructors' Champions", "team", ("Constructor", "Seasons", "Titles"), "f1"),
    ("f1/drivers", "List of Formula One World Drivers' Champions", "team", ("Driver", "Season(s)", "Titles"), "driver"),
    # The same championship by the car it was won in, for a team's page.
    ("f1/drivers", "List of Formula One World Drivers' Champions", "team", ("Constructor", "Season(s)", "Titles"), "f1"),
]
# The same team under an older name, or another spelling. A team that closed is not here: its titles are its own.
# Pages with a count for each team beside the yearly list, to check one against the other.
COUNTS = {"football/fa-cup": ("Club", "Wins"), "football/copa-del-rey": ("Club", "Wins"), "football/spain": ("Club", "Winners"), "cricket/asia-cup": ("Teams", "Titles")}
SAME = {"oval invincibles": "mi london", "northern superchargers": "sunrisers leeds", "manchester originals": "manchester super giants", "antigua barbuda falcons": "antigua and barbuda falcons", "st kitts nevis patriots": "st kitts and nevis patriots",
        "royal challengers bangalore": "royal challengers bengaluru", "athletic bilbao": "athletic club", "madrid fc": "real madrid", "madrid": "real madrid", "atletico bilbao": "athletic club", "espanol": "espanyol", "rcd espanol": "espanyol", "club ciclista": "club ciclista de san sebastian", "racing de irun": "racing club de irun", "atletico aviacion": "atletico madrid", "deportivo la coruna": "deportivo", "atletico mineiro": "atletico mg", "athletico paranaense": "athletico pr", "rennes": "stade rennais", "red bull racing": "red bull", "mulan taipei": "chinese taipei", "the wednesday": "sheffield wednesday", "inter milan": "internazionale", "milan": "ac milan",
        "west germany": "germany", "zaire": "dr congo", "united arab republic": "egypt", "taiwan": "chinese taipei", "czechoslovakia": "", "soviet union": "", "yugoslavia": ""}


class Reader(HTMLParser):
    """Every table on a page, as rows of cells. Footnotes, hidden sort keys and struck-out titles (Juventus, 2004–05) are left out."""
    EMPTY = ("br", "img", "link", "meta", "wbr", "hr", "input", "area", "source")
    def __init__(self):
        super().__init__(); self.tables, self.open, self.skip = [], [], 0
    def handle_starttag(self, tag, attrs):
        a = dict(attrs); kind = a.get("class") or ""
        if self.skip:
            self.skip += tag not in self.EMPTY; return
        if tag in ("style", "script", "s", "del", "strike") or tag == "sup" and "reference" in kind or "display:none" in (a.get("style") or "").replace(" ", "") or "navbox" in kind:
            self.skip = 1; return
        if tag == "table": self.open.append({"rows": [], "row": None, "cell": None, "class": kind})
        elif self.open:
            table = self.open[-1]
            if tag == "tr": table["row"] = []; table["rows"].append(table["row"])
            elif tag in ("td", "th") and table["row"] is not None:
                number = lambda key: int(re.sub(r"\D", "", a.get(key) or "1") or 1)
                table["cell"] = {"text": "", "rows": number("rowspan"), "columns": number("colspan")}; table["row"].append(table["cell"])
            elif tag in ("br", "li", "p", "div") and table["cell"]: table["cell"]["text"] += " "
    def handle_endtag(self, tag):
        if self.skip: self.skip -= 1; return
        if not self.open: return
        if tag in ("td", "th"): self.open[-1]["cell"] = None
        if tag == "table": self.tables.append(self.open.pop())
    def handle_data(self, data):
        if not self.skip and self.open and self.open[-1]["cell"]: self.open[-1]["cell"]["text"] += data


def grid(table):
    """The rows with cells repeated wherever they span."""
    out, down = [], {}
    for row in table["rows"]:
        line, cells = [], list(row)
        while cells or len(line) in down:
            at = len(line)
            if at in down:
                left, cell = down.pop(at); line.append(cell)
                if left > 1: down[at] = (left - 1, cell)
                continue
            cell = cells.pop(0)
            for _ in range(min(cell["columns"], 60)):
                if cell["rows"] > 1: down[len(line)] = (cell["rows"] - 1, cell)
                line.append(cell)
        out.append([re.sub(r"\s+", " ", re.sub(r"\[[^\]]*\]", "", cell["text"])).strip() for cell in line])
    return out


def page(title, folder):
    path = folder and folder / (title.replace("/", "_") + ".html")
    if path and path.exists(): return path.read_text()
    context = ssl.create_default_context(cafile="/etc/ssl/cert.pem")
    url = "https://en.wikipedia.org/w/api.php?" + urllib.parse.urlencode({"action": "parse", "format": "json", "formatversion": 2, "prop": "text", "redirects": 1, "page": title})
    for _ in range(6):
        try:
            text = json.load(urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "ScoreDeck honours script"}), context=context, timeout=40))["parse"]["text"]
            if path: path.write_text(text)
            time.sleep(3)
            return text
        except urllib.error.HTTPError as error:
            if error.code != 429: raise
            time.sleep(min(int(error.headers.get("Retry-After") or 20), 120) + 1)
    raise SystemExit(f"Wikipedia did not answer for {title}")


def plain(name):
    text = unicodedata.normalize("NFKD", re.sub(r"\(.*", "", name).replace("ø", "o").replace("'", "").replace("’", "")).encode("ascii", "ignore").decode().lower()
    return " ".join(re.sub(r"[^a-z0-9]+", " ", text).split())


def years(text, competition):
    """"5 (2013, 2015*)" and "1955–56, 1957" both become labels. A season that spans two years keeps both."""
    text = text.split("(", 1)[1] if re.match(r"^[^,(]*\(", text) and not re.match(r"^\d{4}", text) else text
    if "BBL|" in text:  # the first season began in December 2011, the women's in 2015
        first = 2011 if competition == "cricket/bbl" else 2015
        return [season(first + int(n) - 1) for n in re.findall(r"BBL\|(\d+)", text)]
    text = re.sub(r"(\d{4}) ?\((?:TB|RGP)\)", r"\1", text)
    return [m[1] + ("–" + m[2][-2:] if m[2] else "") for m in re.finditer(r"(?<!\d)((?:18|19|20)\d\d)(?:[–/-]((?:18|19|20)?\d\d)(?!\d))?", text)]
def season(year): return f"{year}–{(year + 1) % 100:02}"


def winners(rule, folder):
    competition, title, kind, columns, group = rule
    reader = Reader(); reader.feed(page(title, folder))
    # Both of The Hundred's competitions are on one page, the men's first. The cup in Portugal comes after the championship it grew out of.
    wanted, found, counted = 2 if group == "hundred-women" or competition == "football/taca-de-portugal" else 1, [], {}
    for table in reader.tables:
        rows = grid(table)
        if "wikitable" not in table["class"] or len(rows) < 3: continue
        for head in range(2):
            names = [re.sub(r"\W+$", "", cell).lower() for cell in rows[head]]
            places = [next((i for i, name in enumerate(names) if name == re.sub(r"\W+$", "", column).lower()), None) for column in columns]
            if None not in places: found.append((rows[head + 1:], places)); break
    for table in map(grid, reader.tables) if competition in COUNTS and not group == "cricket-women" else []:
        if len(table) > 2 and list(COUNTS[competition]) == [c for c in table[0] if c in COUNTS[competition]]: counted = {merged(row[table[0].index(COUNTS[competition][0])]): int(row[table[0].index(COUNTS[competition][1])] or 0) for row in table[1:]}
    if len(found) < wanted: raise SystemExit(f"{title}: no table with the columns {columns}")
    rows, places = found[wanted - 1]
    won = {}
    for row in rows:
        if len(row) <= max(places): continue
        name, when = row[places[0]], row[places[1]]
        if group in ("ipl", "wpl", "bbl", "wbbl") and not name: name = row[places[0] + 1]
        if kind == "year":
            label = years(when, competition)
            if not label or not name or "organized by" in name or re.match(r"^(TBA|TBD|—|–|Not |No |Abandoned|Suspended|Cancel)", name): continue
            sides = [side for side in re.split(r" & | and ", name)] if competition == "cricket/champions-trophy" else [name]
            for side in sides: won.setdefault(tidy(side), {})[label[0] + ("*" if len(sides) > 1 else "")] = True  # a replayed final has two rows
        else:
            if name == "Total" or re.match(r"\d+ constructors", name): continue
            if columns[1].startswith("Best") and not when.startswith("Champions"): continue
            labels = years(when, competition)
            count = row[places[2]] if len(places) > 2 else re.match(r"^\d*", when)[0]
            count = int(re.match(r"\d*", count)[0] or 0) if count else len(labels)
            if count != len(labels): raise SystemExit(f"{title}: {name} has {count} titles but {len(labels)} years: {when}")
            if labels: won.setdefault(tidy(name), []).extend(labels)
    totals = {}
    for name, when in won.items(): totals[merged(name)] = totals.get(merged(name), 0) + len(when)
    wrong = {name: (count, totals.get(name, 0)) for name, count in counted.items() if count != totals.get(name, 0)}
    if wrong or competition in COUNTS and group != "cricket-women" and not counted: raise SystemExit(f"{title}: the yearly list and the table of winners disagree: {wrong}")
    return won
def merged(name): return SAME.get(plain(name), plain(name))
def tidy(name):
    """"Australia 215/4 (50 overs)", "Barcelona (1) †" and "Germany1" are all just the name."""
    if re.match(r"^\d", name): return name
    name = re.split(r"\s\(?\d+(?:/\d+)?(?:\s|$|\()|\(|†|‡|\*", re.sub(r"(?<=[a-z])\d+$", "", name))[0].strip()
    return name


def teams():
    """Plain name to catalogue id, for each group of teams."""
    groups = {}
    catalogue = (CORE / "Catalogue.swift").read_text()
    for name, _ in re.findall(r'\("([^"]+)", "([A-Z]+)"\)', catalogue.split("let nations = [")[1].split("]\n")[0]):
        slug = plain(name).replace(" ", "-")
        groups.setdefault("cricket", {})[plain(name)] = f"cricket/{slug}"; groups.setdefault("cricket-women", {})[plain(name)] = f"cricket/{slug}-women"
    for league, names in re.findall(r'\("([a-z0-9-]+)", "[^\n]*\n\s+"([^\n]*)"\)', catalogue):
        for text in names.split(", "):
            name = text.rsplit(" ", 1)[0]
            groups.setdefault(league, {})[plain(name).removesuffix(" women")] = f"cricket/{league}/{plain(name).replace(' ', '-')}"
    for line in (CORE / "CatalogueNations.swift").read_text().splitlines():
        part = line.strip().split("|")
        if len(part) != 6 or "///" in line: continue
        slug = plain(part[3]).replace(" ", "-")
        for name in [part[3]] + part[5].split(", "):
            if name: groups.setdefault("nation", {})[plain(name)] = f"football/nation/{slug}"; groups.setdefault("nation-women", {})[plain(name)] = f"football/nation/{slug}-women"
    for line in (CORE / "CatalogueClubs.swift").read_text().splitlines():
        part = line.strip().split("|")
        if len(part) != 7 or "///" in line: continue
        for name in part[6].split(", ") + [part[4]]: groups.setdefault(part[0], {})[plain(name)] = f"football/{part[1]}"
    for line in (CORE / "CatalogueNBA.swift").read_text().splitlines():
        part = line.strip().split("|")
        if len(part) == 7 and "///" not in line: groups.setdefault("nba", {})[plain(f"{part[3]} {part[4]}")] = f"basketball/nba/{plain(part[3] + ' ' + part[4]).replace(' ', '-')}"
    for name in ("Ferrari", "McLaren", "Williams", "Mercedes", "Red Bull", "Alpine", "Aston Martin", "Haas", "Racing Bulls", "Audi", "Cadillac"): groups.setdefault("f1", {})[plain(name)] = f"f1/{plain(name).replace(' ', '-')}"
    return groups


def main():
    folder = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else None
    if folder: folder.mkdir(exist_ok=True)
    groups, lines = teams(), []
    for rule in RULES:
        competition, title, _, _, group = rule
        known = {} if group == "driver" else {name: id for key in ([group] if isinstance(group, str) else group) for name, id in groups[key].items()}
        won, others = winners(rule, folder), []
        for name, when in won.items():
            key = plain(name); key = SAME.get(key, key) if key not in known else key
            id = f"f1/driver/{name}" if group == "driver" else known.get(key)
            if id: lines.append((competition, id, list(when)))
            else: others.append(f"{name} {len(when)}")
        print(f"{competition}: {sum(map(len, won.values()))} titles, {len(won)} winners. Not followed: {', '.join(others) or 'none'}")
    # Two spellings of one team are one line.
    joined = {}
    for competition, id, when in lines: joined.setdefault((competition, id), []).extend(when)
    text = "\n".join(f"{competition}|{id}|{','.join(sorted(when))}" for (competition, id), when in joined.items())
    path = ROOT / "data/honours.txt"
    if path.exists():
        before = {tuple(line.split("|")[:2]): len(line.split("|")[2].split(",")) for line in path.read_text().splitlines() if line.count("|") == 2}
        for key, count in before.items():
            now = len(joined.get(key, []))
            if now < count: print("LOST:", *key, count, "to", now)
    today = datetime.date.today().isoformat()
    path.write_text(f"# ScoreDeck honours, {today}. Made by scripts/honours.py from Wikipedia, CC BY-SA 4.0. Competition, team, years. A star means the title was shared.\n{text}\n")
    (CORE / "HonoursData.swift").write_text(f'// Written by scripts/honours.py. Run that again instead of editing this.\n\nextension Honours {{\n    static let builtInDate = "{today}"\n    /// Competition | team | years\n    static let builtInText = """\n' + "\n".join("    " + line for line in text.splitlines()) + '\n    """\n}\n')
    print(len(joined), "lines")

if __name__ == "__main__": main()
