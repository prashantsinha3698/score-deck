# ScoreDeck: Version 1 design (16 December 2026)

Version 1.1, at the end, replaces the live-score parts of this page.

A personal, free, native Mac scoreboard for India cricket, IPL, Real Madrid and F1. The score should be readable from the menu bar without clicking.

## Version 1
- Menu bar score, popover, and a window with Overview, Cricket, Football and Formula 1.
- Standard Settings window (Command-comma): launch at login, API keys, data sources.
- Local cache, so the last known data shows immediately and offline.
- Later: match details, notifications and widgets (Version 2); F1 lap charts (Version 3).

## Data sources (tested with real responses)
| Data | Source | Notes |
|---|---|---|
| India men and women, IPL | CricketData | 100 hits a day. Scores can be minutes behind. |
| Real Madrid fixtures, tables, today's games | football-data.org | Free scores are delayed. 10 calls a minute. |
| Real Madrid live score and scorers | PitchAPI | La Liga and Champions League only. Run by one person. |
| Real Madrid cup ties | TheSportsDB | Fixture and result only, no live score. |
| F1 schedule | OpenF1 | Already has 2027. |
| F1 results and standings | Jolpica | Fall back to last year when the new season is empty. |

Rejected: the Cricbuzz scraper (data rights) and API-Football (100 calls a day, adds nothing needed).

## Rules learned from the real responses
- India's matches may not be on the first page of "current matches", so find India's series and follow those.
- A failed scorecard request can cost 10 hits, so never request scorecards automatically.
- Innings labels can be wrong ("Bhutan,Bahrain Inning 1"). When a label names both teams, it is the side that did not bat in the previous innings.
- football-data.org uses 00:00 UTC with status SCHEDULED when a kick-off time is not decided. Show "Time TBC".
- CricketData puts the key in the URL, so errors must never include URLs.

## Behaviour
- Cricket polling spreads the remaining daily hits over the remaining play, between 3 and 60 minutes, keeping 15 in reserve. It sleeps from stumps until the next day's start.
- Real Madrid live: every 30 seconds, only during the match.
- Failures back off from 1 to 60 minutes. Old data stays visible with its age.
- LIVE appears only for a match in progress with a recent score. Otherwise the app shows when it last updated.
- All times are shown in IST.

## Approach
A Swift package: `ScoreDeckCore` (models, providers, refresh rules, all testable) and `ScoreDeck` (SwiftUI). It builds with the command line tools or Xcode. Widgets came in Version 1.3, without an Xcode project. Target is macOS 26.
Alternatives: an Xcode project from day one (blocked until the download ends), or one provider per sport (leaves gaps in cups and tables).
Keys live in the Keychain. `.env` is only an import source and is ignored by git.

# Version 1.1 (16 December 2026)
Reason: during India v Sri Lanka the score was far behind. Polling was about 12 minutes apart, and CricketData itself was about an over late.

| Data | Source | Notes |
|---|---|---|
| Live scores, scorecards, line-ups | ESPN website feed | Free, no key, unofficial. Terms do not allow automated access. Off until turned on since version 2.0. |
| Cricketer careers | CricketData | On request only, about 2 hits each. Birthday picks the right namesake. |
| Flags, badges, photos | See README | Downloaded when needed and kept on disk. |

- ESPN's push service sends a full snapshot, then numbered JSON patches. A gap in the numbers or a silent connection means reconnect and start from a new snapshot.
- CricketData and PitchAPI take over a match when ESPN fails for it.
- With ESPN off, CricketData sent 42.3 overs when the innings had ended at 50. Its scores are marked DELAYED, never LIVE, and the source that is further into the match always wins.
- Celebrations compare the card before and after each update. A new innings or the first load never triggers one. Reduce Motion removes the confetti.
- Keys load off the main thread, because macOS can stop to ask permission and would freeze the window.
- The LIVE dot does not pulse. A repeating animation kept the app near 24% CPU.

# Version 1.2 (16 December 2026): the umpire
**Idea.** An umpire with both arms up. It is the signal for a six, and it is also how people celebrate a goal or a win. He is the app icon, and inside the app he signals each ball: four, six, out, wide, no-ball, bye and leg bye. He also introduces celebrations and stands in the menu bar when nothing is on.

**Colours.** A day-night match: pink ball, marigold sunset, plum sky. They live in `Theme.swift`. Pink marks play happening now and wickets. Each sport has one accent: green for cricket, blue for football, marigold for Formula 1. Settings offers Day, Night or Match my Mac.

