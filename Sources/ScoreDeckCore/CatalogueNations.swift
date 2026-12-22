extension Catalogue {
    /// Made by scripts/nations.py: confederation | ESPN's number, men | women | name | short name | other names.
    static let nationList = """
    UEFA|585|21030|Albania|ALB|
    UEFA|587|21557|Andorra|AND|
    UEFA|579|21478|Armenia|ARM|
    UEFA|474|18444|Austria|AUT|
    UEFA|581|20972|Azerbaijan|AZE|
    UEFA|583|20909|Belarus|BLR|
    UEFA|459|18736|Belgium|BEL|
    UEFA|452|20920|Bosnia and Herzegovina|BIH|
    UEFA|462|20974|Bulgaria|BUL|
    UEFA|477|18889|Croatia|CRO|
    UEFA|445|21481|Cyprus|CYP|
    UEFA|450|6517|Czechia|CZE|Czech Republic
    UEFA|479|2896|Denmark|DEN|
    UEFA|448|5159|England|ENG|
    UEFA|444|20698|Estonia|EST|
    UEFA|447|21395|Faroe Islands|FRO|
    UEFA|458|7536|Finland|FIN|
    UEFA|478|2755|France|FRA|
    UEFA|584|20971|Georgia|GEO|
    UEFA|481|2756|Germany|GER|
    UEFA|16721|22488|Gibraltar|GIB|
    UEFA|455|2976|Greece|GRE|
    UEFA|480|20919|Hungary|HUN|
    UEFA|470|3683|Iceland|ISL|
    UEFA|461|21486|Israel|ISR|
    UEFA|162|2792|Italy|ITA|
    UEFA|2619|21485|Kazakhstan|KAZ|
    UEFA|18272|21479|Kosovo|KOS|
    UEFA|456|19156|Latvia|LVA|
    UEFA|589|21706|Liechtenstein|LIE|
    UEFA|460|21483|Lithuania|LTU|
    UEFA|582|20967|Luxembourg|LUX|
    UEFA|453|20864|Malta|MLT|
    UEFA|483|21482|Moldova|MDA|
    UEFA|6775|21480|Montenegro|MNE|
    UEFA|449|7151|Netherlands|NED|Holland
    UEFA|463|21484|North Macedonia|MKD|Macedonia
    UEFA|586|20865|Northern Ireland|NIR|
    UEFA|464|2762|Norway|NOR|
    UEFA|471|19345|Poland|POL|
    UEFA|482|9531|Portugal|POR|
    UEFA|476|4178|Republic of Ireland|IRL|Ireland
    UEFA|473|18395|Romania|ROU|
    UEFA|454|2763|Russia|RUS|
    UEFA|588|133858|San Marino|SMR|
    UEFA|580|12633|Scotland|SCO|
    UEFA|6757|20884|Serbia|SRB|
    UEFA|468|20883|Slovakia|SVK|
    UEFA|472|20921|Slovenia|SVN|
    UEFA|164|17640|Spain|ESP|
    UEFA|466|2764|Sweden|SWE|
    UEFA|475|17641|Switzerland|SUI|
    UEFA|465|20973|Türkiye|TUR|Turkey
    UEFA|457|20886|Ukraine|UKR|
    UEFA|578|12634|Wales|WAL|
    CONMEBOL|202|2750|Argentina|ARG|
    CONMEBOL|204|18772|Bolivia|BOL|
    CONMEBOL|205|2752|Brazil|BRA|
    CONMEBOL|207|18848|Chile|CHI|
    CONMEBOL|208|11337|Colombia|COL|
    CONMEBOL|209||Ecuador|ECU|
    CONMEBOL|210|20210|Paraguay|PAR|
    CONMEBOL|211|21130|Peru|PER|
    CONMEBOL|212|19960|Uruguay|URU|
    CONMEBOL|213|20914|Venezuela|VEN|
    CONCACAF|8942||Anguilla|AIA|
    CONCACAF|2638||Antigua and Barbuda|ATG|
    CONCACAF|2642|134194|Aruba|ARU|
    CONCACAF|2640||Bahamas|BAH|
    CONCACAF|2637||Barbados|BRB|
    CONCACAF|2641||Belize|BLZ|
    CONCACAF|2643||Bermuda|BER|
    CONCACAF|19314||Bonaire|BOE|
    CONCACAF|2644||British Virgin Islands|BVI|
    CONCACAF|206|2753|Canada|CAN|
    CONCACAF|2646||Cayman Islands|CAY|
    CONCACAF|214|2894|Costa Rica|CRC|
    CONCACAF|2647||Cuba|CUB|
    CONCACAF|11678||Curaçao|CUW|
    CONCACAF|13582||Dominica|DMA|
    CONCACAF|2649|21181|Dominican Republic|DOM|
    CONCACAF|2650|21476|El Salvador|SLV|
    CONCACAF|10532||French Guiana|GUF|
    CONCACAF|2651||Grenada|GRN|
    CONCACAF|7657||Guadeloupe|GDL|
    CONCACAF|2652|20965|Guatemala|GUA|
    CONCACAF|2653||Guyana|GUY|
    CONCACAF|2654|2891|Haiti|HAI|
    CONCACAF|215||Honduras|HON|
    CONCACAF|1038|2893|Jamaica|JAM|
    CONCACAF|2728||Martinique|MTQ|
    CONCACAF|203|2812|Mexico|MEX|
    CONCACAF|2655||Montserrat|MSR|
    CONCACAF|2658||Nicaragua|NCA|
    CONCACAF|2659|2895|Panama|PAN|
    CONCACAF|11766||Puerto Rico|PUR|
    CONCACAF|18243||Sint Maarten|SMA|
    CONCACAF|2662||St. Kitts and Nevis|SKN|
    CONCACAF|2661||St. Lucia|LCA|
    CONCACAF|10596||St. Martin|SMN|
    CONCACAF|13584||St. Vincent and the Grenadines|VIN|
    CONCACAF|2664|134193|Suriname|SUR|
    CONCACAF|2627||Trinidad and Tobago|TRI|
    CONCACAF|2665||Turks and Caicos Islands|TCA|
    CONCACAF|2645||U.S. Virgin Islands|USVI|
    CONCACAF|660|2765|United States|USA|USA, US, America, USMNT, USWNT
    CAF|624|21302|Algeria|ALG|
    CAF|653||Angola|ANG|
    CAF|2844||Benin|BEN|
    CAF|4245|20916|Botswana|BOT|
    CAF|2845||Burkina Faso|BKA|
    CAF|5779||Burundi|BDI|
    CAF|656|13310|Cameroon|CMR|
    CAF|2597||Cape Verde|CPV|Cabo Verde
    CAF|10528|134155|Central African Republic|CTA|
    CAF|8941|131499|Chad|CHA|
    CAF|8601||Comoros|COM|
    CAF|4276|134158|Congo|CGO|
    CAF|2850||DR Congo|COD|
    CAF|5775||Djibouti|DJI|
    CAF|2620||Egypt|EGY|
    CAF|8938||Equatorial Guinea|EQG|
    CAF|5774||Eritrea|ERI|
    CAF|6686||Eswatini|SWZ|Swaziland
    CAF|5777|20917|Ethiopia|ETH|
    CAF|4231|134156|Gabon|GAB|
    CAF|7368||Gambia|GAM|
    CAF|4469||Ghana|GHA|
    CAF|2847||Guinea|GUI|
    CAF|8602||Guinea-Bissau|GNB|
    CAF|4789|18406|Ivory Coast|CIV|Côte d'Ivoire
    CAF|2848|131561|Kenya|KEN|
    CAF|6640||Lesotho|LES|
    CAF|4205||Liberia|LBR|
    CAF|2621||Libya|LBY|
    CAF|5533||Madagascar|MAD|
    CAF|4325|22060|Malawi|MWI|
    CAF|2849||Mali|MLI|
    CAF|8940||Mauritania|MTN|
    CAF|5534||Mauritius|MRI|
    CAF|2869|18221|Morocco|MAR|
    CAF|8939||Mozambique|MOZ|
    CAF|6725|133877|Namibia|NAM|
    CAF|8937||Niger|NIG|
    CAF|657|2761|Nigeria|NGA|
    CAF|2851||Rwanda|RWA|
    CAF|654|21823|Senegal|SEN|
    CAF|6726|22061|Seychelles|SEY|
    CAF|8600||Sierra Leone|SLE|
    CAF|5776||Somalia|SOM|
    CAF|467|13313|South Africa|RSA|
    CAF|14075||South Sudan|SSD|
    CAF|4319||Sudan|SUD|
    CAF|11808|134157|São Tomé and Príncipe|STP|
    CAF|5778|21911|Tanzania|TAN|
    CAF|4356||Togo|TOG|
    CAF|659|21301|Tunisia|TUN|
    CAF|4211||Uganda|UGA|
    CAF|4277|20795|Zambia|ZAM|
    CAF|4214||Zimbabwe|ZIM|
    AFC|5780||Afghanistan|AFG|
    AFC|628|2751|Australia|AUS|
    AFC|4381||Bahrain|BHR|
    AFC|5783|21123|Bangladesh|BAN|
    AFC|5784|22035|Bhutan|BHU|
    AFC|10525||Brunei|BRU|
    AFC|5518||Cambodia|CAM|
    AFC|658|2754|China|CHN|China PR
    AFC|14561||Chinese Taipei|TPE|Taiwan
    AFC|10529||Guam|GUA|
    AFC|1928|22403|Hong Kong|HKG|
    AFC|4385|20885|India|IND|
    AFC|4895|22404|Indonesia|IDN|
    AFC|469||Iran|IRN|
    AFC|4375||Iraq|IRQ|
    AFC|627|2758|Japan|JPN|
    AFC|2917|18891|Jordan|JOR|
    AFC|841||Kuwait|KUW|
    AFC|6724||Kyrgyzstan|KGZ|
    AFC|7348||Laos|LAO|
    AFC|4388|22034|Lebanon|LIB|
    AFC|6722||Macau|MAC|
    AFC|2405|22036|Malaysia|MAS|
    AFC|4390||Maldives|MDV|
    AFC|8663||Mongolia|MGL|
    AFC|6770|131763|Myanmar|MYA|
    AFC|5785||Nepal|NEP|
    AFC|4860|2759|North Korea|PRK|Korea DPR
    AFC|2841||Oman|OMA|
    AFC|5781||Pakistan|PAK|
    AFC|6167|131759|Palestine|PLE|
    AFC|7347|21546|Philippines|PHI|
    AFC|4398||Qatar|QAT|
    AFC|655|21932|Saudi Arabia|KSA|
    AFC|4384|22405|Singapore|SIN|
    AFC|451|17639|South Korea|KOR|Korea Republic
    AFC|5782||Sri Lanka|SRI|
    AFC|4380||Syria|SYR|
    AFC|6723||Tajikistan|TJK|
    AFC|4396|17642|Thailand|THA|
    AFC|8664||Timor-Leste|TLS|East Timor
    AFC|7507||Turkmenistan|TKM|
    AFC|4397||United Arab Emirates|UAE|UAE
    AFC|2570|20908|Uzbekistan|UZB|
    AFC|7349|17815|Vietnam|VIE|
    AFC|6014||Yemen|YEM|
    OFC|4886||American Samoa|ASA|
    OFC|4884||Cook Islands|COK|
    OFC|4862|131762|Fiji|FIJ|
    OFC|4888|131784|New Caledonia|NCD|
    OFC|2666|4153|New Zealand|NZL|
    OFC|4885|21824|Papua New Guinea|PNG|
    OFC|4887||Samoa|SAM|
    OFC|4861|133876|Solomon Islands|SOL|
    OFC|4863||Tahiti|TAH|
    OFC|4883||Tonga|TGA|
    OFC|4864|133875|Vanuatu|VAN|
    """
}
