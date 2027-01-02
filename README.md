<div align="center">

<p><img src="docs/images/hero.png" alt="ScoreDeck on a Mac: the live score in the menu bar, a goal opening from the notch, the main window and a desktop widget"></p>

**A free, open source Mac scoreboard for cricket, football, basketball and Formula 1.**<br>
The live score in your menu bar, big moments at the notch, and widgets on your desktop.

<p><a href="../../releases/latest"><img src="docs/images/download.svg" width="220" alt="Download for Mac"></a></p>
<p><sub>For macOS 15 Sequoia or later.</sub></p>

<p>
<img src="https://img.shields.io/badge/version-2.6.0-6A3FC8?style=for-the-badge" alt="Version 2.6.0">
<img src="https://img.shields.io/badge/macOS-15%2B-2A1745?style=for-the-badge&logo=apple&logoColor=white" alt="macOS 15 or later">
<img src="https://img.shields.io/badge/Swift-6.2-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift 6.2">
<a href="LICENSE"><img src="https://img.shields.io/badge/licence-GPL--3.0-1F7A52?style=for-the-badge&logo=gnu&logoColor=white" alt="Licence: GPL-3.0"></a>
</p>

[Install](#install) · [Features](#features) · [What's new](#whats-new) · [Bug fixes](#bug-fixes) · [Data sources](#data-sources) · [Privacy](#privacy) · [Build it](#build-it-yourself) · [Help](#help)

</div>

<p><img src="docs/images/notch.gif" width="100%" alt="A six, a wicket, a goal, a red card, a race start and a hundred opening from the Mac's notch"></p>

<table>
<tr>
<td width="33%" valign="top"><img src="docs/images/icons/menubar.svg" width="44" alt=""><br><br><b>Menu bar</b><br>The live score is always in sight. Click it for every match that is on and what comes next.</td>
<td width="33%" valign="top"><img src="docs/images/icons/notch.svg" width="44" alt=""><br><br><b>Notch moments</b><br>Wickets, goals, lead changes and race starts open from the notch, each with its own animation.</td>
<td width="33%" valign="top"><img src="docs/images/icons/widgets.svg" width="44" alt=""><br><br><b>Desktop widgets</b><br>Four widgets in four styles, from a wooden scoreboard to a station's flip board. Each copy has its own team and look.</td>
</tr>
<tr>
<td valign="top"><img src="docs/images/icons/reminders.svg" width="44" alt=""><br><br><b>Reminders</b><br>Know before the start, count down the last 10 seconds, or add matches to your calendar.</td>
<td valign="top"><img src="docs/images/icons/news.svg" width="44" alt=""><br><br><b>News and transfers</b><br>Headlines about the teams you follow, with rumours labelled as rumours.</td>
<td valign="top"><img src="docs/images/icons/privacy.svg" width="44" alt=""><br><br><b>Private and free</b><br>No ads, account, tracking or server. Your keys stay in your Mac's Keychain.</td>
</tr>
</table>

ScoreDeck is a hobby project that makes no money. It is not connected with any league, team, broadcaster or Formula 1.

> [!IMPORTANT]
> **Ball-by-ball cricket, scorecards, box scores and most notch moments need ESPN's unofficial feed, which is off until you turn it on.** ESPN's terms do not allow it, so [read this first](#espn). [This table](#what-works-without-espn) shows what works without it.

## Install

You need **macOS 15 Sequoia or later** on a Mac with **Apple silicon**. Notch moments look their best on macOS 26, where they are made of glass.

1. Download the `.dmg` from the [latest release](../../releases/latest).
2. Open it and drag **ScoreDeck** to **Applications**.
3. Open ScoreDeck. The first time, macOS says it cannot check the app. Click **Done**.
4. Open **System Settings**, **Privacy & Security**, scroll down and click **Open Anyway**. You need to do this once for each version you download yourself.

<details>
<summary><b>Why macOS asks, and how to check your download</b></summary>
<br>

The app is not signed with a paid Apple developer account, which costs 99 USD a year. If you would rather not trust a download, [build it yourself](#build-it-yourself). Each release lists checksums to compare with:

```bash
shasum -a 256 ~/Downloads/ScoreDeck-*.dmg
```

</details>

### Updates

<img src="docs/images/updates.png" width="440" align="right" hspace="20" alt="The Updates part of Settings: a newer version with a button to update and restart, two switches, and a link to GitHub">

ScoreDeck looks for a new version on GitHub once a day and tells you in the menu bar panel. Click **Update**, and it downloads the new version, checks it, and restarts.

It is all in Settings, **General**: check now, turn the daily check off, or turn on **Install updates automatically**, which waits until no match is on and the window is closed. A link to the [latest release](../../releases/latest) is always there.

Versions before 2.6 cannot update themselves, so download this one by hand.

<br clear="right">

### Set up

<img src="docs/images/welcome.gif" width="360" align="right" hspace="20" alt="The six steps of the welcome: hello, teams, live scores, keys, where scores appear, and reminders">

The welcome takes you through it one step at a time:

1. **Choose what you follow**: national teams, clubs, NBA teams, Formula 1 teams, leagues or all of Formula 1.
2. **Choose how live it should be.** ESPN is off.
3. **Add your free keys**, only the ones your choices need. Formula 1 needs none.
4. **Try where scores appear** by clicking a small picture of a Mac.
5. **Set your reminders**, then take a short tour.

If you quit halfway, it carries on from the same step. You can skip the keys and add them later. To see it all again, open the **Help** menu and choose **Set Up Again** or **Take the Tour**.

<br clear="right">

### Free keys

| Service | Used for | Free limit | Get a key |
|---|---|---|---|
| CricketData | Cricket fixtures, results, career figures | 100 requests a day | [cricketdata.org](https://cricketdata.org/signup.aspx) |
| football-data.org | Football fixtures, results, tables | 10 requests a minute | [football-data.org](https://www.football-data.org/client/register) |
| BALLDONTLIE | Basketball fixtures and scores when ESPN is off or fails | 5 requests a minute | [balldontlie.io](https://app.balldontlie.io/signup) |
| PitchAPI | Live football scores when ESPN is off or fails | 15,000 requests a day | [pitchapi.dev](https://pitchapi.dev/get-api-key) |

Sign up for your own: the services do not allow sharing a key. Add or change them in Settings (Command-comma), **Keys**. **Save and test** says whether a key works, and a refused key never replaces a good one. You can also fill in a copy of [.env.example](.env.example) and import it there.

Everything else works without a key: Formula 1, news, badges, and the photos and managers in line-ups.

## Features

<p><img src="docs/images/tour.gif" width="100%" alt="A tour of the pages: Overview, a scorecard, a team, tables, Formula 1 and news, by day and by night"></p>

<sub>The pictures show sample data. Club badges are replaced with drawn shields, player photos are left out, and headlines are made up.</sub>

### <img src="docs/images/icons/cricket.svg" width="26" alt=""> Cricket

<p><img src="docs/images/notch-cricket.gif" width="100%" alt="A four, a hundred, five wickets and a win at the notch"></p>

Every ball of the over, both batters and the bowler, full scorecards, player figures and tables, for 15 national sides and leagues from the IPL to The Hundred. An umpire signals each four, six, wide and wicket.

A national side also has the **ICC rankings** for Tests, ODIs and T20s, with your team marked and an arrow for teams that moved.

<p><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/scorecard-dark.png"><img src="docs/images/scorecard-light.png" alt="A scorecard during a one-day match"></picture></p>

<p><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/rankings-dark.png"><img src="docs/images/rankings-light.png" alt="India's page with the ICC rankings"></picture></p>

### <img src="docs/images/icons/football.svg" width="26" alt=""> Football

<p><img src="docs/images/notch-football.gif" width="100%" alt="A goal, a saved penalty, a yellow card and a substitution at the notch"></p>

Live scores, statistics, tables, recent form and a countdown to the next match, for 176 clubs, 10 competitions and the **national teams of 217 countries**. A country's page counts down to its next match and names its next tournament, from the World Cup to the Copa América.

<p><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/nation-dark.png"><img src="docs/images/nation-light.png" alt="Germany's page, with four stars, the next match and the days until the next Euro"></picture></p>

**Line-ups** show each player's photo, shirt number and position, the goals and substitutions, the bench, and who was in charge. Click a player for their figures. Anyone without a free photo gets a shirt in their club's colour.

<p><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/lineups-dark.png"><img src="docs/images/lineups-light.png" alt="Both line-ups with shirt numbers, positions, goals and managers. The app also shows photos"></picture></p>

| | |
|---|---|
| <picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/team-dark.png"><img src="docs/images/team-light.png" alt="The Real Madrid page"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/table-dark.png"><img src="docs/images/table-light.png" alt="The La Liga table"></picture> |

### Honours and stars

| | |
|---|---|
| <img src="docs/images/honours.gif" alt="The honours of India, Germany, the Los Angeles Lakers and Mercedes, one after another"> | <picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/honours-dark.png"><img src="docs/images/honours-light.png" alt="India's honours: World Cups, Champions Trophies and Asia Cups with their years"></picture> |

Every team's page has an **Honours** tab with a drawn trophy for each major competition and the years it was won. Stars beside a name are only for the greatest prize:

| Team | A star for each |
|---|---|
| Cricket country | ODI World Cup (deep gold) and T20 World Cup (smaller, in champagne gold) |
| Cricket franchise | Its league, such as the IPL |
| Football country | FIFA World Cup. Clubs have no stars |
| NBA team | NBA championship |
| Formula 1 | Constructors' title, or a driver's own championships |

### <img src="docs/images/icons/basketball.svg" width="26" alt=""> Basketball

<p><img src="docs/images/notch-basketball.gif" width="100%" alt="A lead change, 50 points, a close finish and a final score at the notch"></p>

All 30 NBA teams, or the whole league: live scores, who led and when, box scores, team statistics and both conference tables.

| | |
|---|---|
| <picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/game-dark.png"><img src="docs/images/game-light.png" alt="A finished game, with the points in each quarter and a chart of the lead"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/nba-dark.png"><img src="docs/images/nba-light.png" alt="The NBA's Eastern Conference table"></picture> |

### <img src="docs/images/icons/formula1.svg" width="26" alt=""> Formula 1

<p><img src="docs/images/notch-f1.gif" width="100%" alt="A race start, a new leader, pole position and a race winner at the notch"></p>

The lights go out and the cars race around the next circuit, the last race ends on its podium, and the standings are a race of their own. The notch shows lights out, lead changes and the podium.

Follow all of Formula 1, or one team. A team has a page of its own with its drivers, the gap to the team ahead, the calendar, the last race, the championship and its news. The notch then tells you when either of its drivers gains or loses a place. To follow one driver, choose them in Settings, **Notch**.

| | |
|---|---|
| <picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/race-dark.png"><img src="docs/images/race-light.png" alt="The next race weekend, with cars racing around a map of the circuit"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/f1-dark.png"><img src="docs/images/f1-light.png" alt="The drivers' standings, drawn as a race between their cars"></picture> |

<p><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/racing-dark.png"><img src="docs/images/racing-light.png" width="100%" alt="A Formula 1 team's page, with its points, its two drivers and the calendar"></picture></p>

> [!NOTE]
> The notch moments for Formula 1 and the NBA have not been tried during a real race or NBA game yet. If one looks wrong, please open an issue.

### <img src="docs/images/icons/menubar.svg" width="26" alt=""> Menu bar

<table><tr>
<td width="46%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/menubar-dark.png"><img src="docs/images/menubar-light.png" alt="The panel under the menu bar item, with a live cricket match and what comes next"></picture></td>
<td valign="top"><b>One click shows everything that is on.</b><br><br>The panel has each live match with its batters or scorers, then what is next in every sport.<br><br>Quit closes the window and the Dock icon, but ScoreDeck stays here and keeps following matches. To stop it fully, click the power button in the panel.<br><br>To change that, turn off <b>Keep running in the background after Quit</b> in Settings, <b>General</b>. <b>Open at login</b> is there too, to start ScoreDeck whenever your Mac does.</td>
</tr></table>

### <img src="docs/images/icons/notch.svg" width="26" alt=""> Notch moments

Moments open for 4 to 6 seconds: a drawing on one side of the camera, what happened on the other, and who did it below. Click one to open the match. Without a notch, they open from the top edge of the screen.

<details>
<summary><b>Everything that can appear</b></summary>
<br>

- **Any match:** a reminder, the last 10 seconds before the start, the toss, play starting, stopping and starting again (rain, wet ground, bad light, drinks, lunch, tea, innings break, stumps, half-time), injuries, and the result.
- **Cricket:** fours, sixes, wickets by type, no-balls, fifties, hundreds, five-wicket hauls, partnerships, team hundreds and umpire reviews.
- **Football:** goals and goals ruled out, penalties given, scored, saved and missed, yellow and red cards, substitutions with shirt numbers, corners, added time, extra time, and every kick of a shoot-out with the score so far.
- **Basketball:** tip-off, the end of each quarter, half-time, overtime, a player reaching 40, 50 or 60 points, a lead change in the last five minutes, and a finish within three points in the last minute.
- **Formula 1:** the start of races, sprints and qualifying, a new race leader, your driver or a followed team's drivers gaining or losing places, pole position, the last five laps, the winner and podium, and a new championship leader.

Settings, **Notch** lets you choose which appear, and preview each animation.

- They need ESPN's feed and appear when it reports them, which is after the real event. With ESPN off you still get reminders, countdowns, and the start, quarters and result of basketball games.
- A new race leader or place shows only once it has lasted about 10 seconds, so pit stops do not set off a string of cards. Safety cars, red flags and pit stops are not shown, because no free source has them live.
- Added time in minutes and penalties being given need the feed's commentary, which smaller competitions do not have.
- Confetti is only for good news for teams you follow, or big hits in a match without one.
- **With [Vorssaint](https://github.com/vorssaint/vorssaint-utils):** moments open around its island and wait while it is open. Nothing in Vorssaint needs changing.

</details>

### <img src="docs/images/icons/widgets.svg" width="26" alt=""> Desktop widgets

<p><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/widgets-dark.png"><img src="docs/images/widgets-light.png" alt="Small, medium and large widgets with a live cricket match, the next fixtures and the latest result"></picture></p>

<p align="center"><img src="docs/images/widgets.gif" width="560" alt="My team, Countdown and ICC rankings widgets changing between the Default, Classic, Retro and Minimal styles, by day and by night"></p>

<details>
<summary><b>The four styles side by side</b></summary>
<br>

<picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/widget-styles-dark.png"><img src="docs/images/widget-styles-light.png" alt="The four widget styles: Default, Classic, Retro and Minimal, on the My team, Countdown and ICC rankings widgets"></picture>

</details>

| Widget | Sizes | Shows |
|---|---|---|
| Scores | Small, medium, large | What is live, next and just finished |
| My team | Small, medium | One team's score or next match, recent form, stars and ranking |
| Countdown | Small | Days and hours to a team's next match or tournament |
| ICC rankings | Medium, large | The top teams in one format, with yours marked |

Open ScoreDeck once. Then Control-click the desktop, choose **Edit Widgets**, and search for ScoreDeck. To change a widget, Control-click it and choose **Edit**. Every widget has:

| Setting | Choices |
|---|---|
| Style | **Default**, **Classic** (a green wooden scoreboard with number plates), **Retro** (cream paper by day, dark walnut by night, with flip numbers), **Minimal** (words and numbers only) |
| Theme | Match my Mac, day or night |

If macOS shows your widgets clear or tinted, it removes their colours, so the styles differ only in lettering and number plates. The Scores widget has these too:

| Setting | Choices |
|---|---|
| Show | Everything I follow, one sport, or only these teams or leagues |
| When several are live | My order, closest to finishing, latest to start |
| When nothing is live | Next match, latest result, or a table |

During play, ScoreDeck asks macOS to redraw the widgets at once for a goal or a wicket, and about once a minute otherwise. macOS has the last word, so every score shows its age. **Keep ScoreDeck running**, because widgets read its saved scores and never use the internet.

### <img src="docs/images/icons/reminders.svg" width="26" alt=""> Reminders and calendar

In Settings, **Reminders**, choose how long before a match or F1 session to be told. The notch then counts down the last 10 seconds to the published start. Turn on macOS notifications as well, and they arrive even when ScoreDeck is closed.

The calendar button beside a fixture adds it to your calendar. ScoreDeck can only add events, so it cannot move one if a match is rescheduled.

### <img src="docs/images/icons/news.svg" width="26" alt=""> News and transfers

<p><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/news-dark.png"><img src="docs/images/news-light.png" alt="The News page, with made-up headlines"></picture></p>

Headlines from The Guardian, and from ESPN and ESPNcricinfo if you turn ESPN on. There is a tab for each sport, one for **Transfers**, and one on every team's page. A click opens the story in your browser. Only the headline, source, time and link are saved. Transfers are stories, not a list of confirmed deals.

### Choose what you follow

<img src="docs/images/following.png" width="380" align="right" hspace="20" alt="Choosing Premier League clubs">

Open Settings, **Following**, and click **Add**. Click a league to see its teams, or search for a name.

- A **team** covers all its competitions. A **league** covers every match in it, with its table.
- **Drag to change the order.** When several matches are live, the first leads the menu bar and widgets.
- **Overview, Notch and Reminders** can be turned on or off for each one.

<br clear="right">

<details>
<summary><b>Every team and league</b></summary>
<br>

| Sport | Teams | Leagues |
|---|---|---|
| Cricket | 15 national sides, men and women, and T20 franchises | IPL, WPL, Big Bash (men and women), PSL, SA20, The Hundred (men and women), CPL, ILT20, Major League Cricket, BPL |
| Football | 217 countries, with 124 women's teams, and the 176 clubs in the leagues beside, except the Champions League | Premier League, Championship, La Liga, Bundesliga, Serie A, Ligue 1, Eredivisie, Primeira Liga, Brasileirão, Champions League |
| Basketball | The 30 NBA teams | NBA |
| Formula 1 | The 11 teams of 2026 | All races |

</details>

### What works without ESPN

| | ESPN off, as installed | ESPN on |
|---|:---:|:---:|
| Fixtures, results, league tables | ✅ | ✅ |
| Formula 1 calendar, results, standings | ✅ | ✅ |
| Reminders, countdowns, calendar | ✅ | ✅ |
| Football national teams | Honours and the next tournament | ✅&nbsp;Fixtures, scores and tables too |
| ICC rankings, honours and stars | ✅ | ✅ |
| Live football | ✅&nbsp;Leagues and Champions League | ✅&nbsp;Cups too |
| Live basketball | Checked once a minute | ✅&nbsp;As it happens |
| Live cricket | Up to half an hour behind | ✅&nbsp;Ball by ball |
| Scorecards, box scores, line-ups, player figures | Only those already saved | ✅ |
| Moments at the notch | Reminders, countdowns and basketball quarters | ✅&nbsp;Everything |
| News | The Guardian | ✅&nbsp;ESPN and ESPNcricinfo too |

## What's new

| Version | New features |
|---|---|
| <img src="https://img.shields.io/badge/2.6.0-latest-6A3FC8?style=flat-square" alt="2.6.0, latest"> | **Updates:** ScoreDeck finds new versions by itself and installs them with one click, or on its own if you like.<br>**Open at login** is kept after an update, and says so if it was turned off in System Settings |
| <img src="https://img.shields.io/badge/2.5.0-honours-DB2158?style=flat-square" alt="2.5.0"> | **Honours:** a tab with every major title, and stars for World Cups, NBA championships and Formula 1 titles.<br>**ICC rankings** on every cricket country's page.<br>**Football national teams:** 217 countries, with their next tournament.<br>**Widgets:** My team, Countdown and ICC rankings, in four styles, with a day or night theme |
| <img src="https://img.shields.io/badge/2.4.1-new-2D6BD0?style=flat-square" alt="2.4.1"> | **Two new notch drawings:** hit wicket, and an umpire's raised finger for rare ways of being out, such as obstructing the field |
| <img src="https://img.shields.io/badge/2.4.0-Formula_1_teams-DB2158?style=flat-square" alt="2.4.0"> | **Follow a Formula 1 team:** its own page with its drivers, points, calendar and last race. Both drivers' places at the notch, its news, and its row marked in the standings and widgets |
| <img src="https://img.shields.io/badge/2.3.0-basketball-DB2158?style=flat-square" alt="2.3.0"> | **Basketball:** every NBA team, with live scores, box scores, tables, notch moments and widgets.<br>**Formula 1:** cars race around the real circuit, the last race has a podium, and the standings are a race.<br>**Football:** photos, shirt numbers and managers in line-ups.<br>**Cricket:** the umpire moves |
| <img src="https://img.shields.io/badge/2.2.0-Sequoia-2D6BD0?style=flat-square" alt="2.2.0"> | Runs on macOS 15 Sequoia as well as macOS 26 |
| <img src="https://img.shields.io/badge/2.1.3-icon-2D6BD0?style=flat-square" alt="2.1.3"> | A new icon: a scoreboard |
| <img src="https://img.shields.io/badge/2.1.1-notifications-2D6BD0?style=flat-square" alt="2.1.1"> | A button that asks macOS for notifications, with a green tick when it is allowed |
| <img src="https://img.shields.io/badge/2.1.0-welcome-DB2158?style=flat-square" alt="2.1.0"> | A step-by-step welcome and a tour of the window |
| <img src="https://img.shields.io/badge/2.0.0-first-B86A00?style=flat-square" alt="2.0.0, the first release"> | Open source, with news and transfer stories |

## Bug fixes

| Version | What was wrong, and what happens now |
|---|---|
| <img src="https://img.shields.io/badge/2.4.2-fix-1F7A52?style=flat-square" alt="2.4.2"> | **The menu bar panel kept its old height after a match ended,** with empty space above and below. It now always fits what is in it |
| <img src="https://img.shields.io/badge/2.4.1-fix-1F7A52?style=flat-square" alt="2.4.1"> | **A catch could play the bowled animation at the notch.** A wicket now waits until the feed says how it fell, and is put right if that changes |
| <img src="https://img.shields.io/badge/2.4.0-fix-1F7A52?style=flat-square" alt="2.4.0"> | **A driver who changed Formula 1 teams during the season could be listed with the wrong one.** The last race now decides |
| <img src="https://img.shields.io/badge/2.3.1-fix-1F7A52?style=flat-square" alt="2.3.1"> | The racing Formula 1 cars take less work to draw |
| <img src="https://img.shields.io/badge/2.1.4-fix-1F7A52?style=flat-square" alt="2.1.4"> | Widgets keep updating after the app is updated, and follow live matches once a minute instead of every ten. Formula 1 widgets show the top three and the lap |

Each version's own notes and pictures are under [Releases](../../releases). The reasons behind each one are in [docs/DESIGN.md](docs/DESIGN.md).

## Data sources

**ScoreDeck has no server.** Your Mac asks each service directly, with your own keys, so each service's terms apply to you. ScoreDeck is made for personal, non-commercial use. For anything commercial, ask the service first. This is a plain reading of their terms in December 2026, not legal advice, and terms change.

| Service | Gives | Key | What its terms say |
|---|---|---|---|
| [CricketData](https://cricketdata.org/terms-of-use/) | Cricket fixtures, results, careers | Your own | Personal and non-commercial. Never use another person's key or several accounts |
| [football-data.org](https://www.football-data.org/coverage) | Football fixtures, results, tables, crests | Your own | Free for the leagues used here |
| [PitchAPI](https://pitchapi.dev/terms) | Live football scores | Your own | Any use |
| [BALLDONTLIE](https://www.balldontlie.io/) | Basketball fixtures and scores | Your own | Free for teams and games, 5 requests a minute |
| [OpenF1](https://openf1.org/) | F1 calendar and drivers | None | Personal, educational and non-commercial fan projects |
| [Jolpica](https://github.com/jolpica/jolpica-f1/blob/main/TERMS.md) | F1 results and standings | None | Non-commercial, licensed CC BY-NC-SA 4.0 |
| [Wikidata](https://www.wikidata.org) and [Wikimedia Commons](https://commons.wikimedia.org) | Managers, and photos of players | None | Free to use. Each photo has its own licence, so ScoreDeck names the photographer when you click a player |
| [Wikipedia](https://en.wikipedia.org) | ICC rankings and lists of winners | None | Free to use with credit, licensed CC BY-SA 4.0. ScoreDeck links to the page |
| [TheSportsDB](https://www.thesportsdb.com/documentation) | Cricket and basketball badges, cup fixtures | Its public free key | 30 requests a minute |
| [The Guardian](https://www.theguardian.com/help/terms-of-service) | Headlines, from its RSS feeds | None | Personal and non-commercial. Its terms also limit automated tools, so ScoreDeck reads only the public RSS feeds, every 30 minutes, and keeps no articles |
| [ESPN and ESPNcricinfo](https://disneytermsofuse.com/english/) | Live scores, scorecards, more news | None | **Automated access is not allowed.** Off until you turn it on |

### ESPN

<img src="docs/images/sources.png" width="330" align="right" hspace="20" alt="Settings, Sources, with ESPN off">

**ESPN is off when you install ScoreDeck, and nothing is sent to it, not even for pictures.** You can turn it on in Settings, **Sources**. Before you do:

- ESPN has no public service for this. ScoreDeck reads the feed behind its website.
- Its terms, which are Disney's, forbid reading it with automated tools without permission, **even for personal use**.
- ScoreDeck has no agreement with ESPN. Turning it on is your own choice and responsibility.
- The feed may change, stop or block you at any time. ScoreDeck then uses the other sources.

If you represent one of these services and want something changed, please open an issue.

<br clear="right">

<details>
<summary><b>Limits of the free sources</b></summary>
<br>

- CricketData allows 100 requests a day. ScoreDeck keeps 15 in reserve. Two or three countries and a league or two are fine, and Settings, **Following** shows how many you need. A cricketer's career figures cost about 2 and load only when you ask.
- Cricket tables come from ESPN during a season. Afterwards, or with ESPN off, they come from CricketData, whose points include play-off wins and which has no table for some leagues.
- football-data.org allows 10 requests a minute, so after adding many clubs the last ones take a minute or two to fill in.
- On a busy day the first four live matches are followed play by play. The others are read every five minutes.
- Photos of footballers come from Wikimedia Commons, where people share them freely. Well-known players usually have one. The others are shown as a shirt with their number, and cricketers as their initials.
- Managers are shown for the clubs in the big leagues and for whoever was in charge on the day, as far as Wikidata knows. A new manager can take some days to appear.
- BALLDONTLIE allows 5 requests a minute and has no tables, so with ESPN off the NBA table is worked out from the season's results. It takes some minutes to fill in the first time.
- The ICC's site does not let apps read it, so its rankings come from Wikipedia, whose editors may take a day or so to update them. A page that does not look right is ignored.
- The list of winners is part of ScoreDeck, and newer versions of it come from this repository. Smaller trophies are left out.
- F1 has no live timing, only positions and laps, from ESPN.
- All times are shown in India Standard Time (IST) for now, wherever your Mac is.

</details>

## Privacy
- No accounts, analytics, ads or tracking. The people who made ScoreDeck receive nothing.
- Your keys are stored in your Mac's Keychain. Each is sent only to the service it belongs to.
- Scores are saved in `~/Library/Application Support/ScoreDeck`, and pictures in `~/Library/Caches/ScoreDeck`.
- Photos of players are asked for only when you open a match. Your Mac finds the face in each one by itself.
- The services you use, and the host of the flags (jsDelivr) and the list of winners (GitHub), can see your Mac's internet address, as with any website.
- Once a day ScoreDeck asks GitHub for the newest version number. It sends nothing about you or your teams, and you can turn it off in Settings, **General**.
- Widgets never use the internet.

To remove everything, delete the app and those two folders, then delete the items named `app.scoredeck.keys` in Keychain Access.

## Help

<details>
<summary><b>macOS asks about saved keys</b></summary>
<br>

Choose **Always Allow**, once for each key. A downloaded release asks again after each update, because macOS treats every version without a paid signature as a new app.

</details>

<details>
<summary><b>A widget is missing or shows an old score</b></summary>
<br>

- Check that ScoreDeck is running: its score or icon is in the menu bar.
- If ScoreDeck is not in the widget list, move it to Applications and open it again. Widgets do not load from a temporary folder.
- If a widget stopped changing after an update, get version 2.1.4 or later and open it once.
- If **Edit** is missing after updating from 1.8, remove the widget and add it again.
- A team that you keep off Overview redraws only when macOS next allows, usually every 15 minutes or more.

</details>

<details>
<summary><b>The old version still runs after an update</b></summary>
<br>

Quit leaves ScoreDeck in the menu bar. Click it, then the power button, and open ScoreDeck again. An update from Settings does this for you.

</details>

<details>
<summary><b>ScoreDeck says it cannot replace itself</b></summary>
<br>

- Quit it, drag it to Applications, and open it from there. It cannot update from the `.dmg` or from Downloads.
- If macOS did not allow it, use the link in Settings, **General**, and replace the app by hand. Your teams, keys and settings stay.
- A copy you [built yourself](#build-it-yourself) is never replaced with a download. Build it again instead.

</details>

<details>
<summary><b>A cricket story is missing from a team's page</b></summary>
<br>

Cricket stories are matched by the names in the headline and summary, so one that names only players may be missed. It is still under **Cricket** on the News page. To turn news off, open Settings, **Sources**.

</details>

Something else? Please open an issue, and leave your keys out of it.

## Build it yourself
You need Xcode 26 or later, free from the App Store. The command line tools alone are not enough.

```bash
./scripts/build-app.sh
```

```bash
open build/ScoreDeck.app
```

To keep it, drag `build/ScoreDeck.app` into Applications, then turn on **Open at login** in Settings. To work on the code in Xcode, open `Package.swift`.

<details>
<summary><b>Signing with a free Apple certificate</b></summary>
<br>

**To stop macOS asking about your keys after every build**, sign with a free Apple certificate: in Xcode, open Settings, Accounts, add your Apple Account, then choose your Personal Team, **Manage Certificates**, **+**, **Apple Development**. `scripts/build-app.sh` finds it by itself. It lasts a year. Without it, ScoreDeck still builds, but macOS ties permission to one exact build.

If signing fails with "unable to build chain", Apple's G3 certificate is missing. Xcode has a copy:

```bash
security add-certificates -k ~/Library/Keychains/login.keychain-db /Applications/Xcode.app/Contents/SharedFrameworks/DVTFoundation.framework/Versions/A/Resources/AppleWWDRCA-2030.cer
```

</details>

### Tests
```bash
swift test
```
The test data in `Tests/ScoreDeckCoreTests/Fixtures` has the shape of each service's answers, with invented people and headlines. The tests contact no service.

### Find your way around
| Folder | Holds |
|---|---|
| `Sources/ScoreDeckCore` | Models, services, refresh rules. Everything that is tested |
| `Sources/ScoreDeckUI` | Colours, the umpire and the badges, shared by the app and widgets |
| `Sources/ScoreDeck` | The app |
| `Sources/ScoreDeckWidget` | The widgets |
| `data` | The list of winners |
| `docs/DESIGN.md` | Why things are the way they are, version by version |
| `docs/RELEASING.md` | How to make a `.dmg` and publish a version |

<details>
<summary><b>Tools for working on the design, clubs and icon</b></summary>
<br>

In debug builds, `--demo-moments`, `--render-cards folder`, `--render-notch folder`, `--render-settings folder` and `--render-panel file.png` help check the design. `--render-readme folder` draws most of the pictures on this page. `NOTCH_ISLAND_APP=bundle.id` makes another app stand in for Vorssaint.

The widgets need no Apple developer team. `scripts/build-app.sh` puts them inside the app and signs them with `Resources/ScoreDeckWidget.entitlements`. To preview them, open `/System/Library/CoreServices/WidgetKit Simulator.app` and choose ScoreDeck.

Every club's numbers in each service are in `Sources/ScoreDeckCore/CatalogueClubs.swift`. Run `scripts/catalogue.py` each August, when clubs go up and down, and check the pairs it prints. Then run `scripts/managers.py`, which matches the clubs to Wikidata for their managers. `scripts/honours.py` rebuilds the list of winners in `data/honours.txt`, and `scripts/nations.py` the football countries. Cricket teams and leagues are in `Catalogue.swift`.

`--env-file path` loads keys for one run without touching the Keychain. Only the built `ScoreDeck.app` reads saved keys, so a copy straight from `swift build` starts without any. `--import-env path` saves them to it. See `docs/DESIGN.md` for the design.

The app icon is `Design/AppIcon.icon`. Edit it in Icon Composer (it comes with Xcode), run `./scripts/make-icon.sh`, and build again.

</details>

### Taking part
Issues and pull requests are welcome. Please run `swift test` first, never include a key, a club badge or a player photo, and add only services that people can use for free. By contributing you agree that your work is shared under the same licence.

<details>
<summary><b>Commit messages</b></summary>
<br>

Every commit starts with the app's version, the same one as `VERSION` in `scripts/build-app.sh`:

```
vMAJOR.MINOR.PATCH: What changed
```

- The middle number always has two digits, so versions line up: `v1.07.0`, `v3.20.2`. The app itself shows 1.7.0.
- **Major** for a big new stage, **minor** for new features, **patch** for fixes.
- Several commits can share a version. Raise it in the first commit that changes what the app does.
- Say what changed in a few plain words, starting with a verb: `v1.07.0: Add F1 events at the notch`.
- Only the first commit is different: `Initial Commit: message`.

</details>

## Licence
ScoreDeck is free software under the [GNU General Public License, version 3](LICENSE). Copyright © 2026 Prashant Sinha.

- **You may** use it, study it, change it and share it, for any purpose.
- **If you share it**, changed or not, you must pass on the source code and these same rights under the same licence. Nobody can turn it into a closed app.
- **There is no warranty.**

The licence covers ScoreDeck's own code and drawings. It does **not** cover scores, headlines, badges, photos or names, which belong to others and follow their own rules. See [NOTICE.md](NOTICE.md).

## Thanks
Football data provided by the [Football-Data.org API](https://www.football-data.org). Cricket data from [CricketData](https://cricketdata.org). Live football from [PitchAPI](https://pitchapi.dev). Formula 1 data from [OpenF1](https://openf1.org) and [Jolpica](https://github.com/jolpica/jolpica-f1). Badges from [TheSportsDB](https://www.thesportsdb.com). Flags from [country-flag-icons](https://gitlab.com/catamphetamine/country-flag-icons) and [flag-icons](https://github.com/lipis/flag-icons), both MIT. Circuit outlines from [f1-circuits](https://github.com/bacinger/f1-circuits), MIT. Photos from [Wikimedia Commons](https://commons.wikimedia.org) and managers from [Wikidata](https://www.wikidata.org). Rankings and winners from [Wikipedia](https://en.wikipedia.org), CC BY-SA 4.0. Headlines from [The Guardian](https://www.theguardian.com).