**Icon concepts compared at 240, 64, 32 and 16 pixels** (`Design/Concepts`):
- Seam (a ball with an S seam): reads as a baseball.
- Umpire: chosen. Clear at 16 pixels and works for every sport.
- Placard (a fan holding a smiling sign): looks like a known cartoon character.
- Timber (flying stumps): cricket only, and fades on dark backgrounds.

**From an earlier design brief**
- Used: one central palette, light, dark and system themes, status in words as well as colour, tabular digits, a layered Icon Composer icon, restrained motion, Reduce Motion.
- Not used: the abstract S with a dot (could be any app), the pastel navy and mint palette (too quiet for this brief), Favourites in the sidebar (the app already shows only followed teams), six separate design documents.
- Later: widgets. Added in Version 1.3.

**Ball labels.** Written as a scorer would: 1, 4, 6, W, WD, NB, NB+4, 1B, 1LB. Wides and no-balls do not count towards the six.

**Photos.** ESPN's resizer squashes pictures unless the address includes `scale=crop`.

# Version 1.3 (16 December 2026): desktop widgets
**Signing.** Tested first: macOS loads a widget extension signed ad hoc, so no Apple team or Xcode project is needed. SwiftPM builds it as a program that starts in `NSExtensionMain`, and the build script wraps it in an `.appex`.

**Sharing scores.** A widget must be sandboxed, and an app group is meant for apps with a team. Instead, the widget's entitlements allow it to read two folders: the saved scores and the saved pictures. It cannot write to them or read anything else of the app's. It has no network access. This exception is not allowed in the App Store, which does not matter for a personal app. With a paid team, an app group would replace it.

**Structure.** `Board` in `ScoreDeckCore` decides what is on, next and finished for both the app and the widgets. `WidgetBoard` adds what each size shows, the timeline and when to redraw. `ScoreDeckUI` holds the theme, the umpire and the badges.

**Honest ages.** macOS may redraw late, so each reading of the cache produces a timeline of up to a day. Every entry has its own age, and LIVE ends exactly five minutes after the score was fetched. CricketData and football-data.org scores are marked DELAYED, never LIVE. The passing of time alone never swaps one source's score for another's.

**ESPN switch.** The widget cannot read the app's settings, so the switch is saved with the scores. With it off, ESPN cards for unfinished matches are left out.

**Size.** A widget stores a picture for every timeline entry. Ticks thin out as a score ages, and badges are stored at 60 pixels, which cut the large size from 3.4 MB to 1.2 MB.

# Version 1.4 (16 December 2026): moments at the notch
**Why not Live Activities.** macOS 27.3 has them, but on a Mac with a notch instead of a Dynamic Island they sit in the menu bar, where the score already is, and the system replaces custom animations with its own. So ScoreDeck draws its own panel.

**Sharing the notch with Vorssaint.** Vorssaint 3.4.6 keeps an island there (253 by 32 points at rest, window level 26) and has no way for other apps to add to it. Its source is GPL; none of it is used here. ScoreDeck's panel is one level lower and starts at the top edge of the screen, so the card and the notch look like one black shape and the island stays on top. Text and drawings stay below the island. An earlier build started where the island ends, which looked detached from the notch outside full screen. `NotchPanel` overrides `constrainFrameRect` because macOS would otherwise push it below the menu bar. Island sizes come from `CGWindowListCopyWindowInfo`, which needs no permission for positions. Notices only widen the island, so they are not in the way; more than 12 points taller than the notch means open. The size is read only while a moment is waiting or showing.

**What the feed does.** Watching two live matches showed that a ball and its runs can arrive up to 16 seconds apart, in either order, and a ball can be corrected seconds later. So a wicket is taken from the scorecard line, which says who and how, a corrected ball counts, and each event has a key so it shows once.

**Structure.** `Moment.all` finds every event between two scorecards, and `Moment.main` picks the one for the app's own banner. `MomentQueue` handles turns and drops old ones. `NotchPlace` decides where to hang and whether the other island is open. All are in `ScoreDeckCore` and tested. `MomentScene` in `ScoreDeckUI` draws each animation from the time alone, so any frame can be rendered and checked. With Reduce Motion on, it shows the last frame.

**Signing.** Without an Apple certificate, every rebuild loses Keychain permission. The login keychain keeps a partition list for each key, and for any app without an Apple team it holds the hash of one exact build. A self-signed certificate ("ScoreDeck Local Signing") was tried and does not help: it satisfies the key's application list but not the partition list. A test in a keychain outside `~/Library/Keychains` wrongly passed, because partition lists are not enforced there. A certificate from an Apple team, including Xcode's free Personal Team, is listed by team instead. Tested on 16 December 2026: after allowing each key once, a changed build read all three without asking. The build script uses one when it is valid.

# Version 1.5 (16 December 2026): more moments, reminders and background running
**One size.** Every card is 400 by 90 points below the notch. Only the time on screen differs.

