import AppKit
import Observation
import ScoreDeckCore
import WidgetKit

/// Owns the data, decides what to refresh and runs the requests.
@MainActor @Observable
final class Store {
    private(set) var data: AppData
    private(set) var keys: [Provider: String] = [:]
    /// False while the Keychain is still being read.
    private(set) var keysLoaded = true
    private(set) var problems: [Job.Lane: FetchError] = [:]
    /// Sources that have answered since the app opened.
    private(set) var answered: Set<Job.Lane> = []
    private(set) var isRefreshing = false
    /// Ticks every 15 seconds so countdowns and ages stay current.
    private(set) var now = Date.now

    /// True while ESPN's push connection is delivering.
    private(set) var isFollowing = false
    private(set) var moment: Moment?
    private(set) var cardProblems: [String: FetchError] = [:]
    /// The open match, if any. Shared so the menu bar can open one in the main window.
    var path: [MatchRoute] = []
    /// Off until someone turns it on: see ESPNSwitch.
    var usesESPN = UserDefaults.standard.bool(forKey: "usesESPN") {
        didSet {
            ESPNSwitch.shared.isOn = usesESPN
            if usesESPN { ImageStore.shared.tryAgain() }
            UserDefaults.standard.set(usesESPN, forKey: "usesESPN")
            data.usesESPN = usesESPN
            if !usesESPN { data.f1Live = nil; data.footballCards = data.footballCards?.filter { $0.value.value.state == .over } }
            if !usesESPN { data.forgetESPNGameScores(); data.forgetUnfollowed() }
            cardProblems = [:]
            retry = retry.filter { $0.key.lane != .espn }
            syncPush()
            save()
            Task { await refreshDue() }
        }
    }
    var showsNews = UserDefaults.standard.object(forKey: "showsNews") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(showsNews, forKey: "showsNews")
            if !showsNews { data.news = nil; problems[.news] = nil }
            save()
            Task { await refreshDue() }
        }
    }
    /// Headlines are fetched only while the main window is open.
    @ObservationIgnored var isWindowOpen = false { didSet { if isWindowOpen, !oldValue { Task { await refreshDue() } } } }
    var celebrates = UserDefaults.standard.object(forKey: "celebrates") as? Bool ?? true {
        didSet { UserDefaults.standard.set(celebrates, forKey: "celebrates") }
    }
    var showsNotch = UserDefaults.standard.object(forKey: "showsNotch") as? Bool ?? true {
        didSet { UserDefaults.standard.set(showsNotch, forKey: "showsNotch") }
    }
    /// The see-through card on the desktop.
    var card = CardChoice.saved { didSet { card.save(); desktopCard.update() } }
    @ObservationIgnored private(set) lazy var desktopCard = DesktopCard(self)
    /// What someone chose not to see at the notch, so anything added later starts switched on.
    var notchHidden = Set((UserDefaults.standard.stringArray(forKey: "notchHidden") ?? []).compactMap(NotchChoice.init)) {
        didSet { UserDefaults.standard.set(notchHidden.map(\.rawValue).sorted(), forKey: "notchHidden") }
    }
    @ObservationIgnored let notch = NotchStage()
    #if DEBUG
    @ObservationIgnored private var isPosing = false
    #else
    private let isPosing = false
    #endif
    /// Minutes before a match to say it is coming. Zero is off.
    var remindMinutes = UserDefaults.standard.object(forKey: "remindMinutes") as? Int ?? 15 {
        didSet { UserDefaults.standard.set(remindMinutes, forKey: "remindMinutes"); reminded = []; planNotifications() }
    }
    var countsDown = UserDefaults.standard.object(forKey: "countsDown") as? Bool ?? true {
        didSet { UserDefaults.standard.set(countsDown, forKey: "countsDown") }
    }
    /// What the user follows, most important first.
    var follows: [Follow] = [] {
        didSet {
            guard follows != oldValue else { return }
            UserDefaults.standard.set(try? JSONEncoder().encode(follows), forKey: "follows")
            data.follows = follows
            syncPush()
            save()
            Task { await refreshDue() }
        }
    }
    /// True until someone new has chosen what to follow.
    var isNew = false
    /// The step of the welcome on screen. Kept, so that quitting halfway carries on from there.
    var setup: SetupStep? {
        didSet { if let setup { UserDefaults.standard.set(setup.rawValue, forKey: "setupStep") } else { UserDefaults.standard.removeObject(forKey: "setupStep") } }
    }
    /// Where the tour of the window has got to, and the note on screen. A note opens only once its page is there:
    /// macOS closes one that appears while the page behind it is changing.
    private(set) var tour: TourStop?
    private(set) var tourNote: TourStop?
    func moveTour(to stop: TourStop?) {
        tour = stop; tourNote = nil
        guard let stop else { return }
        Task { try? await Task.sleep(for: .seconds(0.5)); if tour == stop, setup == nil { tourNote = stop } }
    }
    /// Waits for the window to open, or for the welcome to fold away, before pointing at anything.
    func startTour() {
        setup = nil; moveTour(to: nil)
        openMain()
        Task { try? await Task.sleep(for: .seconds(0.4)); if setup == nil { moveTour(to: .overview) } }
    }
    func welcomeAgain() { moveTour(to: nil); setup = .hello; openMain() }
    /// The surname of the driver whose places are news. Empty for none.
    var favouriteDriver = UserDefaults.standard.string(forKey: "favouriteDriver") ?? "" {
        didSet { UserDefaults.standard.set(favouriteDriver, forKey: "favouriteDriver") }
    }
    @ObservationIgnored private var f1Watch = F1Watch()
    @ObservationIgnored private var findingFaces: Set<String> = []
    /// Also remind with a macOS notification, which works when ScoreDeck is closed.
    var notifies = UserDefaults.standard.bool(forKey: "notifies") {
        didSet { UserDefaults.standard.set(notifies, forKey: "notifies"); planNotifications() }
    }
    /// Keep following matches after Quit.
    var staysOn = UserDefaults.standard.object(forKey: "staysOn") as? Bool ?? true {
        didSet { UserDefaults.standard.set(staysOn, forKey: "staysOn") }
    }
    let calendar = CalendarKeeper()
    /// Opens the main window. Set by the menu bar item, which is always there.
    @ObservationIgnored var openMain: () -> Void = {}
    @ObservationIgnored private var reminded: Set<String> = []
    @ObservationIgnored private var planned: [Fixture] = []
    @ObservationIgnored private var awake: (any NSObjectProtocol)?

    @ObservationIgnored private var follower: Task<Void, Never>?
    @ObservationIgnored private var followedRefs: [ESPNRef] = []
    @ObservationIgnored private var unsaved = false
    /// Matches read at least once since the app opened.
    @ObservationIgnored private var watched: Set<String> = []
    @ObservationIgnored private var retry: [Job: (failures: Int, next: Date)] = [:]
    @ObservationIgnored private var footballAsked: [Date] = []
    @ObservationIgnored private var ballDontLieAsked: [Date] = []
    /// Reading a whole season to work out a table takes minutes, so it happens beside everything else.
    @ObservationIgnored private var seasonReader: Task<Void, Never>?
    /// When the push connection last spoke for each league.
    @ObservationIgnored private var leaguesHeard: [String: Date] = [:]
    @ObservationIgnored private var gamesHeard: [String: Date] = [:]
    @ObservationIgnored private var lastManual = Date.distantPast
    @ObservationIgnored private let cache = DiskCache()
    @ObservationIgnored private var widgets = WidgetWatch()
    @ObservationIgnored private var savedAt = Date.distantPast
    @ObservationIgnored private let http = HTTPClient()
    @ObservationIgnored private let keysInMemoryOnly: Bool

    init() {
        // A second copy would spend the same daily cricket allowance twice, so hand over to the first one.
        if let id = Bundle.main.bundleIdentifier,
           let other = NSRunningApplication.runningApplications(withBundleIdentifier: id).first(where: { $0 != .current && !$0.isTerminated }) {
            other.activate()
            exit(0)
        }
        let saved = cache.read()
        var follows: [Follow] = [], data = saved ?? AppData()
        if let chosen = UserDefaults.standard.data(forKey: "follows").flatMap({ try? JSONDecoder().decode([Follow].self, from: $0) }) { follows = chosen }
        else if let saved, !saved.follows.isEmpty {
            // An update from before this could be chosen, so keep what was covered then.
            follows = saved.follows
            if UserDefaults.standard.object(forKey: "remindsF1") as? Bool == false, let index = follows.firstIndex(where: { $0.id == "f1" }) { follows[index].reminders = false }
            UserDefaults.standard.set(try? JSONEncoder().encode(follows), forKey: "follows")
        } else { isNew = true }
        data.follows = follows
        data.forgetUnfollowed()
        self.follows = follows
        self.data = data
        let arguments = CommandLine.arguments
        func file(after flag: String) -> [Provider: String]? {
            guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count,
                  let text = try? String(contentsOfFile: arguments[index + 1], encoding: .utf8) else { return nil }
            return EnvFile.parse(text)
        }
        // --env-file is for development: the keys stay in memory and the Keychain is not touched.
        // That also holds when the file cannot be read, so a test copy never asks for the saved keys.
        // Nor does any other copy, such as one fresh from `swift build`: macOS would ask for the Mac's password for each.
        if arguments.contains("--env-file") || Bundle.main.bundleIdentifier != "app.scoredeck.mac" {
            keys = file(after: "--env-file") ?? [:]
            keysInMemoryOnly = true
        } else {
            keysInMemoryOnly = false
            if let imported = file(after: "--import-env") { for (provider, key) in imported { Keychain.write(key, for: provider) } }
            keysLoaded = false
            // macOS may stop to ask permission here, so never do this on the main thread.
            Task.detached { [weak self] in
                let found = Provider.allCases.reduce(into: [Provider: String]()) { $0[$1] = Keychain.read($1) }
                await self?.finishLoading(found)
            }
        }
        setup = isNew ? .hello : UserDefaults.standard.string(forKey: "setupStep").flatMap(SetupStep.init)
        self.data.usesESPN = usesESPN
        ESPNSwitch.shared.isOn = usesESPN
        WidgetHelper.replaceAfterUpdate()
        Task { [weak self] in
            self?.save() // so the widgets know the ESPN setting even when nothing is due
            while !Task.isCancelled {
                guard let self else { return }
                self.now = .now
                await self.refreshDue()
                self.syncPush()
                if self.unsaved { self.unsaved = false; self.save() }
                try? await Task.sleep(for: .seconds(15))
            }
        }
        // Separate from the refresh above, which can wait on a slow network.
        Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                self.watchClock()
                try? await Task.sleep(for: .seconds(5), tolerance: .seconds(0.5))
            }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.forgetNetworkFailures(); self?.restartPush() }
        }
    }

    // MARK: Keys

    private func finishLoading(_ found: [Provider: String]) {
        keys.merge(found) { typed, _ in typed }
        keysLoaded = true
        Task { await refreshDue() }
    }

    /// Tries a key and saves it, unless it was refused or could replace a working key with an untested one.
    func tryKey(_ key: String, for provider: Provider) async -> (check: KeyCheck, isSaved: Bool) {
        let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        let check = await provider.check(key, http: http)
        guard check.isKept(replacing: keys[provider] != nil) else { return (check, false) }
        if case .working(let quota?) = check { data.quota = quota }
        let isSaved = setKey(key, for: provider)
        if isSaved, check.isWorking { problems[provider.lane] = nil; answered.insert(provider.lane) }
        return (check, isSaved)
    }
    @discardableResult
    func setKey(_ key: String?, for provider: Provider) -> Bool {
        let key = key?.trimmingCharacters(in: .whitespacesAndNewlines)
        if !keysInMemoryOnly, !Keychain.write(key, for: provider) { return false }
        keys[provider] = key?.isEmpty == false ? key : nil
        retry = retry.filter { $0.key.provider != provider }
        for lane in Job.Lane.allCases where problems[lane] == .unauthorized { problems[lane] = nil }
        Task { await refreshDue() }
        return true
    }
    /// Tests each key in the file, like one typed in. Empty when the file has none.
    func importKeys(from url: URL) async -> [(provider: Provider, check: KeyCheck, isSaved: Bool)] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        let found = EnvFile.parse(text)
        var results: [(provider: Provider, check: KeyCheck, isSaved: Bool)] = []
        for provider in Provider.allCases {
            guard let key = found[provider] else { continue }
            let result = await tryKey(key, for: provider)
            results.append((provider, result.check, result.isSaved))
        }
        return results
    }
    /// The keys that what is followed depends on. With ESPN on, PitchAPI and BALLDONTLIE are only reserves.
    var neededKeys: [Provider] { Provider.allCases.filter { data.needs($0) && !([.pitchAPI, .ballDontLie].contains($0) && usesESPN) } }

    // MARK: Refreshing

    private func forgetNetworkFailures() {
        retry = retry.filter { problems[$0.key.lane] != .offline && problems[$0.key.lane] != .timedOut }
    }

    /// Refreshes what matters now. Cricket is limited to the live match, because each request uses the daily allowance.
    func refreshManually() async {
        guard Date.now.timeIntervalSince(lastManual) > 20, !isRefreshing else { return }
        lastManual = .now
        forgetNetworkFailures()
        let clubs = data.following.map(\.entry).filter { $0.sport == .football && $0.kind == .team }
        var jobs = Set(clubs.flatMap { ($0.isFootballNation ? [] : [Job.clubMatches($0.id)]) + [usesESPN ? .espnCups($0.id) : .cups($0.id)] })
        if !data.footballCodes.isEmpty { jobs.insert(.leagueMatches) }
        if (data.quota?.remaining(.now) ?? 100) > RefreshRules.reserve {
            for match in data.cricket(.now) where match.inWindow(.now) && (!usesESPN || retry[.card(match.id)] != nil) && (data.cricketFetched(match).map { Date.now.timeIntervalSince($0) > 60 } ?? true) {
                jobs.insert(.cricketMatch(match.id))
            }
        }
        for league in data.gameLeagues { jobs.insert(usesESPN ? .gameMonth(league, String(ESPNProvider.day(.now).prefix(6))) : .keyedGames(league)) }
        if showsNews { jobs.formUnion(NewsFeed.wanted(data.following.map(\.entry), espn: usesESPN).filter { data.news?[$0.id].map { Date.now.timeIntervalSince($0.fetchedAt) > 300 } ?? true }.map(Job.news)) }
        await run(paced(Array(jobs.union(due(.now)))))
    }

    /// football-data.org allows 10 requests a minute and BALLDONTLIE five. The rest wait for a later round, so that nothing else has to.
    private func paced(_ jobs: [Job]) -> [Job] {
        footballAsked.removeAll { $0.timeIntervalSinceNow < -60 }
        ballDontLieAsked.removeAll { $0.timeIntervalSinceNow < -60 }
        var left = 9 - footballAsked.count, games = BallDontLieProvider.pace - ballDontLieAsked.count
        return jobs.filter { job in
            switch job {
            case .keyedTable: return false
            // Four weeks of games are two or three pages.
            case .keyedGames: games -= 3; return games >= 0
            case .keyedDay: games -= 1; return games >= 0
            default:
                guard job.lane == .footballData else { return true }
                left -= 1
                return left >= 0
            }
        }
    }
    /// Counts a request to BALLDONTLIE, once fewer than `room` were made in the last minute.
    private func askBallDontLie(room: Int) async throws {
        while ballDontLieAsked.count(where: { $0.timeIntervalSinceNow > -60 }) >= room { try await Task.sleep(for: .seconds(3)) }
        ballDontLieAsked.append(.now)
    }
    private func readSeason(_ jobs: [Job]) {
        guard seasonReader == nil, let job = jobs.first(where: { if case .keyedTable = $0 { true } else { false } }) else { return }
        seasonReader = Task { await attempt(job); unsaved = true; seasonReader = nil }
    }

    private func due(_ moment: Date) -> [Job] {
        let failing = retry.keys.compactMap { job -> String? in
            switch job { case .card(let id): id; case .gameMonth(let league, _), .gameDay(let league, _): league; default: nil }
        }
        return RefreshRules.due(data, now: moment, espn: usesESPN, news: showsNews && isWindowOpen, failing: Set(failing))
    }

    private func refreshDue() async {
        guard !isRefreshing, !isPosing else { return }
        // Finding a series reveals matches to fetch, so go round again until nothing new is due.
        for _ in 0..<4 {
            let moment = Date.now
            let ready = due(moment).filter { (retry[$0]?.next ?? .distantPast) <= moment && ($0.provider.map { keys[$0] != nil } ?? true) }
            readSeason(ready)
            let jobs = paced(ready)
            if jobs.isEmpty { return }
            await run(jobs)
        }
    }

    private func run(_ jobs: [Job]) async {
        isRefreshing = true
        defer { isRefreshing = false; now = .now }
        await withTaskGroup(of: Void.self) { group in
            for lane in Job.Lane.allCases {
                let queue = jobs.filter { $0.lane == lane }
                if queue.isEmpty { continue }
                group.addTask { for job in queue { await self.attempt(job) } }
            }
        }
        save()
    }
    /// The widgets read the saved file, so they are redrawn only after it is written.
    private func save() {
        cache.save(data)
        savedAt = .now
        if widgets.needsRedraw(data, now: .now) { WidgetCenter.shared.reloadAllTimelines() }
    }

    private func attempt(_ job: Job) async {
        guard !isPosing else { return }
        if let provider = job.provider, keys[provider] == nil { return }
        if job.lane == .footballData { footballAsked.append(.now) }
        do {
            try await perform(job)
            retry[job] = nil
            problems[job.lane] = nil
            answered.insert(job.lane)
        } catch {
            let error = error as? FetchError ?? .badData
            let failures = (retry[job]?.failures ?? 0) + 1
            retry[job] = (failures, Date.now.addingTimeInterval(RefreshRules.backoff(failures: failures, error: error, jitter: .random(in: 0...1))))
            problems[job.lane] = error
        }
    }

    // MARK: Scorecards

    /// Keeps one push connection open for the matches being followed.
    private func syncPush() {
        guard !isPosing else { return }
        let refs = usesESPN ? RefreshRules.followed(data, now: .now).prefix(RefreshRules.closely).compactMap { data.espnRefs?[$0] }.sorted { $0.event < $1.event } + RefreshRules.gameLeagues(data, now: .now).compactMap(ESPNRef.all) : []
        guard refs != followedRefs else { return }
        followedRefs = refs
        restartPush()
    }
    private func restartPush() {
        follower?.cancel()
        isFollowing = false
        guard !followedRefs.isEmpty else { follower = nil; return }
        let refs = followedRefs, push = ESPNPush(http: http)
        follower = Task { [weak self] in
            var wait = 5.0
            while !Task.isCancelled {
                let began = Date.now
                for await update in push.updates(refs) { self?.receive(update) }
                if Task.isCancelled { return }
                self?.isFollowing = false
                wait = Date.now.timeIntervalSince(began) > 120 ? 5 : min(300, wait * 2)
                try? await Task.sleep(for: .seconds(wait))
            }
        }
    }
    private func receive(_ update: ESPNUpdate) {
        func match(_ event: String) -> String? { data.espnRefs?.first { $0.value.event == event }?.key }
        isFollowing = true
        switch update {
        case .cricket(let event, let card): if let id = match(event) { keep(card, for: id) }
        case .football(let event, let card): if let id = match(event) { keep(card, for: id) }
        case .game(let event, let card, let game):
            if let game { gamesHeard[game.id] = .now; keep([game], isPush: true) }
            if let id = match(event) { keep(card, for: id) }
        case .games(let league, let games):
            // A game's own document is often ahead of the league's, which must not undo it.
            keep(games.filter { game in
                guard let heard = gamesHeard[game.id], Date.now.timeIntervalSince(heard) < 60, let known = data.game(game.id)?.value else { return true }
                return !game.isBehind(known)
            }, isPush: true)
            leaguesHeard[league] = .now
        case .alive(let ref):
            if ref.event.isEmpty {
                let league = "\(ref.sport.rawValue)/\(ref.league)"
                data.confirmGames(league, at: .now); leaguesHeard[league] = .now
            } else if let id = match(ref.event) {
                data.cricketCards?[id]?.fetchedAt = .now
                data.footballCards?[id]?.fetchedAt = .now
                data.gameCards?[id]?.fetchedAt = .now
            } else { return }
            // Nothing changed, as at half-time, but the widgets must still know that the score is fresh.
            if savedAt.timeIntervalSinceNow < -45 { unsaved = true }
        }
    }
    /// Only celebrate what happened while watching, not what was missed while the app was closed, asleep or cut off.
    /// Without the push connection a match is read about every 30 seconds, so allow a little more than two readings.
    private func isWatching(_ id: String, since last: Date) -> Bool {
        !watched.insert(id).inserted && Date.now.timeIntervalSince(last) < 75
    }
    private func keep(_ card: CricketCard, for id: String) {
        if let old = data.cricketCards?[id], isWatching(id, since: old.fetchedAt), old.value != card { celebrate(Moment.all(old.value, card, match: id, mine: Mine(follows)), in: id) }
        data.cricketCards = trimmed(data.cricketCards, adding: card, id)
        unsaved = true
    }
    private func keep(_ card: FootballCard, for id: String) {
        if let old = data.footballCards?[id], isWatching(id, since: old.fetchedAt), old.value != card { celebrate(Moment.all(old.value, card, match: id, mine: Mine(follows)), in: id) }
        data.footballCards = trimmed(data.footballCards, adding: card, id)
        unsaved = true
    }
    private func keep(_ card: GameCard, for id: String) {
        if let game = data.game(id)?.value, let old = data.gameCards?[id], isWatching("card-" + id, since: old.fetchedAt), old.value != card { celebrate(Moment.all(old.value, card, in: game, mine: Mine(follows)), in: id) }
        data.gameCards = trimmed(data.gameCards, adding: card, id)
        unsaved = true
    }
    /// Scores come for a whole league at a time, so each game is compared with its own last reading.
    private func keep(_ games: [Game], isPush: Bool, covering month: String? = nil) {
        for (old, new) in data.keep(games, isPush: isPush, at: .now, covering: month) where watched.contains(new.id) {
            let last = max(old.fetchedAt, leaguesHeard[new.league] ?? .distantPast)
            // The keyed source is read once a minute.
            if Date.now.timeIntervalSince(last) < (new.source == .espn ? 75 : 150) { celebrate(Moment.all(old.value, new, mine: Mine(follows)), in: new.id) }
        }
        watched.formUnion(games.map(\.id))
        unsaved = true
    }
    private func trimmed<T>(_ cards: [String: Cached<T>]?, adding card: T, _ id: String) -> [String: Cached<T>] {
        var cards = cards ?? [:]
        cards[id] = Cached(card, at: .now)
        while cards.count > 30, let oldest = cards.min(by: { $0.value.fetchedAt < $1.value.fetchedAt }) { cards[oldest.key] = nil }
        return cards
    }

    // MARK: Before a match

    private func watchClock() {
        let board = Board(data, now: .now), fixtures = board.events
        // macOS slows down apps that have no window. Not while a match is on or about to start.
        let matters = !followedRefs.isEmpty || (usesESPN && RefreshRules.f1On(data, now: .now) != nil) || fixtures.contains { $0.start.timeIntervalSinceNow < TimeInterval(max(30, remindMinutes + 10) * 60) }
        if matters, awake == nil { awake = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Following a match") }
        else if !matters, let held = awake { ProcessInfo.processInfo.endActivity(held); awake = nil }

        if fixtures != planned { planned = fixtures; planNotifications() }
        guard showsNotch else { return }
        if remindMinutes > 0 { notch.play(board.reminders(lead: TimeInterval(remindMinutes * 60)).filter { reminded.insert($0.key).inserted }) }
        guard countsDown else { return }
        for moment in board.countdowns(soon: 16) where reminded.insert(moment.key).inserted {
            guard let until = moment.until else { continue }
            Task {
                try? await Task.sleep(for: .seconds(until.timeIntervalSinceNow - 10.4), tolerance: .zero)
                // The feed may have said meanwhile that the start is delayed.
                if Board(data, now: .now).countdowns(soon: 16).contains(where: { $0.key == moment.key }) { notch.play([moment]) }
            }
        }
    }
    private func planNotifications() {
        let fixtures = notifies && remindMinutes > 0 ? Array(planned.prefix(30)) : [], minutes = remindMinutes
        Task { await Reminders.plan(fixtures, minutes: minutes) }
    }
    func addToCalendar(_ fixtures: [Fixture]) async { await calendar.add(fixtures, remindMinutes: remindMinutes) }
    var fixtures: [Fixture] { Board(data, now: now).fixtures }

    private func showAtNotch(_ all: [Moment]) {
        if showsNotch { notch.play(all.filter { NotchChoice($0.kind).map { !notchHidden.contains($0) } ?? true }) }
    }
    private func celebrate(_ all: [Moment], in match: String) {
        if all.isEmpty { return }
        let covering = data.covering(match: match, .now).map(\.follow)
        if covering.contains(where: \.notch) { showAtNotch(all) }
        guard celebrates, covering.contains(where: \.overview), let new = Moment.main(all.filter { !$0.corrects || $0.key == moment?.key }) else { return }
        moment = new
        Task {
            try? await Task.sleep(for: .seconds(5))
            if moment?.id == new.id { moment = nil }
        }
    }
    #if DEBUG
    /// `--demo-moments` shows each celebration in turn on the first live match.
    func demoMoments() {
        Task {
            try? await Task.sleep(for: .seconds(12))
            for (kind, title) in [(Moment.Kind.six, "Six!"), (.wicket, "Wicket!"), (.hundred, "100 up!"), (.win, "India win!"), (.six, "Six!"), (.wicket, "Wicket!"), (.hundred, "100 up!")] {
                if let match = cricketOn.first { celebrate([Moment(match: match.id, kind: kind, title: title, detail: "Demo")], in: match.id) }
                try? await Task.sleep(for: .seconds(7))
            }
        }
    }
    /// For the README's pictures: keeps what is saved, fetches nothing, and shows one match as being played.
    func pose(live file: String?) {
        isPosing = true
        follower?.cancel()
        isNew = false; setup = nil
        keys = Dictionary(uniqueKeysWithValues: Provider.allCases.map { ($0, "none") })
        let headlines: [(String, String, Story.Kind, Sport)] = [
            ("India name an unchanged side for the deciding one-day match", "cricket/india", .news, .cricket), ("Real Madrid agree a new deal with their young goalkeeper", "football/86", .transfer, .football),
            ("Five things to watch when the Premier League returns", "football/PL", .news, .football), ("Could a winger be on the move in January?", "football/86", .rumour, .football),
            ("Teams set a date for the first day of testing", "f1", .news, .formula1), ("India Women win the opening match by 80 runs", "cricket/india-women", .news, .cricket),
            ("The Lakers settle on a starting five", "basketball/nba/los-angeles-lakers", .news, .basketball),
            ("Every side's plans for the IPL auction", "cricket/ipl", .transfer, .cricket), ("The quiet rise of the attacking full-back", "football/PL", .news, .football),
        ]
        data.news = ["The Guardian/sample": Cached(headlines.enumerated().map { index, line in
            Story(title: line.0, link: URL(string: "https://www.theguardian.com/\(index)")!, published: .now.addingTimeInterval(Double(-index * 2600 - 900)), source: .guardian, sport: line.3, kind: line.2, about: [line.1])
        }, at: .now)]
        guard let file, let json = try? Data(contentsOf: URL(filePath: file)), let card = try? ESPNProvider.cricket(JSON(json)),
              var match = data.cricket(.now).first(where: { $0.name.contains("2nd ODI, Sri Lanka tour of India") }) else { return }
        match.start = .now.addingTimeInterval(-3.2 * 3600); match.ended = false; match.started = true; match.status = ""
        data.seriesMatches = data.seriesMatches.mapValues { listing in Cached(listing.value.map { $0.id == match.id ? match : $0 }, at: listing.fetchedAt) }
        data.matchDetails[match.id] = nil
        data.cricketCards?[match.id] = Cached(card, at: .now)
    }
    #endif
    /// Fetches the scorecard for an opened match unless a good one is already here.
    func openCard(_ id: String) async {
        guard usesESPN, data.cricketCards?[id]?.value.state != .over, data.footballCards?[id]?.value.state != .over, data.gameCards?[id]?.value.state != .over else { return }
        let fetched = data.cricketCards?[id]?.fetchedAt ?? data.footballCards?[id]?.fetchedAt ?? data.gameCards?[id]?.fetchedAt ?? .distantPast
        guard Date.now.timeIntervalSince(fetched) > 30 else { return }
        await attempt(.card(id))
    }
    private func loadCard(_ id: String) async throws {
        let espn = ESPNProvider(http: http)
        do {
            if let match = data.cricket(.now).first(where: { $0.id == id }) {
                let ref = if let known = data.espnRefs?[id] { known } else { try await espn.find(match) }
                data.espnRefs = (data.espnRefs ?? [:]).merging([id: ref]) { $1 }
                keep(try ESPNProvider.cricket(await espn.summary(ref)), for: id)
            } else if let match = data.footballMatch(id) {
                // Cup ties come from ESPN, so their number is already known.
                let ref = if let known = data.espnRefs?[id] { known } else if match.source == .espn { ESPNRef(sport: .soccer, league: "all", event: String(id.dropFirst(5))) } else { try await espn.find(match) }
                data.espnRefs = (data.espnRefs ?? [:]).merging([id: ref]) { $1 }
                keep(try ESPNProvider.football(await espn.summary(ref)), for: id)
            } else if let game = data.game(id)?.value {
                // A game first read from the keyed source gets its number when ESPN's list arrives.
                guard let event = game.event, let part = ESPNRef.all(game.league) else { throw FetchError.notFound }
                let ref = ESPNRef(sport: part.sport, league: part.league, event: event)
                data.espnRefs = (data.espnRefs ?? [:]).merging([id: ref]) { $1 }
                let summary = try await espn.summary(ref)
                if let fresh = ESPNProvider.cardGame(summary, league: game.league) { keep([fresh], isPush: false) }
                keep(try ESPNProvider.gameCard(summary), for: id)
            } else { throw FetchError.notFound }
            cardProblems[id] = nil
            syncPush()
        } catch {
            cardProblems[id] = error as? FetchError ?? .badData
            throw error
        }
    }
    func face(_ key: String) -> Face? { data.faces?[key]?.value }
    func manager(_ club: String, on date: Date) -> Manager? { data.managers?[club].flatMap { Manager.inCharge($0.value, on: date) } }
    /// Looks up photos and managers for a match that someone has opened. They are kept for a month, and a photo nobody has shared yet is looked for again after a week.
    func findFaces(_ id: String) async {
        guard findingFaces.insert(id).inserted else { return }
        defer { findingFaces.remove(id) }
        let provider = FaceProvider(http: http)
        func due(_ sport: String, _ ids: [String]) -> [String] {
            ids.filter { id in data.faces?["\(sport)/\(id)"].map { $0.age(.now) > ($0.value.photo == nil ? 7 : 30) * 86400 } ?? true }
        }
        func keep(_ sport: String, _ found: [String: Face]) {
            let fresh = Dictionary(uniqueKeysWithValues: found.map { ("\(sport)/\($0.key)", Cached($0.value, at: .now)) })
            data.faces = (data.faces ?? [:]).filter { $0.value.age(.now) < 60 * 86400 }.merging(fresh) { $1 }
            unsaved = true
        }
        if let card = data.cricketCards?[id]?.value {
            let ids = due("cricket", card.squad.filter { $0.photo == nil }.map(\.id))
            guard !ids.isEmpty, let found = try? await provider.faces(ids, in: .cricket) else { return }
            keep("cricket", found.merging(ids.filter { found[$0] == nil }.map { ($0, Face()) }) { $1 })
        } else if let card = data.footballCards?[id]?.value {
            let clubs = [card.home.id, card.away.id].filter { data.managers?[$0].map { $0.age(.now) > 86400 } ?? true }
            if !clubs.isEmpty, let found = try? await provider.managers(clubs) {
                data.managers = (data.managers ?? [:]).merging(clubs.map { ($0, Cached(found[$0] ?? [], at: .now)) }) { $1 }
                unsaved = true
            }
            let players = card.home.players + card.away.players, ids = due("football", players.filter { $0.photo == nil }.map(\.id))
            guard !ids.isEmpty, let found = try? await provider.faces(ids, in: .football) else { return }
            keep("football", found)
            // Wikidata does not have every player's ESPN number, but it has their birthday, and so does ESPN.
            let rest = players.filter { ids.contains($0.id) && found[$0.id] == nil }
            guard !rest.isEmpty, let ref = data.espnRefs?[id] else { return }
            var born: [String: String] = [:]
            for side in [card.home, card.away] where rest.contains(where: side.players.contains) {
                guard let days = try? await ESPNProvider(http: http).birthdays(team: side.id, in: ref) else { return }
                born.merge(days) { $1 }
            }
            if let found = try? await provider.footballers(rest.map { .init(id: $0.id, name: $0.name, born: born[$0.id] ?? "") }) { keep("football", found) }
        }
    }
    /// Career figures use CricketData's daily allowance, so they load only when asked for and are kept.
    func loadCareer(_ player: CricketCard.Player) async throws {
        guard keys[.cricketData] != nil else { throw FetchError.missingKey }
        guard (data.quota?.remaining(.now) ?? 100) > RefreshRules.reserve else { throw FetchError.rateLimited(retryAfter: nil) }
        let birthday = usesESPN ? try? await ESPNProvider(http: http).birthday(cricketer: player.id) : nil
        let career = try await CricketProvider(http: http, key: keys[.cricketData] ?? "")
            .career(name: player.name, birthday: birthday, country: player.team.replacing(" Women", with: "")) { used, limit in
                await MainActor.run { self.data.quota = CricketQuota(used: used, limit: limit, at: .now) }
            }
        data.careers = (data.careers ?? [:]).merging([player.id: Cached(career, at: .now)]) { $1 }
        unsaved = true
    }
    func season(_ player: FootballCard.Player) async throws -> FootballSeason { try await ESPNProvider(http: http).season(player: player.id) }

    private func spend<T>(_ reply: CricketProvider.Reply<T>) -> T {
        if let used = reply.used, let limit = reply.limit { data.quota = CricketQuota(used: used, limit: limit, at: .now) }
        return reply.value
    }

    private func perform(_ job: Job) async throws {
        let cricket = CricketProvider(http: http, key: keys[.cricketData] ?? "")
        let football = FootballDataProvider(http: http, key: keys[.footballData] ?? "")
        let pitch = PitchProvider(http: http, key: keys[.pitchAPI] ?? "")
        let espn = ESPNProvider(http: http), ballDontLie = BallDontLieProvider(http: http, key: keys[.ballDontLie] ?? "")
        /// New York's date, the way BALLDONTLIE writes it.
        func date(_ days: Double) -> String { Self.dashed(ESPNProvider.day(.now.addingTimeInterval(days * 86400))) }
        switch job {
        case .card(let id): try await loadCard(id)
        case .gameMonth(let league, let month):
            keep(try await espn.games(league, dates: month), isPush: false, covering: month)
            data.gameLists = (data.gameLists ?? [:]).merging(["\(league)/\(month)": .now]) { $1 }
        case .gameDay(let league, let day): keep(try await espn.games(league, dates: day), isPush: false)
        case .gameTable(let league): data.gameTables = (data.gameTables ?? [:]).merging([league: Cached(try await espn.gameTable(league), at: .now)]) { $1 }
        case .keyedGames(let league):
            try await askBallDontLie(room: BallDontLieProvider.pace)
            keep(try await ballDontLie.games(from: date(-7), to: date(21)) { try await self.askBallDontLie(room: BallDontLieProvider.pace) }, isPush: false)
            data.gameLists = (data.gameLists ?? [:]).merging(["\(league)/keyed": .now]) { $1 }
        case .keyedDay(_, let day):
            try await askBallDontLie(room: BallDontLieProvider.pace)
            keep(try await ballDontLie.games(from: Self.dashed(day), to: Self.dashed(day)), isPush: false)
        case .keyedTable(let league):
            // One request a minute is left free for the scores.
            try await askBallDontLie(room: BallDontLieProvider.pace - 1)
            let season = try await ballDontLie.games(from: "\(Game.season(.now))-10-01", to: date(0)) { try await self.askBallDontLie(room: BallDontLieProvider.pace - 1) }
            data.gameTables = (data.gameTables ?? [:]).merging([league: Cached(GameRow.table(from: season, league: league), at: .now)]) { $1 }
        case .f1Live:
            guard let session = RefreshRules.f1On(data, now: .now) else { return }
            let card = try await ESPNProvider(http: http).formulaOne(session)
            data.f1Live = Cached(card, at: .now)
            let length = data.f1Laps?.value[session.meetingName]
            let news = f1Watch.read(card, at: .now, drivers: data.driversAtNotch(favourite: favouriteDriver, .now), laps: length)
            if f1AtNotch { showAtNotch(news) }
        case .news(let feed):
            let stories = try await NewsProvider(http: http).stories(feed)
            // Either switch may have been turned off meanwhile.
            guard showsNews, usesESPN || feed.source == .guardian else { return }
            data.news = (data.news ?? [:]).merging([feed.id: Cached(stories, at: .now)]) { $1 }
        case .f1Laps: data.f1Laps = Cached(try await JolpicaProvider(http: http).laps(year: Calendar.utc.component(.year, from: .now)), at: .now)
        case .f1Drivers: data.f1Drivers = Cached(try await OpenF1Provider(http: http).drivers(), at: .now)
        case .cricketSeries(let search): data.cricketSearches[search] = Cached(spend(try await cricket.series(search: search)), at: .now)
        case .cricketTournaments:
            var found: [CricketSeries] = []
            for name in ["World Cup", "Asia Cup", "Champions Trophy"] { found += spend(try await cricket.series(search: name)) }
            data.tournaments = Cached(found, at: .now)
        case .seriesMatches(let id): data.seriesMatches[id] = Cached(spend(try await cricket.matches(series: id)), at: .now)
        case .cricketMatch(let id): data.matchDetails[id] = Cached(spend(try await cricket.match(id)), at: .now)
        case .cricketTable(let id):
            guard let league = Catalogue.entry(id), let season = data.season(league, .now) else { return }
            keep(spend(try await cricket.table(series: season.id)), for: id, season, isFromESPN: false)
        case .leagueTable(let id):
            guard let league = Catalogue.entry(id), let season = data.season(league, .now) else { return }
            keep(try await ESPNProvider(http: http).table(league), for: id, season, isFromESPN: true)
        case .clubMatches(let id):
            guard let club = Catalogue.entry(id)?.clubNumber else { return }
            data.clubMatches[id] = Cached(try await football.matches(club: club), at: .now)
        case .footballTable(let code): data.footballTables[code] = Cached(try await football.table(code), at: .now)
        case .leagueMatches:
            let codes = data.footballCodes
            // Ten days is the most it allows, and the last one is left out.
            data.leagueMatches = Cached(try await football.matches(codes, from: .now.addingTimeInterval(-2 * 86400), to: .now.addingTimeInterval(8 * 86400)), at: .now)
            data.leagueCodes = codes
        case .espnCups(let id):
            guard let club = Catalogue.entry(id) else { return }
            data.cupMatches[id] = Cached(try await ESPNProvider(http: http).cups(club), at: .now)
        case .groupTable(let cup): data.groupTables = (data.groupTables ?? [:]).merging([cup: Cached(try await espn.groups(cup), at: .now)]) { $1 }
        case .rankings: data.keep(try await RankingsProvider(http: http).tables(), at: .now)
        case .honours:
            // Without it the built-in list serves, so a failure is not worth a second try before next week.
            let text = try? await http.get(Honours.address, headers: [:])
            data.honoursText = Cached(text.flatMap { String(data: $0, encoding: .utf8) } ?? data.honoursText?.value ?? "", at: .now)
        case .cups(let id):
            guard let club = Catalogue.entry(id) else { return }
            // The free feed returns one past and one future match, so keep earlier results we have already seen.
            let fresh = try await SportsDBProvider(http: http).cups(club)
            let ids = Set(fresh.map(\.id))
            let kept = (data.cupMatches[id]?.value ?? []).filter { $0.source == .sportsDB && !ids.contains($0.id) && $0.kickoff > .now.addingTimeInterval(-120 * 86400) && $0.kickoff < .now }
            data.cupMatches[id] = Cached((kept + fresh).sorted { $0.kickoff < $1.kickoff }, at: .now)
        case .pitchRefs:
            let codes = data.footballCodes
            data.pitchRefs = Cached(try await pitch.refs(codes), at: .now)
            data.pitchCodes = codes
        case .pitchLive(let id):
            guard let match = data.footballMatch(id), let ref = data.pitchRef(for: match) else { return }
            data.pitchLive = trimmed(data.pitchLive, adding: try await pitch.live(ref.id), id)
        case .f1Sessions:
            let year = Calendar.utc.component(.year, from: .now)
            data.f1Sessions = Cached(try await OpenF1Provider(http: http).sessions(years: [year, year + 1]), at: .now)
        case .f1Season:
            let season = try await JolpicaProvider(http: http).latestSeason(year: Calendar.utc.component(.year, from: .now))
            // News only on the day. After a longer break the standings speak for themselves.
            if let old = data.f1Season?.value.drivers, let race = data.f1Sessions?.value.last(where: { $0.isRace && $0.end < .now }), race.end.timeIntervalSinceNow > -86400, f1AtNotch, let moment = Moment.titleRace(old, season.drivers, match: race.match) { showAtNotch([moment]) }
            data.f1Season = Cached(season, at: .now)
        }
    }

    /// "20261218" as "2026-12-18"
    private static func dashed(_ day: String) -> String { "\(day.prefix(4))-\(day.dropFirst(4).prefix(2))-\(day.suffix(2))" }
    private var f1AtNotch: Bool { data.following.contains { $0.entry.sport == .formula1 && $0.follow.notch } }
    /// Keeps a season's last table when the source has taken it away.
    private func keep(_ rows: [CricketRow], for league: String, _ season: CricketSeries, isFromESPN: Bool) {
        if rows.isEmpty, let old = data.cricketTables[league]?.value, old.season == season.id { data.cricketTables[league] = Cached(old, at: .now); return }
        data.cricketTables[league] = Cached(CricketTable(season: season.id, name: season.name, end: season.end, rows: rows, isFromESPN: isFromESPN), at: .now)
    }

    func clearCache() {
        cache.clear()
        let quota = data.quota
        data = AppData()
        data.quota = quota
        data.usesESPN = usesESPN
        data.follows = follows
        ImageStore.shared.clear()
        path = []
        syncPush()
        Task { await refreshDue() }
    }
}
