// Written by scripts/catalogue.py. Run that again instead of editing this.

extension Catalogue {
    /// League | football-data.org | ESPN | PitchAPI | name | short name | other names
    static let clubs = """
    PL|1044|349|t_1iaglr|AFC Bournemouth|BOU|Bournemouth, BOU
    PL|57|359|t_1gkhxH|Arsenal|ARS|Arsenal FC, ARS
    PL|58|362|t_4RqKpo|Aston Villa|AVL|Aston Villa FC, AVL
    PL|402|337|t_2ihyjC|Brentford|BRE|Brentford FC, BRE
    PL|397|331|t_3eV7Ev|Brighton & Hove Albion|BHA|Brighton Hove, Brighton & Hove Albion FC, BHA
    PL|61|363|t_4R934X|Chelsea|CHE|Chelsea FC, CHE
    PL|1076|388|t_0C4xyR|Coventry City|COV|Coventry City FC, COV
    PL|354|384|t_4bz4EP|Crystal Palace|CRY|Crystal Palace FC, CRY
    PL|62|368|t_21IR9d|Everton|EVE|Everton FC, EVE
    PL|63|370|t_1c1ZPD|Fulham|FUL|Fulham FC, FUL
    PL|322|306|t_0HV3k6|Hull City|HUL|Hull City AFC, HUL
    PL|349|373|t_2C9laO|Ipswich Town|IPS|Ipswich Town FC, IPS
    PL|341|357|t_19Nr9K|Leeds United|LEE|Leeds United FC, LEE
    PL|64|364|t_0BrMnM|Liverpool|LIV|Liverpool FC, LIV
    PL|65|382|t_0UCNPX|Manchester City|MCI|Man City, Manchester City FC, MCI
    PL|66|360|t_2I313i|Manchester United|MUN|Man United, Manchester United FC, MUN
    PL|67|361|t_2eQl9k|Newcastle United|NEW|Newcastle, Newcastle United FC, NEW
    PL|351|393|t_0msSwp|Nottingham Forest|NOT|Nottingham, Nottingham Forest FC, NOT
    PL|71|366|t_2xPV6y|Sunderland|SUN|Sunderland AFC, SUN
    PL|73|367|t_4A7FfD|Tottenham Hotspur|TOT|Tottenham, Tottenham Hotspur FC, TOT
    PD|263|96|t_1cpTpB|Alavés|ALA|Deportivo Alavés, ALA
    PD|77|93|t_3kZPrE|Athletic Club|ATH|Athletic, ATH
    PD|78|1068|t_3NIiXl|Atlético Madrid|ATL|Atleti, Club Atlético de Madrid, ATL
    PD|81|83|t_32jSEF|Barcelona|FCB|Barça, FC Barcelona, FCB
    PD|558|85|t_4aQcO7|Celta Vigo|CEL|Celta, RC Celta de Vigo, CEL
    PD|560|90|t_2xafLl|Deportivo|DEP|RC Deportivo La Coruña, DEP
    PD|285|3751|t_2PLTQW|Elche|ELC|Elche CF, ELC
    PD|80|88|t_3WlXqr|Espanyol|ESP|RCD Espanyol de Barcelona, ESP
    PD|82|2922|t_3i7zAH|Getafe|GET|Getafe CF, GET
    PD|88|1538|t_0NnBSa|Levante|LEV|Levante UD, LEV
    PD|84|99|t_2DcXQn|Málaga|MAL|Málaga CF, MAL
    PD|79|97|t_0HBI4G|Osasuna|OSA|CA Osasuna, OSA
    PD|5335|87|t_3kAVv6|Racing Santander|SAN|Santander, Real Racing Club de Santander, SAN
    PD|87|101|t_17aOG3|Rayo Vallecano|RAY|Rayo Vallecano de Madrid, RAY
    PD|90|244|t_0HSzvM|Real Betis|BET|Real Betis Balompié, BET
    PD|86|86|t_4NZcri|Real Madrid|RMA|Real Madrid CF, RMA
    PD|92|89|t_1hKtUw|Real Sociedad|RSO|Real Sociedad de Fútbol, RSO
    PD|559|243|t_4XayA9|Sevilla|SEV|Sevilla FC, SEV
    PD|95|94|t_3TftmE|Valencia|VAL|Valencia CF, VAL
    PD|94|102|t_4SV4jg|Villarreal|VIL|Villarreal CF, VIL
    BL1|28|598|t_1VWvPZ|1. FC Union Berlin|UNB|Union Berlin, UNB
    BL1|3|131|t_2lHR8t|Bayer Leverkusen|B04|Leverkusen, Bayer 04 Leverkusen, B04
    BL1|5|132|t_1cpjqO|Bayern Munich|FCB|Bayern, FC Bayern München, FCB
    BL1|4|124|t_386iz1|Borussia Dortmund|BVB|Dortmund, BVB
    BL1|18|268|t_2g37DO|Borussia Mönchengladbach|BMG|M'gladbach, BMG
    BL1|19|125|t_0acTGj|Eintracht Frankfurt|SGE|Frankfurt, SGE
    BL1|16|3841|t_14USF9|FC Augsburg|FCA|Augsburg, FCA
    BL1|1|122|t_0x6Gji|FC Cologne|KOE|1. FC Köln, KOE
    BL1|7|127|t_1pQZDX|Hamburg SV|HSV|HSV, Hamburger SV
    BL1|15|2950|t_3pp390|Mainz|M05|1. FSV Mainz 05, M05
    BL1|721|11420|t_0oqUbb|RB Leipzig|RBL|RBL
    BL1|17|126|t_40kQKX|SC Freiburg|SCF|Freiburg, SCF
    BL1|29|3307|t_3j2hQL|SC Paderborn 07|SCP|SC Paderborn, SCP
    BL1|719|10388|t_0qsY4J|SV Elversberg|ELV|Elversberg, SV 07 Elversberg, ELV
    BL1|6|133|t_2yQXrt|Schalke 04|S04|Schalke, FC Schalke 04, S04
    BL1|2|7911|t_3xyER9|TSG Hoffenheim|TSG|Hoffenheim, TSG 1899 Hoffenheim, TSG
    BL1|10|134|t_0iJNOA|VfB Stuttgart|VFB|Stuttgart, VFB
    BL1|12|137|t_2vkbPM|Werder Bremen|SVW|Bremen, SV Werder Bremen, SVW
    SA|98|103|t_1DYf1D|AC Milan|MIL|Milan, MIL
    SA|100|104|t_0RhqmW|AS Roma|ROM|Roma, ROM
    SA|102|105|t_0r0zEG|Atalanta|ATA|Atalanta BC, ATA
    SA|103|107|t_2O0E6I|Bologna|BOL|Bologna FC 1909, BOL
    SA|104|2925|t_3V0mmv|Cagliari|CAG|Cagliari Calcio, CAG
    SA|7397|2572|t_0oXTvZ|Como|COM|Como 1907, COM
    SA|99|109|t_3QzSiW|Fiorentina|FIO|ACF Fiorentina, FIO
    SA|470|4057|t_1YXpHZ|Frosinone|FRO|Frosinone Calcio, FRO
    SA|107|3263|t_24sV8w|Genoa|GEN|Genoa CFC, GEN
    SA|108|110|t_3CPHHF|Internazionale|INT|Inter, FC Internazionale Milano, INT
    SA|109|111|t_4ZwKDn|Juventus|JUV|Juventus FC, JUV
    SA|110|112|t_0KBH0z|Lazio|LAZ|SS Lazio, LAZ
    SA|5890|113|t_35suku|Lecce|USL|US Lecce, USL
    SA|5911|4007|t_1pp2Qa|Monza|MON|AC Monza, MON
    SA|113|114|t_2toJRF|Napoli|NAP|SSC Napoli, NAP
    SA|112|115|t_2QjZae|Parma|PAR|Parma Calcio 1913, PAR
    SA|471|3997|t_20vMky|Sassuolo|SAS|US Sassuolo Calcio, SAS
    SA|586|239|t_1fXtzU|Torino|TOR|Torino FC, TOR
    SA|115|118|t_2ur07g|Udinese|UDI|Udinese Calcio, UDI
    SA|454|17530|t_3TALFY|Venezia|VEN|Venezia FC, VEN
    FL1|519|172|t_2Vc7mg|AJ Auxerre|AJA|Auxerre, AJA
    FL1|548|174|t_13gLEF|AS Monaco|ASM|Monaco, AS Monaco FC, ASM
    FL1|532|7868|t_0ZkdUF|Angers|ANG|Angers SCO, ANG
    FL1|512|6997|t_0EMLtg|Brest|BRE|Stade Brestois 29, BRE
    FL1|533|3236|t_4BCeSu|Le Havre AC|HAC|Le Havre, HAC
    FL1|535|2697|t_0GDAiO|Le Mans|LMF|Le Mans FC, LMF
    FL1|546|175|t_38NVJO|Lens|RCL|RC Lens, Racing Club de Lens, RCL
    FL1|521|166|t_0tnX1I|Lille|LIL|Lille OSC, LIL
    FL1|525|273|t_2lHmy6|Lorient|FCL|FC Lorient, FCL
    FL1|523|167|t_0xMlRV|Lyon|LYO|Olympique Lyon, Olympique Lyonnais, LYO
    FL1|516|176|t_2s2eyG|Marseille|MAR|Olympique de Marseille, MAR
    FL1|522|2502|t_0QUJ2Y|Nice|NIC|OGC Nice, NIC
    FL1|1045|6851|t_0LMnwp|Paris FC|PFC|PFC
    FL1|524|160|t_41iFW3|Paris Saint-Germain|PSG|PSG, Paris Saint-Germain FC
    FL1|529|169|t_3Ng6PH|Stade Rennais|REN|Stade Rennais FC 1901, REN
    FL1|576|180|t_1p1AQf|Strasbourg|STR|RC Strasbourg Alsace, STR
    FL1|511|179|t_3t6spd|Toulouse|TOU|Toulouse FC, TOU
    FL1|531|170|t_0zVhE4|Troyes|ETR|ES Troyes AC, ETR
    DED|680|2726|t_0aaGiw|ADO Den Haag|ADO|Den Haag, ADO
    DED|682|140|t_1cDwJb|AZ Alkmaar|AZ|AZ
    DED|678|139|t_3t08JG|Ajax Amsterdam|AJA|Ajax, AFC Ajax, AJA
    DED|670|2566|t_0YKcf0|Excelsior|EXC|SBV Excelsior, EXC
    DED|677|145|t_0XuoVw|FC Groningen|GRO|Groningen, GRO
    DED|666|152|t_0Q0ym3|FC Twente|TWE|Twente, FC Twente '65, TWE
    DED|676|153|t_0oYO4I|FC Utrecht|UTR|Utrecht, UTR
    DED|675|142|t_4KvHFN|Feyenoord Rotterdam|FEY|Feyenoord, FEY
    DED|1920|143|t_4CovDc|Fortuna Sittard|SIT|Sittard, SIT
    DED|718|3706|t_0maIeN|Go Ahead Eagles|GOA|Go Ahead, GOA
    DED|673|146|t_4OA2eZ|Heerenveen|HEE|SC Heerenveen, HEE
    DED|1915|147|t_20mGQ4|NEC Nijmegen|NEC|NEC
    DED|684|2565|t_0IKBux|PEC Zwolle|ZWO|Zwolle, ZWO
    DED|674|148|t_1jOgDP|PSV Eindhoven|PSV|PSV
    DED|1909|3736|t_0xzKwf|SC Cambuur|CAM|Cambuur, SC Cambuur-Leeuwarden, CAM
    DED|6806|151|t_2SrGqX|Sparta Rotterdam|SPA|Sparta, SPA
    DED|1912|3735|t_0OrDTY|Telstar|TEL|Telstar 1963, TEL
    DED|672|156|t_0Y6Ely|Willem II|WII|Willem II Tilburg, WII
    PPL|5527|21607|t_4gF23N|Académico de Viseu|ACV|Acad. Viseu, Académico de Viseu FC, ACV
    PPL|7822|21613|t_30Ofp1|Alverca|ALV|FC Alverca, ALV
    PPL|712|15784|t_0LVHGt|Arouca|FCA|FC Arouca, FCA
    PPL|1903|1929|t_0Mzm1V|Benfica|BEN|SL Benfica, Sport Lisboa e Benfica, BEN
    PPL|5613|2994|t_2kXart|Braga|SCB|Sporting Clube de Braga, SCB
    PPL|5529|3472|t_2JgxI7|C.D. Nacional|CDN|CD Nacional, CDN
    PPL|6618|21581|t_4M4lCK|Casa Pia|CAS|Casa Pia AC, CAS
    PPL|582|12216|t_0V3djZ|Estoril|EST|Estoril Praia, GD Estoril Praia, EST
    PPL|9136|21610|t_4JHbKY|Estrela|AMA|Amadora, CF Estrela da Amadora, AMA
    PPL|5531|12698|t_3cfbYN|FC Famalicao|FAM|Famalicão, FC Famalicão, FAM
    PPL|503|437|t_0dVrhE|FC Porto|FCP|Porto, FCP
    PPL|5533|3699|t_0gXPER|Gil Vicente|GIL|Gil Vicente FC, GIL
    PPL|5575|552|t_191XJT|Maritimo|CSM|Marítimo, CS Marítimo, CSM
    PPL|583|3696|t_0t0HHy|Moreirense|MOR|Moreirense FC, MOR
    PPL|496|3822|t_1r1ant|Rio Ave|RIO|Rio Ave FC, RIO
    PPL|5530|12215|t_2TePe3|Santa Clara|SAN|CD Santa Clara, SAN
    PPL|498|2250|t_1TAfIz|Sporting CP|SPO|Sporting Clube de Portugal, SPO
    PPL|5543|5309|t_2S7UQI|Vitória de Guimaraes|GUI|Vitória SC, GUI
    ELC|332|392|t_3RXU7k|Birmingham City|BIR|Birmingham, Birmingham City FC, BIR
    ELC|59|365|t_1xlP0n|Blackburn Rovers|BLA|Blackburn, Blackburn Rovers FC, BLA
    ELC|60|358|t_3x7xvo|Bolton Wanderers|BOL|Bolton, Bolton Wanderers FC, BOL
    ELC|387|333|t_4ACpEL|Bristol City|BRI|Bristol City FC, BRI
    ELC|328|379|t_0VMURm|Burnley|BUR|Burnley FC, BUR
    ELC|715|347|t_1RYJBe|Cardiff City|CAR|Cardiff, Cardiff City FC, CAR
    ELC|348|372|t_2JTPLO|Charlton Athletic|CHA|Charlton, Charlton Athletic FC, CHA
    ELC|342|374|t_0S9tP7|Derby County|DER|Derby County FC, DER
    ELC|1126|314|t_23E4u0|Lincoln City|LIN|Lincoln City FC, LIN
    ELC|343|369|t_2LAIkv|Middlesbrough|MID|Middlesbrough FC, MID
    ELC|384|391|t_4KTkpO|Millwall|MIL|Millwall FC, MIL
    ELC|68|381|t_45x9GW|Norwich City|NOR|Norwich, Norwich City FC, NOR
    ELC|325|385|t_107Djm|Portsmouth|POR|Portsmouth FC, POR
    ELC|1081|394|t_3KJoux|Preston North End|PNE|Preston NE, Preston North End FC, PNE
    ELC|69|334|t_19qFjE|Queens Park Rangers|QPR|QPR, Queens Park Rangers FC
    ELC|356|398|t_17wRA8|Sheffield United|SHE|Sheffield Utd, Sheffield United FC, SHE
    ELC|340|376|t_4YyS8J|Southampton|SOU|Southampton FC, SOU
    ELC|70|336|t_1EHNP6|Stoke City|STK|Stoke, Stoke City FC, STK
    ELC|72|318|t_2SNuEh|Swansea City|SWA|Swansea, Swansea City AFC, SWA
    ELC|346|395|t_35ZYcd|Watford|WAT|Watford FC, WAT
    ELC|74|383|t_2GnleH|West Bromwich Albion|WBA|West Brom, West Bromwich Albion FC, WBA
    ELC|563|371|t_4LT5Yy|West Ham United|WHU|West Ham, West Ham United FC, WHU
    ELC|76|380|t_18kSmS|Wolverhampton Wanderers|WOL|Wolverhampton, Wolverhampton Wanderers FC, WOL
    ELC|404|352|t_1YgWVR|Wrexham|WRE|Wrexham AFC, WRE
    BSA|1768|3458|t_2PEbuH|Athletico-PR|CAP|Paranaense, CA Paranaense, CAP
    BSA|1766|7632|t_3K8ET0|Atlético-MG|CAM|Mineiro, CA Mineiro, CAM
    BSA|1777|9967|t_3aT5MF|Bahia|BAH|EC Bahia, BAH
    BSA|1770|6086|t_1iVO3o|Botafogo|BOT|Botafogo FR, BOT
    BSA|1772|9318|t_27VAuc|Chapecoense|CHA|Chapecoense AF, CHA
    BSA|1779|874|t_0BNCm8|Corinthians|COR|SC Corinthians Paulista, COR
    BSA|4241|3456|t_1xkjGG|Coritiba|COR|Coritiba FBC, COR
    BSA|1771|2022|t_3npCjp|Cruzeiro|CRU|Cruzeiro EC, CRU
    BSA|1783|819|t_1E0X8D|Flamengo|FLA|CR Flamengo, FLA
    BSA|1765|3445|t_2r3Nxv|Fluminense|FLU|Fluminense FC, FLU
    BSA|1767|6273|t_1Mjs7r|Grêmio|FBP|Grêmio FBPA, FBP
    BSA|6684|1936|t_3fooXn|Internacional|SCI|SC Internacional, SCI
    BSA|4364|9169|t_39HXUo|Mirassol|MIR|Mirassol FC, MIR
    BSA|1769|2029|t_1RYE8n|Palmeiras|PAL|SE Palmeiras, PAL
    BSA|4286|6079|t_22aCVC|Red Bull Bragantino|RBB|Bragantino, RB Bragantino, RBB
    BSA|4287|4936|t_0h77bm|Remo|CRE|Clube do Remo, CRE
    BSA|6685|2674|t_2S65sJ|Santos|SAN|Santos FC, SAN
    BSA|1776|2026|t_25lns2|São Paulo|PAU|São Paulo FC, PAU
    BSA|1780|3454|t_1QWIMY|Vasco da Gama|VAS|CR Vasco da Gama, VAS
    BSA|1782|3457|t_4Rm6xj|Vitória|VIT|EC Vitória, VIT
    """
}