**New moments.** Football ones come from ESPN's `keyEvents`, its `shootout` list, and for large competitions its `commentary` (penalties given, added time). Delays carry no player, so the name of an injured player is read from the sentence. Cricket ones come from the `matchnote` entries, which are the scorer's own sentences: "Rain: …", "Over 33.4: Review by …". A pause can arrive both as a note and as the match state, so both use the same key and it shows once. Cards saved by older versions have no notes, so nothing is announced on the first update. A goal that disappears is shown as "No goal!", without naming video review, because the feed does not give the reason.

**Waiting.** Goals, wickets, red cards, breaks and results wait up to 30 seconds for their turn, the rest 12.

**Countdown.** It follows the clock and the published start time, so it is right even when it appears late. It shares its key with the feed's own news of the start, so a match is not started twice. It is skipped when the feed says delayed or postponed.

**Background.** A widget cannot show notch cards or follow a match, so the app has to keep running. `AppDelegate` answers Quit by closing its windows and dropping the Dock icon. Log out, restart and shut down carry a reason in the quit request and are never held up. While a match is on or near, the app asks macOS not to slow it down; the Mac can still sleep.

**Calendar.** Write-only access through EventKit. What was added is remembered by start time, so a match that moves can be added again. A Test is one all-day event over five days.

# Version 1.6 (16 December 2026): a slimmer card
**Why.** The 1.5 card hung 122 points down from the top of the screen, which was too much for something that appears many times in a match. Its contents sat below the camera and left the space beside it empty.

**Layout.** The card is now the notch itself, stretched to 392 by 54 points: the drawing on the left of the camera, a headline of one or two words on the right, and one line of text in the 22 points below. Both sides are the same width, and their contents are centred in the space that is left. `Moment.headline` shortens titles for this, and `Moment.lines` breaks long facts into lines that take turns. VoiceOver still reads everything at once.

**Motion.** The wings spread from behind the camera, then the lower edge drops and the line rolls in, with a short run of light in the event's colour. Closing runs the other way. Reduce Motion replaces this with a quick fade.

**With Vorssaint.** Its island at rest is up to 253 points wide, which leaves 62 points on each side, enough for both wings. If it widens for a notice, the card widens too, so its contents are never covered. That is the only time the size changes.

# Version 1.7 (17 December 2026): clearer words, a better Keys page and Formula 1
**Wording.** The feed writes a ball as "Hasaranga to Kohli", which reads as if the bowler hit it. Every event now has a sentence that starts with whoever did it: "Kohli hits a six off Hasaranga", "Pathum Nissanka is out for 42 off 51". The plan put "Kohli hits a six!" beside the camera, but that space is 57 points wide and names do not fit at a readable size. So the short title stays there and the sentence goes below. Four byes and leg byes have their own title, because they are not the batter's runs. A sentence too long for one line breaks near its middle.

**Keys.** `Provider.check` makes one request and returns a `KeyCheck`. CricketData answers a wrong key with status 200 and a reason, football-data.org with 400, PitchAPI with 401. A key that is right but out of requests counts as right. If the service cannot be reached, the key is saved only when there is none to lose.

**Formula 1.** `F1Watch` compares readings of ESPN's F1 scoreboard, taken every 15 seconds while a race, sprint or qualifying is on. A new leader or place counts after 10 seconds, which means two readings. Readings more than 75 seconds apart start afresh, so nothing old is announced. A race starts when the leader is on lap 1, not at the published time, which is the formation lap.

**Race length.** ESPN's circuit record gives 55 laps for Abu Dhabi, but the 2026 race had 58. So the last five laps use the length of the same Grand Prix in earlier years, from Jolpica. If a year was up to three laps shorter than the one before, it was cut short, and the longer one is used. A race with no earlier year has no such card.

**Not known until the first race weekend, in March 2027.** How quickly ESPN updates positions during a race, and whether its lap count starts at 0 or 1.

# Version 1.8 (17 December 2026): choose what you follow
**Follows.** `Follow` is an id, its place in the list and three switches. `Catalogue` holds what can be followed and what each service calls it. Everything that used to ask "is this India?" or "is this Real Madrid?" now asks which follows cover the match. The list is saved in the app's settings and copied into the saved scores, because widgets cannot read the settings.

**The same club everywhere.** Each `FootballTeam` carries the number of the service it came from, such as `fd-86` or `espn-86`, and the catalogue joins them. A name is compared only when there is no number. `scripts/catalogue.py` paired 176 clubs across three services, and every pair it made was then read through.

