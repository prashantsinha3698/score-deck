import Foundation

/// Badges for the sides without a national flag, and for every league. Addresses were read from TheSportsDB, which keeps them
/// when a badge is redrawn under a new one, so nothing needs to be asked for while the app runs.
extension Catalogue {
    /// Team | picture
    private static let teamPictures = """
    Abu Dhabi Knight Riders|llghxr1721480701
    Adelaide Strikers|c36k301492606884
    Antigua and Barbuda Falcons|fwozcu1752736011
    Barbados Tridents|kg9ypo1786962015
    Birmingham Phoenix|aihn2d1641785176
    Brisbane Heat|6r5cly1492606239
    Chattogram Royals|xgl2ou1767352661
    Chennai Super Kings|okceh51487601098
    Delhi Capitals|dg4g0z1587334054
    Desert Vipers|uqmlhc1721480710
    Dhaka Capitals|ak27xm1734342873
    Dubai Capitals|f95loc1721480695
    Durban's Super Giants|oe6ikv1734183540
    Gujarat Titans|6qw4r71654174508
    Gulf Giants|y9hem51721480707
    Guyana Amazon Warriors|amct1d1641785128
    Hobart Hurricanes|vdcla41492606553
    Hyderabad Kingsmen|awfp7x1773260261
    Islamabad United|5bi3eb1709123559
    Jamaica Kingsmen|7a48ht1786962002
    Joburg Super Kings|bvjydr1734183753
    Karachi Kings|tfuvu11709123541
    Kolkata Knight Riders|ows99r1487678296
    Lahore Qalandars|hvrtrg1709123519
    London Spirit|k3q3mo1776457663
    Los Angeles Knight Riders|6q2cnq1689146300
    Lucknow Super Giants|4tzmfa1647445839
    MI Cape Town|s146kh1734183906
    MI Emirates|6ttrki1721480699
    MI London|ycy1xc1776457741
    MI New York|i4lxb71689146303
    Manchester Super Giants|5oapdn1776457699
    Melbourne Renegades|fy0wik1492607045
    Melbourne Stars|l0t7v31715269757
    Multan Sultans|mpijr01709123512
    Mumbai Indians|l40j8p1487678631
    Noakhali Express|r875781767352274
    Paarl Royals|41azkk1734184030
    Perth Scorchers|ithlp51546681732
    Peshawar Zalmi|frp6xj1709123501
    Pretoria Capitals|brbk561734184169
    Punjab Kings|r1tcie1630697821
    Quetta Gladiators|rox6ge1709123486
    Rajasthan Royals|lehnfw1487601864
    Rajshahi Warriors|diokvb1767353049
    Rangpur Riders|k26ccz1734181960
    Royal Challengers Bangalore|kynj5v1588331757
    Royal Challengers Bengaluru|kynj5v1588331757
    Saint Lucia Kings|981c6z1752736461
    San Francisco Unicorns|k6pv961689146306
    Seattle Orcas|wg325p1689146309
    Sharjah Warriorz|gq0stf1721480730
    Southern Brave|7c0a8j1776457761
    St Kitts and Nevis Patriots|t2zoaz1641785142
    St Lucia Kings|981c6z1752736461
    Sunrisers Eastern Cape|us5vei1734184224
    Sunrisers Hyderabad|sc7m161487419327
    Sunrisers Leeds|46mctq1776457779
    Sydney Sixers|jtkm601492607206
    Sydney Thunder|t0tooq1492606384
    Sylhet Titans|y7jz6c1767353266
    Texas Super Kings|777fr51689161316
    Trent Rockets|9cp1ac1692900475
    Trinbago Knight Riders|c8zwd61641785158
    Welsh Fire|49jl241645213505
    West Indies|1x0a681646775209
    """
    private static let leaguePictures = ["ipl": "gaiti11741709844", "bbl": "yko7ny1546635346", "wbbl": "i3wqnk1796373716", "psl": "4xo0kt1709121687", "sa20": "aakvuk1734183412", "hundred": "abbrjk1754387948",
                                         "cpl": "5mjjnj1645179844", "ilt20": "omdaqg1721481629", "mlc": "mbbos01689159510", "bpl": "o1xh521767355615", "nba": "frdjqy1536585083"]
    /// football-data.org does not name every emblem after its code.
    private static let emblems = ["PD": "laliga", "SA": "c111", "DED": "ED", "BSA": "bsa"]

    private static let pictures = Dictionary(teamPictures.split(separator: "\n").map { line in
        let part = line.split(separator: "|")
        return (plain(String(part[0])), URL(string: "https://r2.thesportsdb.com/images/media/team/badge/\(part[1]).png/small")!)
    }, uniquingKeysWith: { $1 })

    /// Two sides TheSportsDB lacks. CricketData has theirs as square pictures with a background.
    private static let squares = ["gujarat giants": "35024-639042825862629413.webp", "up warriorz": "5022-638153741689844139.png"]
    public static func isSquare(_ picture: URL) -> Bool { picture.host() == "g.cricapi.com" }

    /// A cricket side's badge. The women's sides wear the men's.
    public static func picture(cricketer team: String) -> URL? {
        let name = plain(team.replacing(" Women", with: "").replacing(" (Men)", with: "").replacing(" (Women)", with: ""))
        return pictures[name] ?? squares[name].flatMap { URL(string: "https://g.cricapi.com/iapi/\($0)") }
    }
    static func picture(league id: String) -> URL? {
        let name = id.split(separator: "/").last.map(String.init) ?? ""
        if id.hasPrefix("football/") { return URL(string: "https://crests.football-data.org/\(emblems[name] ?? name).png") }
        return leaguePictures[name].flatMap { URL(string: "https://r2.thesportsdb.com/images/media/league/badge/\($0).png/small") }
    }
}
