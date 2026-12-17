<div align="center">
<img src="Design/AppIcon.png" width="128" alt="ScoreDeck's icon: a scoreboard showing 2:1, with a cricket ball, a football and a racing tyre behind it">

# ScoreDeck

**A free, open source Mac scoreboard for the cricket, football and Formula 1 you follow.**

The live score sits in your menu bar, big moments grow out of the notch, and widgets can sit on your desktop.

![Version 2.1.3](https://img.shields.io/badge/version-2.1.3-6A3FC8) ![macOS 26 or later](https://img.shields.io/badge/macOS-26%20or%20later-2D6BD0) ![Swift 6.2](https://img.shields.io/badge/Swift-6.2-F05138) [![Licence: GPL-3.0](https://img.shields.io/badge/licence-GPL--3.0-1F7A52)](LICENSE)

[Install](#install) · [Set up](#set-up) · [Features](#features) · [Data sources](#data-sources-and-their-rules) · [Privacy](#privacy) · [Build it yourself](#build-it-yourself) · [Licence](#licence)
</div>

![A six, a wicket, a goal, a red card, a race start and a hundred opening from the Mac's notch](docs/images/notch.gif)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/overview-dark.png">
  <img src="docs/images/overview-light.png" alt="The Overview page during a one-day match: the score, both batters, the bowler and the balls of the over">
</picture>

ScoreDeck is a hobby project. It is free, has no ads, accounts or tracking, and makes no money. It is not connected with any league, team, broadcaster or Formula 1.

<sub>The pictures here show sample data. Club badges are replaced with drawn shields, player photos are left out, and headlines are made up.</sub>

## Install
You need macOS 26 or later on a Mac with Apple silicon.

1. Download `ScoreDeck-<version>.dmg` from [Releases](../../releases/latest).
2. Open it and drag **ScoreDeck** to **Applications**.
3. Open ScoreDeck. The first time, macOS says it cannot check the app. Click **Done**.
4. Open **System Settings**, **Privacy & Security**, scroll down and click **Open Anyway**. You need to do this once for each version.

macOS asks because the app is not signed with a paid Apple developer account, which costs 99 USD a year. If you would rather not trust a download, [build it yourself](#build-it-yourself). Each release lists checksums, so you can compare your download with them:

```bash
shasum -a 256 ~/Downloads/ScoreDeck-*.dmg
```

## Set up
The first time you open ScoreDeck, it takes you through this one step at a time:

| | |
|---|---|
| ![The first page of the welcome](docs/images/welcome-hello.png) | ![Trying out where scores appear](docs/images/welcome-places.png) |

1. **Choose what you follow.** Pick national sides, clubs, leagues or Formula 1.
2. **Choose how live it should be.** ESPN is off. [Read this first](#espn).
3. **Add your own free keys.** It asks only for the ones your choices need, and you can skip this and do it later. Use a key you signed up for yourself: the services do not allow sharing one. Formula 1 needs none.
4. **Try where scores appear.** Click the menu bar, the notch and the widgets in the picture.
5. **Set your reminders**, then take a short tour of the window.

If you quit halfway, it carries on from the same step. To see it again, open the **Help** menu and choose **Set Up Again** or **Take the Tour**. Both are also in Settings, **General**.

| Key | Used for | Free limit | Sign up |
|---|---|---|---|
| CricketData | Cricket fixtures, results, career figures | 100 requests a day | [cricketdata.org](https://cricketdata.org/signup.aspx) |
| football-data.org | Football fixtures, results, tables | 10 requests a minute | [football-data.org](https://www.football-data.org/client/register) |
| PitchAPI | Live football scores | 15,000 requests a day | [pitchapi.dev](https://pitchapi.dev/get-api-key) |

Open Settings (Command-comma) and choose **Keys** to add or change them later. **Save and test** makes one request and says whether the key works. A key that is refused never replaces one that works. You can also copy `.env.example` to `.env`, fill it in and import it there.

If macOS asks to use the saved keys, choose **Always Allow**, once for each key. With a downloaded release it asks again after each update, because macOS treats every unsigned version as a new app.

## Features

![A tour of the pages](docs/images/tour.gif)

### What works without ESPN
| | ESPN off (as installed) | ESPN on |
|---|---|---|
| Fixtures, results, league tables | Yes | Yes |
| Live football score | PitchAPI: leagues and Champions League | Yes, cups too |
| Live cricket score | CricketData, up to half an hour behind, marked DELAYED | Ball by ball |
| Scorecards, line-ups, player figures | Finished matches you already have | Yes |
| Moments at the notch | Reminders and countdowns | Everything |
| Formula 1 calendar, results, standings | Yes | Yes, and positions during a race |
| News | The Guardian | ESPN and ESPNcricinfo too |

### Choose what you follow
<img src="docs/images/following.png" width="420" align="right" alt="Choosing Premier League clubs">

Open Settings, **Following**, and click **Add**. Click a league to see its teams, or search for a name.

Everything you follow is in the sidebar, under its sport. Click a team for its recent form, a countdown to its next match, and its fixtures, results and table. **Options** there chooses where it appears.

<br clear="right">

| Sport | Teams | Leagues |
|---|---|---|
| Cricket | 15 national sides, men and women, and T20 franchises | IPL, WPL, Big Bash (men and women), PSL, SA20, The Hundred (men and women), CPL, ILT20, Major League Cricket, BPL |
| Football | The 176 clubs in the leagues beside, except the Champions League | Premier League, Championship, La Liga, Bundesliga, Serie A, Ligue 1, Eredivisie, Primeira Liga, Brasileirão, Champions League |
| Formula 1 | | All races |

- **Drag to change the order.** When several things are live, the first leads the menu bar and widgets.
- A **team** covers all its competitions. A **league** covers every match in it, with its table.
- **Overview** puts it on the Overview page, the menu bar and widgets. **Notch** and **Reminders** do what they say. Leagues start with those two off.
- On a busy day the first four live matches are followed play by play. The others are read every five minutes.
- The page shows how many of CricketData's 100 daily requests your cricket needs. Two or three countries and a league or two are fine.

### Live scores and scorecards
Click a match for its scorecard or line-ups, and click a player for figures. This needs [ESPN](#espn).

![A scorecard during a match](docs/images/scorecard-light.png)

If ESPN fails during a match, ScoreDeck switches to the other sources by itself.

### Tables and team pages
| | |
|---|---|
| ![A team page](docs/images/team-light.png) | ![League tables](docs/images/table-light.png) |

### Formula 1
![The drivers' standings](docs/images/f1-dark.png)

### Menu bar
<img src="docs/images/menubar-light.png" width="320" alt="The panel under the menu bar item">

### News
![The News page, with made-up headlines](docs/images/news-light.png)

The **News** page has headlines about what you follow, with a tab for each sport and one for **Transfers**. Each team and league page has a **News** tab too. A click opens the story in your browser.

| Source | Gives |
|---|---|
| The Guardian | Cricket, football, Formula 1, and transfers during the windows. Its feeds are for personal, non-commercial use |
| ESPNcricinfo | Cricket, with the IPL auction and trades |
| ESPN | Formula 1, your clubs and leagues, and daily transfer rumours |

- Only the headline, source, time and link are saved, never the article or its pictures.
- **Transfers** is stories, not a list of confirmed deals. No free source for one was found. Rumours carry a **Rumour** label.
- Headlines are read again every 30 minutes, only while the main window is open. News never appears at the notch.
- To turn news off, open Settings, **Sources**. ESPNcricinfo and ESPN headlines appear only while ESPN is on.
- Cricket stories are matched by the names in the headline and summary, so one that names only players may miss your team's page. It is still under **Cricket**.

### Moments at the notch
While ScoreDeck is running, these grow out of the notch for 4 to 6 seconds. The notch stretches sideways, then dips a little:

```
drawing  |  camera  |  what happened
         who, how and the score
```

The line below the camera rolls over when there is more to say. Every card is the same size, 392 by 54 points, and each event has its own animation:

- **Any match:** a reminder, the last 10 seconds before the start, the toss, play starting, stopping and starting again (rain, wet ground, bad light, drinks, lunch, tea, innings break, stumps, half-time), injuries, and the result.
- **Cricket:** fours, sixes, wickets by type, no-balls, fifties, hundreds, five-wicket hauls, partnerships, team hundreds and umpire reviews.
- **Football:** goals and goals ruled out, penalties given, scored, saved and missed, yellow and red cards, substitutions with shirt numbers, corners, added time, extra time, and every kick of a shoot-out with the score so far.
- **Formula 1:** the start of races, sprints and qualifying, a new race leader, your driver gaining or losing places, pole position, the last five laps, the winner and podium, and a new championship leader.

Below the camera is a sentence that starts with whoever did it: "Kohli hits a six off Hasaranga", "Norris takes the lead".

For F1, choose your driver in Settings, **Notch**. A new leader or place shows only once it has lasted about 10 seconds, so pit stops do not set off a string of cards. Safety cars, red flags and pit stops are not shown, because no free source has them live. **The F1 events have not been tried during a real race yet.** The first chance is the opening race weekend in March 2027.

They come from what the live feed sends. Added time in minutes and penalties being given need the feed's commentary, which smaller competitions do not have.

Click one to open the match. Confetti is only for good news for teams you follow, or big hits in a match without one. If two of them meet, nobody gets it. To choose what appears, or to preview the animations, open Settings, **Notch**.

- **With Vorssaint:** moments open around its island, with their text below it. They wait while it is open, and leave if you open it. One that has waited too long is dropped: 30 seconds for goals, wickets, red cards, breaks and results, 12 for most others. Nothing in Vorssaint needs changing.
- On a screen without a notch, they open from the top edge, over the menu bar.
- They need ESPN's feed, so they stop when ESPN is off. They appear when the feed reports them, which is after the real event.
- Corners are found from a rising count.

### Before a match
In Settings, **Reminders**, choose how long before a match or F1 session to be reminded. Races, sprints and qualifying count; practice does not. The notch then counts down the last 10 seconds to the published start time, unless the live feed reports a delay. For a race that is the start of the formation lap, so the lights get their own card a few minutes later. You can also turn on macOS notifications, which arrive even when ScoreDeck is closed.

To put a match in your calendar, click the calendar button beside it in the fixtures, or add all of them from Settings, **Reminders**. ScoreDeck can only add events, so it cannot move one if a match is rescheduled.

### Running in the background
Quit (Command-Q or the Dock) closes the window and the Dock icon, but ScoreDeck stays in the menu bar and keeps following matches. Open it again as usual. To stop it fully, click the menu bar item, then the power button. To make Quit stop it, turn off **Keep running in the background after Quit** in Settings, **General**. After a restart of the Mac it runs only if **Open at login** is on.

After a new build, stop ScoreDeck fully and open it again, or the old version keeps running.

### Desktop widgets
![Small, medium and large widgets](docs/images/widgets-light.png)

Build and open ScoreDeck once. Then Control-click the desktop, choose **Edit Widgets**, and search for ScoreDeck.

| Size | Shows |
|---|---|
| Small | The match being played, with "+2 more on" if there are others, or the next fixture |
| Medium | Two matches when any are being played, or the next three fixtures |
| Large | Up to three matches being played, next fixtures, the latest result and the next F1 session |

To change one, Control-click it and choose **Edit**. Each copy keeps its own settings, so a football widget can sit beside a cricket one:

| Setting | Choices |
|---|---|
| Show | Everything I follow, one sport, or only these teams or leagues |
| When several are live | My order, closest to finishing, latest to start |
| When nothing is live | Next match, latest result, or a table |

A team or league you pick there shows even if it is kept off Overview, but then only redraws when macOS next allows, usually every 15 minutes or more. If **Edit** is missing after updating from 1.8, remove the widget and add it again.

- Widgets show the scores ScoreDeck has saved. They never use the internet or your daily requests, so **keep ScoreDeck running** for new scores.
- macOS decides when widgets redraw. ScoreDeck asks at once for a goal, a start or a finish, and about every ten minutes during play. For ball-by-ball scores, use the menu bar.
- Every score in play shows its age. LIVE goes away when the score is five minutes old.
- With ESPN off in Settings, widgets leave out its scores for matches still being played.
- If ScoreDeck is missing from the widget list, move it to Applications and open it again. Widgets do not load from a temporary folder.

## Data sources and their rules
**ScoreDeck has no server.** Your Mac asks each service directly, with your own keys, so each service's terms apply to you. All of them are meant here for personal, non-commercial use. If you want to use any of this commercially, ask the service first. This is a plain reading of their terms in December 2026, not legal advice, and terms change.

| Service | Gives | Key | What its terms say |
|---|---|---|---|
| [CricketData](https://cricketdata.org/terms-of-use/) | Cricket fixtures, results, careers | Your own | Personal and non-commercial. Never use another person's key or several accounts |
| [football-data.org](https://www.football-data.org/coverage) | Football fixtures, results, tables, crests | Your own | Free for the leagues used here |
| [PitchAPI](https://pitchapi.dev/terms) | Live football scores | Your own | Any use |
| [OpenF1](https://openf1.org/) | F1 calendar and drivers | None | Personal, educational and non-commercial fan projects |
| [Jolpica](https://github.com/jolpica/jolpica-f1/blob/main/TERMS.md) | F1 results and standings | None | Non-commercial, licensed CC BY-NC-SA 4.0 |
| [TheSportsDB](https://www.thesportsdb.com/documentation) | Cricket badges, cup fixtures | Its public free key | 30 requests a minute |
| [The Guardian](https://www.theguardian.com/help/terms-of-service) | Headlines, from its RSS feeds | None | Personal and non-commercial. Its terms also limit automated tools, so ScoreDeck reads only the public RSS feeds, every 30 minutes, and keeps no articles |
| [ESPN and ESPNcricinfo](https://disneytermsofuse.com/english/) | Live scores, scorecards, more news | None | **Automated access is not allowed.** Off until you turn it on |

### ESPN
**ESPN is off when you install ScoreDeck, and nothing is sent to it, not even for pictures.** You can turn it on in Settings, **Sources**. Before you do:

<img src="docs/images/sources.png" width="380" alt="Settings, Sources, with ESPN off">

- ESPN has no public service for this. ScoreDeck reads the feed behind its website.
- Its terms, which are Disney's, forbid reading it with automated tools without permission, **even for personal use**. Your key or your name does not change that.
- ScoreDeck has no agreement with ESPN. Turning it on is your own choice and responsibility.
- The feed may change, stop or block you at any time.

If you represent one of these services and want something changed, please open an issue.

### Limits of the free sources
- CricketData allows 100 requests a day. ScoreDeck keeps 15 in reserve. A cricketer's career figures cost about 2 requests and load only when you ask.
- Cricket tables come from ESPN during a season. Afterwards, or with ESPN off, they come from CricketData, whose points include play-off wins and which has no table for some leagues.
- football-data.org allows 10 requests a minute, so after adding many clubs the last ones take a minute or two to fill in.
- Footballers have no photos, so their shirt numbers are shown. Some cricketers have none either, so their initials are shown.
- F1 has no live timing, only positions and laps for the notch, from ESPN.
- All times are shown in India Standard Time (IST) for now, wherever your Mac is.

## Privacy
- No accounts, analytics, ads or tracking. The people who made ScoreDeck receive nothing.
- Your keys are stored in your Mac's Keychain. Each is sent only to the service it belongs to.
- Scores are saved in `~/Library/Application Support/ScoreDeck`, and pictures in `~/Library/Caches/ScoreDeck`.
- The services you use, and the host of the flags (jsDelivr), can see your Mac's internet address, as with any website.
- Widgets never use the internet.

To remove everything, delete the app and those two folders, then delete the items named `app.scoredeck.keys` in Keychain Access.

## Build it yourself
You need macOS 26 or later and Xcode, free from the App Store. The command line tools alone are not enough.

```bash
./scripts/build-app.sh
```

```bash
open build/ScoreDeck.app
```

To keep it, drag `build/ScoreDeck.app` into Applications, then turn on **Open at login** in Settings. To work on the code in Xcode, open `Package.swift`.

**To stop macOS asking about your keys after every build**, sign with a free Apple certificate: in Xcode, open Settings, Accounts, add your Apple Account, then choose your Personal Team, **Manage Certificates**, **+**, **Apple Development**. `scripts/build-app.sh` finds it by itself. It lasts a year. Without it, ScoreDeck still builds, but macOS ties permission to one exact build.

If signing fails with "unable to build chain", Apple's G3 certificate is missing. Xcode has a copy:

```bash
security add-certificates -k ~/Library/Keychains/login.keychain-db /Applications/Xcode.app/Contents/SharedFrameworks/DVTFoundation.framework/Versions/A/Resources/AppleWWDRCA-2030.cer
```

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
| `docs/DESIGN.md` | Why things are the way they are, version by version |
| `docs/RELEASING.md` | How to make a `.dmg` and publish a version |

In debug builds, `--demo-moments`, `--render-cards folder`, `--render-notch folder`, `--render-settings folder` and `--render-panel file.png` help check the design. `--render-readme folder` draws most of the pictures on this page. `NOTCH_ISLAND_APP=bundle.id` makes another app stand in for Vorssaint.

The widgets need no Apple developer team. `scripts/build-app.sh` puts them inside the app and signs them with `Resources/ScoreDeckWidget.entitlements`. To preview them, open `/System/Library/CoreServices/WidgetKit Simulator.app` and choose ScoreDeck.

Every club's numbers in each service are in `Sources/ScoreDeckCore/CatalogueClubs.swift`. Run `scripts/catalogue.py` each August, when clubs go up and down, and check the pairs it prints. Cricket teams and leagues are in `Catalogue.swift`.

`--env-file path` loads keys for one run without touching the Keychain. `--import-env path` saves them to it. See `docs/DESIGN.md` for the design.

The app icon is `Design/AppIcon.icon`. Edit it in Icon Composer (it comes with Xcode), run `./scripts/make-icon.sh`, and build again.

### Taking part
Issues and pull requests are welcome. Please run `swift test` first, never include a key, a club badge or a player photo, and add only services that people can use for free. By contributing you agree that your work is shared under the same licence.

### Commit messages
Every commit starts with the app's version, the same one as `VERSION` in `scripts/build-app.sh`:

```
vMAJOR.MINOR.PATCH: What changed
```

- The middle number always has two digits, so versions line up: `v1.07.0`, `v3.20.2`. The app itself shows 1.7.0.
- **Major** for a big new stage, **minor** for new features, **patch** for fixes.
- Several commits can share a version. Raise it in the first commit that changes what the app does.
- Say what changed in a few plain words, starting with a verb: `v1.07.0: Add F1 events at the notch`.
- Only the first commit is different: `Initial Commit: message`.

## Licence
ScoreDeck is free software under the [GNU General Public License, version 3](LICENSE). Copyright © 2026 Prashant Sinha.

- **You may** use it, study it, change it and share it, for any purpose.
- **If you share it**, changed or not, you must pass on the source code and these same rights under the same licence. Nobody can turn it into a closed app.
- **There is no warranty.**

The licence covers ScoreDeck's own code and drawings. It does **not** cover scores, headlines, badges, photos or names, which belong to others and follow their own rules. See [NOTICE.md](NOTICE.md).

## Thanks
Football data provided by the [Football-Data.org API](https://www.football-data.org). Cricket data from [CricketData](https://cricketdata.org). Live football from [PitchAPI](https://pitchapi.dev). Formula 1 data from [OpenF1](https://openf1.org) and [Jolpica](https://github.com/jolpica/jolpica-f1). Badges from [TheSportsDB](https://www.thesportsdb.com). Flags from [country-flag-icons](https://gitlab.com/catamphetamine/country-flag-icons) and [flag-icons](https://github.com/lipis/flag-icons), both MIT. Headlines from [The Guardian](https://www.theguardian.com).