**Cricket series.** A match does not say which league it is in, so that comes from the series it was listed under. National sides are found by the wording of the series ("tour of Australia"), which keeps A teams and under-19s out. Some series have an end and no start; they are taken to last 30 days.

**Saved scores.** `cache-v2.json` replaces `cache-v1.json`. The old file is read once, converted and removed. Cup ties are fetched again, because they now come from ESPN.

**Busy days.** At most three coming matches and three results per league appear on Overview. The first four live matches, in the user's order, get the push connection; the rest are read every five minutes. football-data.org jobs beyond nine a minute wait for a later round, so that nothing else has to wait with them.

**Confetti.** One followed team in a match has friends and rivals. With none, big hits still count. With two, nobody gets it. Following a league takes no side.

**Found on the way.** ESPN lists cricket by the date at the ground and football by the date in New York. Until now cricket used New York too, so a Test starting in the Australian morning was never found. football-data.org leaves out the last day asked for, so a weekend's matches appeared a day late.

**How it was checked.** Lists, scores, order, fixtures and widgets were written out for the same saved scores at 12 moments with 1.7 and with 1.8, and the two files were identical. Real requests were then made for Australia, Big Bash, ILT20, Barcelona, Arsenal, the Premier League and the Bundesliga.

# Version 1.9 (17 December 2026): tabs, team pages, badges for everyone and widgets you can set

**Asked for:** tabs and folding sections instead of one long list (click Premier League, then see its teams), a flag or badge for every team, more fun, and the settable widgets from the plan.

- **Picker.** A tab for each sport with a count, then leagues that fold. Opening one closes the last, so the list never grows long. National teams are one row per country with Men and Women buttons. What you have chosen stays in a tray at the top, because it could be inside a closed league. Search covers all sports at once.
- **Sidebar and team pages.** Follows sit under their sport. Clicking a sport opens its page and shows its teams; only the arrow folds them. These are plain rows, because the name of a `DisclosureGroup` folds it instead. A name that does not fit becomes its short form, so the two Royal Challengers sides read "RCB" and "RCB Women". The selection is one saved string, `Place`: a page name or a catalogue id. A page shows form, a countdown, fixtures, results and the table. Form comes from the results that are saved, so cricket teams may have fewer than five.
- **Sport pages** have tabs, and fixtures are grouped by day, so rows no longer repeat the date. Tables and race weekends fold.
- **Badges.** ESPN lists a logo for every cricket team, but 41 of those addresses lead nowhere, so they come from TheSportsDB. The addresses are written into `CataloguePictures.swift`, which replaced a monthly request for IPL badges. League logos are made for white paper and sit on a white tile. A few white crests get a dark tile, and Juventus and Tottenham a white one. A side with no picture, or one that fails to load, gets a shield with its short name, always in the same colour.
- **Motion** (sliding tabs, confetti on following, the badge on a team page) stops when Reduce Motion is on.

**Widgets.** A widget's settings become a `WidgetChoice`, which is applied by changing what counts as followed before the board is made, so the app and widgets still share one set of rules. "Closest to finishing" compares sports by how much of the match is gone: overs, wickets or runs left for cricket, minutes for football.

Xcode normally writes the description of a widget's settings. `swift build` does not, so `scripts/build-app.sh` runs Apple's `appintentsmetadataprocessor` on what the compiler left, and stops if the settings are not in the result. That tool comes only with Xcode.

**How it was checked.** 148 tests. Every badge was drawn and looked at. All three widget sizes were drawn for 12 settings, day and night, with real saved scores and made-up live ones.

## Version 1.9.2 (17 December 2026): officials for every sport and a new icon

**Asked for:** a referee for football, the open team marked in its table, and an icon that does not look like a cricket app.

- **Icon.** One ball made of a tyre, a cricket ball and a football, split by curved seams, on the app's violet. It replaces the umpire from version 1.2, and the menu bar shows the same ball in one colour. A split-flap scoreboard and a fan of cards were also drawn (`Design/Concepts/5` and `6`); both lost the sports at 16 pixels.
- **Officials.** `Official` draws whoever runs that sport's match: the umpire, a referee with a whistle who raises an arm for the kick-off, or a marshal waving the chequered flag. They share the umpire's body shapes. The umpire still signals each ball in cricket.
- **Tables.** On a team's page only that team's row is marked, even if others in the league are followed. On the sport and league pages, where no team is open, followed teams stay bold.

## Version 2.0 (17 December 2026): news and transfer stories

**Asked for:** news, and transfers and deals.

