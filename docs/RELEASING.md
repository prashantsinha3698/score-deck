# Publishing a version

`scripts/release.sh` makes the files. You check them and upload them. Nothing is sent anywhere by the script.

## 1. Set the version
In `scripts/build-app.sh`, change `VERSION` (for example `2.1.0`) and raise `BUILD` by one. In `README.md`, update the version badge at the top, add a row to **What's new** for new features and to **Bug fixes** for anything put right, and move the "latest" badge.

Check these as well, because they are easy to forget:

- A new service: its key in `.env.example`, and a row in **Free keys**, **Data sources** and [NOTICE.md](../NOTICE.md).
- A new sport: the first line and banner of the README, and the description and topics of the GitHub repository.
- A changed page: its pictures in `docs/images`. `swift build`, then `.build/debug/ScoreDeck --render-readme folder`, draws most of them. `./scripts/widget-film.sh` draws the film of the widgets. Keep the screen unlocked, and **look at every picture before you commit it**: in 2.5 four came out blank. No club badges or player photos.
- The reasons, in [DESIGN.md](DESIGN.md).

Commit, with the message starting `v2.01.0:`.

## 2. Make the files
```bash
./scripts/release.sh
```

It runs the tests, builds a copy to share, and writes to `build/release`:

| File | For |
|---|---|
| `ScoreDeck-2.1.0.dmg` | Most people: open it, drag the app to Applications |
| `ScoreDeck-2.1.0.zip` | People who prefer a plain app |
| `ScoreDeck-2.1.0-checksums.txt` | Checking that a download is complete and unchanged |

The shared copy is signed anonymously. An Apple Development certificate only helps on your own Mac and shows your email address to everyone, so the script stops if it finds one, or your home folder or git email address, in the app. `build/ScoreDeck.app`, your own copy, is not touched.

## 3. Try it as a stranger would
Copy the `.dmg` to another Mac, or download it from a draft release so that macOS treats it as a download. Open it, use **Open Anyway**, follow a team, and add a widget.

## 4. Tag it
```bash
git tag -a v2.01.0 -m "ScoreDeck 2.1.0"
```

```bash
git push origin main v2.01.0
```

## 5. Publish it on GitHub
1. On the repository page, open **Releases**, then **Draft a new release**.
2. Choose the tag `v2.01.0` and use the title `ScoreDeck 2.1.0`.
3. Say what changed, under **New features** and **Bug fixes**, with a picture for each new feature. Link pictures by the tag, such as `https://raw.githubusercontent.com/prashantsinha3698/score-deck/v2.01.0/docs/images/tour.gif`, so that they stay the same later. Mention **Open Anyway** for new people.
4. Drag in the three files from `build/release`.
5. Choose **Publish release**. The README's download link always leads to the newest one.

**From 2.6, publishing also sends the version to people's Macs.** Within a day ScoreDeck offers it, and installs it by itself where that is turned on. So try the files first, and keep to these, or nobody is offered it:

- The tag is the version, such as `v2.01.0`, and it is not marked as a pre-release.
- The `.zip` keeps its name, `ScoreDeck-2.1.0.zip`. That is the file the app installs, after comparing it with the checksum GitHub works out.
- The version inside the app is the one in the tag.

To take a bad version back, delete the release or mark it as a pre-release. Then publish a fixed one with a **higher** number: the app never goes back to an older one.

### Trying an update without publishing one
In a debug build, `SCOREDECK_UPDATES=http://localhost:8765/` makes the app look at a folder served on this Mac. Put a `latest.json` there in the shape of GitHub's answer, and a `.zip`. Give the test copies their own bundle identifier, and sign them with `codesign --sign -`.

The files belong in Releases, not in the repository. `build/` is ignored by git.

## What people see
| | Now, free | With the Apple Developer Program, 99 USD a year |
|---|---|---|
| First open of each version | Blocked until **Open Anyway** | Opens normally |
| Saved keys after an update | macOS asks again, once for each key | Does not ask |

To move to the paid way later, sign with a Developer ID certificate and the hardened runtime, send the `.dmg` to Apple with `xcrun notarytool submit --wait`, then run `xcrun stapler staple` on it. The Mac App Store is not possible, because of how the widget reads the saved scores.

Releases are for Apple silicon. Intel Macs have not been tried.
