import Foundation

extension Catalogue {
    /// Conference | short | ESPN | city | name | badge at TheSportsDB | other names
    private static let nbaList = """
    E|ATL|1|Atlanta|Hawks|7o1noy1778226315|
    E|BOS|2|Boston|Celtics|4j85bn1667936589|
    E|BKN|17|Brooklyn|Nets|hkafe61739948361|
    E|CHA|30|Charlotte|Hornets|xqtvvp1422380623|
    E|CHI|4|Chicago|Bulls|ehq8l31778197349|
    E|CLE|5|Cleveland|Cavaliers|pch9ct1778195828|Cavs
    E|DET|8|Detroit|Pistons|lg7qrc1621594751|
    E|IND|11|Indiana|Pacers|y3lutb1778226511|
    E|MIA|14|Miami|Heat|b9tye31778226616|
    E|MIL|15|Milwaukee|Bucks|olhug01621594702|
    E|NYK|18|New York|Knicks|4k8obt1778226764|
    E|ORL|19|Orlando|Magic|j0mpu81778198371|
    E|PHI|20|Philadelphia|76ers|j6rlbi1778226857|Sixers
    E|TOR|28|Toronto|Raptors|lct96a1778227205|
    E|WAS|27|Washington|Wizards|dxac7a1778227278|
    W|DAL|6|Dallas|Mavericks|s5dx7c1778197536|Mavs
    W|DEN|7|Denver|Nuggets|s8ch7m1778197814|
    W|GSW|9|Golden State|Warriors|xokycb1778197905|Dubs
    W|HOU|10|Houston|Rockets|azoktf1780729261|
    W|LAC|12|LA|Clippers|3gtb8s1719303125|Los Angeles Clippers
    W|LAL|13|Los Angeles|Lakers|d8uoxw1714254511|LA Lakers
    W|MEM|29|Memphis|Grizzlies|v44qp21778197640|
    W|MIN|16|Minnesota|Timberwolves|epenxg1781034811|Wolves
    W|NOP|3|New Orleans|Pelicans|xoxjsr1778226698|Pels
    W|OKC|25|Oklahoma City|Thunder|bkhj5p1778199006|
    W|PHX|21|Phoenix|Suns|xfyknc1778198971|
    W|POR|22|Portland|Trail Blazers|umehtv1778226952|Blazers
    W|SAC|23|Sacramento|Kings|k2buwo1778227426|
    W|SAS|24|San Antonio|Spurs|yc5qfx1781459158|
    W|UTA|26|Utah|Jazz|trct8w1778198868|
    """
    public static let nba = CatalogueEntry(id: "basketball/nba", sport: .basketball, kind: .league, name: "NBA", short: "NBA", about: "Basketball league, North America", aliases: ["National Basketball Association", "Basketball"])
    static let nbaTeams: [CatalogueEntry] = nbaList.split(separator: "\n").map { line in
        let part = line.split(separator: "|", omittingEmptySubsequences: false).map(String.init), name = "\(part[3]) \(part[4])"
        return CatalogueEntry(id: "\(nba.id)/\(plain(name).replacing(" ", with: "-"))", sport: .basketball, kind: .team, name: name, short: part[1], about: "NBA, \(part[0] == "E" ? "Eastern" : "Western") Conference", league: nba.id,
                              aliases: part[6].isEmpty ? [] : [part[6]], espn: part[2], nick: part[4], group: part[0] == "E" ? "Eastern" : "Western", badge: part[5])
    }
    private static let byNumber = Dictionary(nbaTeams.map { ("\($0.league!)/\($0.espn!)", $0) }, uniquingKeysWith: { $1 })
    private static let byShort = Dictionary(nbaTeams.map { ("\($0.league!)/\($0.short)", $0) }, uniquingKeysWith: { $1 })
    /// ESPN counts teams from 1 in every sport, so a number means nothing without its league.
    static func team(espn id: String, league: String) -> CatalogueEntry? { byNumber["\(league)/\(id)"] }
    static func team(short: String, league: String) -> CatalogueEntry? { byShort["\(league)/\(short)"] }
}