- **What is kept.** `Story` holds a headline, link, time, publisher, sport, kind and the catalogue ids it is about. Article text is never saved. ESPNcricinfo's one-line summary is read to work out the teams, then dropped. Only `https` links on the publishers' own sites are accepted.
- **Which lists are read.** `NewsFeed.wanted` picks them from what is followed, and no list twice: India, India Women, the IPL and RCB share one. With ESPN off, only The Guardian is asked. The Guardian refuses a client that pretends to be a browser, so the app gives its own name.
- **What a story is about.** Football uses the publishers' labels: The Guardian's topic addresses and ESPN's team numbers. ESPN adds general stories to every club's list, so being in the list proves nothing. A round-up labelled with more than five clubs counts only for those in its headline. Guardian cricket uses labels and headlines, not its summaries, which can hold a whole live blog. ESPNcricinfo has no labels, so names decide, and "women", "WPL", "she" or "her" sends a story to the women's teams.
- **Transfers.** A story counts if The Guardian or ESPN files it there, or the headline says so. ESPN also files features there, so its headline must mention a move. "Rumour", "gossip" and "linked with" mark rumours. For cricket it means auctions, trades and retentions.
- **When.** Every 30 minutes while the main window is open, in a lane of its own, so a slow publisher never delays a score.
- **The page.** The newest headline gets a large card with its team's badge behind it, since there are no pictures to use. The badge beside a story is a followed team first, then whoever the headline names first.

A test copy now never reads the saved keys when its key file is missing. One did during this work.

**How it was checked.** 158 tests, with headlines saved from the real feeds. All 14 lists for the user's follows were read for real, and every page was drawn by day and night. Not yet seen: The Guardian's rumour column, which has been silent since 2 September and should return in January.

**Ready to share.** From this version the app can be used by anyone, so:
- ESPN starts switched off. `ESPNSwitch` checks the address of every request, the live connection and every picture, so off means ESPN is never contacted. Turning it on first says that ESPN's terms do not allow this.
- Test data has invented people and headlines, and only the fields the app reads.
- `scripts/release.sh` makes the `.dmg` and `.zip` with an anonymous signature: see `RELEASING.md`.

## Version 2.1 (18 December 2026): a welcome and a tour

**Asked for:** an onboarding for new installs that people click through, to get to know the app, choose teams and add keys.

- **Setup.** Six steps in one sheet: hello, teams, how live, keys, places, ready. `SetupStep.steps` leaves out the keys when nothing followed needs one. The step is saved by name, so quitting halfway carries on there. Someone updating already follows something and has no saved step, so it stays away.
- **How live comes before keys**, because PitchAPI's key is not needed when ESPN is on. The free services are chosen to begin with, and ESPN still asks its question.
- **Try it.** The picture of a Mac is drawn by the app. The notch card in it is the real one, and **Play on my screen** plays it at the real notch. Samples come from the sports they follow.
- **Tour.** Four notes point at the real window. A note opens half a second after its page: macOS closes one that appears while the page behind it changes.
- **Skip for now** is not the default button, so Return in a key's field tests the key and does not leave the page.
- A team's page now says which key is missing, not only that there are no fixtures.

**How it was checked.** 163 tests. Every step was drawn by day and night, then clicked through as a new user in a separate copy: following one country, following only Formula 1, quitting halfway, the tour, and opening it again. Adding a working key from the welcome was not tried there. It is the same form as in Settings.

**2.1.1, asking for notifications.** A refusal was only a red line of text. Now there is a button that brings up the question from macOS, a green tick once it is allowed, and only then a working switch. If it was refused, the button opens ScoreDeck's page in System Settings, and the tick appears by itself when it is turned on there. macOS refuses without asking when an app runs from a temporary folder, whatever its signature, so that case has its own message.

**2.1.2, a new icon.** The ball made of three sports was three drawings in one, and its stitches, spokes and patches turned to noise at Dock size. The new one has a single idea: a ball in flight, with one trail for each sport.

- Five solid glass shapes in two groups, and nothing smaller than the seam, which is a real gap between two pieces. Apple's renderer adds the light, the shadow, and the dark, clear and tinted versions.
- Deep violet behind it, then amber, coral and violet. The ball is white so that it is not taken for a cricket ball.
- Also drawn, with the same tool: an S seam (a pill), a deck of cards (a camera), two overlapping cards (playing cards), a stadium (an eye) and two score tiles (a book). Trails that fade out, two seams (a baseball) and a red ball (cricket only) were tried on the chosen one.
- The menu bar shows the same shape in one colour. The old icon is `Design/Concepts/7-three-sports.svg`.
- `release.sh` now deletes its copy of the app after packing it, because Spotlight listed it as a second ScoreDeck.

**2.1.3, the icon again.** The ball in flight still said one sport. **Asked for:** something like a scoreboard, which feels like a multi-sport app.

- A white scoreboard reading 2:1, with a cricket ball, a football and a racing tyre standing behind it. The board says what the app does, and the row says for how many sports.
- The score is the largest thing in it, so it can still be read at 16 pixels, where the three sports become a row of colour.
- The numerals are drawn for this icon, not taken from a font, so there is no font licence to follow.
- Also drawn: a deck of score cards and three score strips (colour alone does not say which sports), flip cards (a date or a clock), and a stadium board on posts and a dark board (lost against a dark Dock).
- The menu bar shows the same scoreboard in one colour. The last icon is `Design/Concepts/8-ball-in-flight.svg`.

**2.1.4, widgets that stay live.** A widget showed a match six hours old while the menu bar had it live.

- **Cause.** macOS keeps the widget's helper program running when the app is updated, then refuses what the old one draws: "Bundle version did not match". Every redraw failed after an update until the helper happened to stop. The scores themselves were right.
- **Fix.** After an update the app ends the old helper, and macOS starts the new one. `build-app.sh` does the same.
- **Pace.** While a score is live the widgets are redrawn once a minute, not every ten. Goals, wickets, half-time, starts, finishes and changes in an F1 top three go at once. At half-time the app still saves the time of the last check, so LIVE stays.
- **Formula 1** shows the top three and the lap, not only that it is under way.
- **ESPN first.** With ESPN on, PitchAPI is asked only about a match that ESPN could not supply. Fixtures and tables still come from the other free services.
- **Checked** on a real desktop on 18 December 2026, through the second half of a cup match: a redraw every minute, one at once for full time, then none once nothing was live. macOS accepted every one, also with another app in front.

**2.2.0, macOS 15 Sequoia.** Only one thing needed macOS 26: the glass behind the moment banners. On Sequoia they use the frosted material instead. The icon is now compiled for macOS 15. It already held ready-made pictures beside the layered icon, and `AppIcon.icns` covers Sequoia as well. Built and tested on macOS 26 only: it has not yet been tried on a Sequoia Mac.

**The README.** It was plain and its pictures were from 2.0. It now has a banner, icons in the style of the app icon, a film for each sport and one of the welcome, and every page by day and by night. Details are folded, so the first screen says what the app is and how to get it. `--render-readme` also draws the films for each sport. Club badges in the pictures stay drawn shields.

# Version 2.3 (19 December 2026): basketball

**Asked for:** more sports, quick, live and free. Basketball is the first, then the NFL and MLB.

- **One kind of game.** `Game` holds a fixture, a live score or a result from either source. Its id is the US date and the two teams, so ESPN and BALLDONTLIE mean the same game. The NFL and MLB can use it too.
- **Live scores.** ESPN pushes two documents: one with every score in the league, and one for each followed game with its score, quarters, box score and plays. The second is often ahead, so the score is read from both, and the league's cannot undo it.
- **Without ESPN.** BALLDONTLIE's free plan has games only, at 5 requests a minute. Scores are read once a minute, and the table is worked out from the season's results.
- **The lead.** A bar chart shows who was ahead and by how much through the game, with one colour above the line and one below.
- **At the notch:** tip-off, quarters, half-time, overtime, 40, 50 or 60 points, the result, lead changes in the last five minutes, and a close last minute. Baskets are left out, because there are about 80 in a game.
- **Widgets.** A basket waits for the redraw each minute. A start, the end of a quarter and a result go at once.
- **Names.** Nicknames, such as Lakers, are used where room is short.
- With four sports, the picker's tabs have the symbol above the name.

**How it was checked.** 199 tests with real answers from both sources. Every page, widget and notch drawing was looked at by day or by night. No NBA game was on, so a scratch copy followed a live college game, which comes through the same ESPN feed: its scores arrived by push about every 10 seconds, and the end of a quarter reached the notch code. That game also showed that pushed plays are only keys, with the plays stored apart, which the finished games used for testing could not show. BALLDONTLIE's reading follows its documentation and has not been tried with a real key.

## Also in 2.3: photos, managers, a livelier Formula 1 page and umpire

**Asked for:** an umpire who moves like the referees, a more fun Formula 1 page, and photos, shirt numbers and managers in football line-ups, with missing photos found on the internet.

- **Where photos come from.** ESPN has a photo for few footballers. For the rest ScoreDeck asks Wikidata by ESPN's player number, then by birthday and surname, and takes the free photo from Wikimedia Commons. The Mac finds the face and cuts the photo around it. A photo with no clear face is not used. Clicking a player names the photographer and the licence.
- **No photo:** a shirt in the club's colour with the number. TheSportsDB has more photos, but its terms do not allow most of them in a published app.
- **Managers.** ESPN's list of coaches is out of date, so they come from Wikidata, with dates: an old match shows who was in charge then. `scripts/managers.py` makes the list that matches clubs.
- **Asked rarely.** Only when a match is opened. Photos are kept for a month and managers for a day. No key is needed.
- **Formula 1.** The real outline of 40 circuits is built in. Five lights go out, six cars in the colours of the championship leaders race two laps, slower in corners, and then everything stops, so the page costs nothing while it is left open. A click starts it again. The last race has a podium, and the standings are cars on their way to the title. With Reduce Motion on, nothing moves.
- **The umpire** signals four and then six when a page opens, and again when the pointer is over them. Each signal has its own movement.

**2.3.1, tidying up.** The README, its pictures and the `.env.example` had fallen behind 2.3: the banner named three sports, and nothing showed the line-ups. The circuit is now drawn 40 times a second, not as often as the screen can, which looks the same and takes less work.

# Version 2.4 (22 December 2026): Formula 1 teams

**Asked for:** following one Formula 1 team. Until now it was all of Formula 1, with a favourite driver for the notch.

- **A team is a follow like any other.** It has its own switches for Overview, the notch and reminders, and sits under Formula 1 in the sidebar. It brings every session, because a team races in all of them. Following Formula 1 as well shows nothing twice.
- **Who drives for it.** The people in this year's last race, so a stand-in counts and someone who only drove in practice does not. Before a year's first race it is whoever was in the latest session.
- **One name for a team.** Jolpica says "RB F1 Team", OpenF1 "Racing Bulls". `F1Team` reads all of them. It also puts right a driver who raced for two teams in a year: the standings can list the wrong one last, and the last race knows.
- **At the notch,** both drivers' places are news, with the favourite driver's. When none of them reaches the podium, the result card says where they finished instead of who was second and third. Confetti is for a win.
- **The page** opens with the team's car driving in. A click sends it round again. With Reduce Motion on, it is parked.
- **News** is matched by the team's name and its drivers' surnames in the headline. Both publishers have one list for all of Formula 1.
- **Widgets:** a team's table is the constructors' championship. When all of Formula 1 comes first in your order, it is the drivers' with your team's marked.

**How it was checked.** 219 tests. Pages for four of the teams were drawn with real 2026 results, by day and night, wide and narrow. There is no race until March, so the places of two drivers at the notch have only been tried with made-up races.

# Version 2.4.1 (22 December 2026): the right animation for a wicket

**Reported:** a catch in a live match played the bowled animation.

- **Why.** A wicket whose method was not known was drawn as bowled. The app waited while the scorecard line was missing, but not while it was empty or still said "not out", and a wicket is shown once, so the full line changed nothing. The unfinished line itself was not recorded: the three catches watched afterwards all arrived complete. So the fix covers each way it could have been wrong.
- **Waiting.** A wicket is announced once its line says how. ESPN also sends a label ("c", "bowled", "lbw", "run out", "st", "hit wicket"). It agreed with the line for every wicket in seven matches, so while the two differ the line is not believed.
- **Putting right.** If the method changes after that, `Moment.corrects` swaps the one waiting or on screen. One that has closed does not open again.
- **No borrowed drawings.** Hit wicket has its own. Anything rarer, such as obstructing the field, gets an umpire's raised finger.

**How it was checked.** 222 tests. 84 real wickets were replayed with an unfinished line first: none was announced early and each got its own drawing. The swap was tried on an open card. Every other notch drawing was compared with its event. A penalty can still open as a plain goal if the score arrives before the word "penalty".

# Version 2.4.2 (22 December 2026): a menu bar panel that fits

**Reported:** a live match ended and the panel floated below the menu bar, with empty space above and below.

- **Cause.** The panel's window stayed 776 points tall around 527 points of content, which SwiftUI centres. Since 2.2.0 the package targets macOS 15, and `swift build` then marks the app as made with the macOS 15 SDK. macOS runs such an app the older way, where a `MenuBarExtra` window grows with its content but never shrinks. A small test app behaves the same: marked 15 it stays tall, marked 26 or 27 it shrinks.
- **Fix.** `WindowFit` lies behind the panel's content and sets the window's height to match, keeping the top edge still. It works with either mark, so it should also cover a real macOS 15 Mac, which was not tried.
- **How it was checked.** The real panel, in a separate copy with saved scores: a match ending while open, while closed, during its celebration, together with it, just before opening, and 12 quick changes in a row. Before the fix the window stayed tall every time. After it, the height matched every time, with both marks.

# Version 2.5 (23 December 2026): honours, countries and widget styles

**Asked for:** ICC rankings on a cricket country's page, stars and a tab for titles, national teams in football, and more widgets, with a choice of looks and of day or night. Stars only for the main trophy, and different ones for the two cricket World Cups.

- **Where titles come from.** No free service lists them, so `scripts/honours.py` reads the winners from Wikipedia into one text file. The app has a copy and looks for a newer one in this repository. A newer list is refused if it has lost a tenth of its lines, because a half-finished file would take titles away.
- **Stars.** Each is cut like metal, with a bright and a shaded side to every point. Deep gold for the ODI World Cup, and a smaller one in champagne gold for the T20 one. The T20 star was first a pink four-pointed spark, which looked out of place beside the gold. Eight designs were drawn at real size before choosing this one. Above five, one star and a number. Football clubs have none, because a star for a league would mean something else in each country.
- **Trophies** are drawn by us in nine shapes. They suggest the kind of cup and copy no real one.
- **Rankings.** The ICC's site turns programs away. Wikipedia's four pages come in one request, twice a day. Anyone can edit them, so a table with few teams or out of order is ignored and the last good one stays.
- **Football countries** are teams like any other, with ESPN's numbers. Its fixtures name the next round's teams "Round of 16 Winner", which are not matched to anyone. Without ESPN the page still has honours and the next tournament, whose dates are in `Tournaments.swift`.
- **Four styles, each a real thing.** Classic is a village scoreboard: green boards, cream letters, number plates on nails. Retro is a station's flip board: plum flaps on cream paper by day, cream flaps on walnut by night. Its night was first plum, which looked like Default's. Minimal has no badges, only a thin bar in the sport's colour. Default is the look there was, so nobody's widget changed.
- **No see-through style.** There was a Transparent one with a slider, and a card of our own on the desktop. macOS puts a layer of its own behind every widget, no public setting takes it away, and several tries still came out solid on a real desktop. Both were removed before 2.5 was released.
- **Only the app reads the keys.** Two test copies asked for the Mac's password on 23 December 2026. The Keychain gives the keys to the app signed with the certificate, and a test copy is not that app. Now anything but `app.scoredeck.mac` keeps its keys in memory.
- **Day or night.** With a fixed theme the colours are fixed too, and do not ask what the Mac is set to. A widget's background is drawn apart from its content, so asking there would sometimes give the wrong answer.
- **Clear and tinted widgets.** macOS then removes the background and all colour. Plates become pale tiles, and wins and losses filled or empty shapes, so nothing depends on colour.
- **Countdown** redraws once an hour, planned ahead, so it costs no refreshes.
- **Widgets still use no internet** and read only the app's saved scores.

**How it was checked.** 244 tests, with saved answers from ESPN and Wikipedia. Pages for nine teams in four sports, and every widget in all four styles, were drawn with real scores and looked at by day, by night and in one colour. My team and Scores were also seen in macOS's own widget previewer in the Default style, which showed that long names shrank when a widget was short of height, and that is fixed. The other three styles have only been seen in our drawings.

**Pictures.** Four of the README's new pictures were blank when they were first saved, most likely because the windows had not been painted yet. A picture of one colour is now refused, with a message.

# Version 2.6 (2 January 2027): updates
- **Our own small updater, not Sparkle.** Sparkle would be the first thing in the app written by others, and needs a feed and a signing key kept safe for years. GitHub already gives the version, the file and its checksum.
- **What is checked before anything is replaced.** The address is this repository's, over HTTPS. The size and SHA-256 match what GitHub says. The app inside has our identifier, the version the release claims, a higher one than now, a whole signature, and runs on this macOS. Anything else is thrown away.
- **What that does not cover.** The signature is anonymous, so it shows that the app is whole, not who made it. Someone who took over the GitHub account could publish a version. A signing key kept elsewhere would close that, and can be added later.
- **Automatic installing is off at first.** macOS asks about each saved key after an update, and that should not come as a surprise.
- **A quiet moment** is when no match is on and no window is open. ScoreDeck then comes back in the menu bar only. macOS brought the last window back anyway, until saved windows were ignored for that start.
- **The swap** is a rename on the same disk, and the old app stays if it fails. A short script waits for the old copy to close before opening the new one, because a second copy hands over to the first and quits.
- **A copy built on this Mac is left alone.** It is signed with a certificate, so its keys need no asking. The public one would bring the questions back.
- **Open at login.** macOS keeps the real setting. ScoreDeck also remembers the wish, and asks again once after an update if macOS lost it. If someone turned it off in System Settings, it stays off and Settings says why.

**How it was checked.** 254 tests. Copies with their own identifier, home folder and a pretend GitHub on this Mac were updated from 2.5.9 to 2.6.0, by button and by themselves. A package changed after signing, and a folder that could not be written to, left the old app as it was. **Not tried:** a copy that came through a browser and **Open Anyway**, because the first version that can update itself is this one.
