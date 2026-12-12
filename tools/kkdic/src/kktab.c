/* kktab.c: kkfep tables (kana names, romaji, kana keys, endings, particles) */
#include "kkdic.h"

char const* const g_kname[K_N] = {
    "xa", "a", "xi", "i", "xu", "u", "xe", "e", "xo", "o",
    "ka", "ga", "ki", "gi", "ku", "gu", "ke", "ge", "ko", "go",
    "sa", "za", "si", "zi", "su", "zu", "se", "ze", "so", "zo",
    "ta", "da", "ti", "di", "xtu", "tu", "du", "te", "de", "to", "do",
    "na", "ni", "nu", "ne", "no",
    "ha", "ba", "pa", "hi", "bi", "pi", "hu", "bu", "pu",
    "he", "be", "pe", "ho", "bo", "po",
    "ma", "mi", "mu", "me", "mo",
    "xya", "ya", "xyu", "yu", "xyo", "yo",
    "ra", "ri", "ru", "re", "ro",
    "xwa", "wa", "wi", "we", "wo", "nn"
};

KkDef const g_romadef[] = {
    { "a", "a" }, { "i", "i" }, { "u", "u" }, { "e", "e" }, { "o", "o" },
    { "ka", "ka" }, { "ki", "ki" }, { "ku", "ku" }, { "ke", "ke" }, { "ko", "ko" },
    { "ga", "ga" }, { "gi", "gi" }, { "gu", "gu" }, { "ge", "ge" }, { "go", "go" },
    { "sa", "sa" }, { "si", "si" }, { "su", "su" }, { "se", "se" }, { "so", "so" },
    { "za", "za" }, { "zi", "zi" }, { "zu", "zu" }, { "ze", "ze" }, { "zo", "zo" },
    { "ta", "ta" }, { "ti", "ti" }, { "tu", "tu" }, { "te", "te" }, { "to", "to" },
    { "da", "da" }, { "di", "di" }, { "du", "du" }, { "de", "de" }, { "do", "do" },
    { "na", "na" }, { "ni", "ni" }, { "nu", "nu" }, { "ne", "ne" }, { "no", "no" },
    { "ha", "ha" }, { "hi", "hi" }, { "hu", "hu" }, { "he", "he" }, { "ho", "ho" },
    { "ba", "ba" }, { "bi", "bi" }, { "bu", "bu" }, { "be", "be" }, { "bo", "bo" },
    { "pa", "pa" }, { "pi", "pi" }, { "pu", "pu" }, { "pe", "pe" }, { "po", "po" },
    { "ma", "ma" }, { "mi", "mi" }, { "mu", "mu" }, { "me", "me" }, { "mo", "mo" },
    { "ya", "ya" }, { "yi", "i" }, { "yu", "yu" }, { "ye", "i xe" }, { "yo", "yo" },
    { "ra", "ra" }, { "ri", "ri" }, { "ru", "ru" }, { "re", "re" }, { "ro", "ro" },
    { "wa", "wa" }, { "wi", "u xi" }, { "wu", "u" }, { "we", "u xe" }, { "wo", "wo" },
    { "wyi", "wi" }, { "wye", "we" },
    { "nn", "nn" }, { "n'", "nn" }, { "xn", "nn" },
    { "shi", "si" }, { "chi", "ti" }, { "tsu", "tu" }, { "fu", "hu" }, { "ji", "zi" },
    { "ca", "ka" }, { "ci", "si" }, { "cu", "ku" }, { "ce", "se" }, { "co", "ko" },
    { "kya", "ki xya" }, { "kyi", "ki xi" }, { "kyu", "ki xyu" }, { "kye", "ki xe" }, { "kyo", "ki xyo" },
    { "gya", "gi xya" }, { "gyi", "gi xi" }, { "gyu", "gi xyu" }, { "gye", "gi xe" }, { "gyo", "gi xyo" },
    { "sya", "si xya" }, { "syi", "si xi" }, { "syu", "si xyu" }, { "sye", "si xe" }, { "syo", "si xyo" },
    { "sha", "si xya" }, { "shu", "si xyu" }, { "she", "si xe" }, { "sho", "si xyo" },
    { "zya", "zi xya" }, { "zyi", "zi xi" }, { "zyu", "zi xyu" }, { "zye", "zi xe" }, { "zyo", "zi xyo" },
    { "ja", "zi xya" }, { "ju", "zi xyu" }, { "je", "zi xe" }, { "jo", "zi xyo" },
    { "jya", "zi xya" }, { "jyi", "zi xi" }, { "jyu", "zi xyu" }, { "jye", "zi xe" }, { "jyo", "zi xyo" },
    { "tya", "ti xya" }, { "tyi", "ti xi" }, { "tyu", "ti xyu" }, { "tye", "ti xe" }, { "tyo", "ti xyo" },
    { "cha", "ti xya" }, { "chu", "ti xyu" }, { "che", "ti xe" }, { "cho", "ti xyo" },
    { "cya", "ti xya" }, { "cyi", "ti xi" }, { "cyu", "ti xyu" }, { "cye", "ti xe" }, { "cyo", "ti xyo" },
    { "dya", "di xya" }, { "dyi", "di xi" }, { "dyu", "di xyu" }, { "dye", "di xe" }, { "dyo", "di xyo" },
    { "tsa", "tu xa" }, { "tsi", "tu xi" }, { "tse", "tu xe" }, { "tso", "tu xo" },
    { "tha", "te xya" }, { "thi", "te xi" }, { "thu", "te xyu" }, { "the", "te xe" }, { "tho", "te xyo" },
    { "dha", "de xya" }, { "dhi", "de xi" }, { "dhu", "de xyu" }, { "dhe", "de xe" }, { "dho", "de xyo" },
    { "twu", "to xu" }, { "dwu", "do xu" },
    { "nya", "ni xya" }, { "nyi", "ni xi" }, { "nyu", "ni xyu" }, { "nye", "ni xe" }, { "nyo", "ni xyo" },
    { "hya", "hi xya" }, { "hyi", "hi xi" }, { "hyu", "hi xyu" }, { "hye", "hi xe" }, { "hyo", "hi xyo" },
    { "bya", "bi xya" }, { "byi", "bi xi" }, { "byu", "bi xyu" }, { "bye", "bi xe" }, { "byo", "bi xyo" },
    { "pya", "pi xya" }, { "pyi", "pi xi" }, { "pyu", "pi xyu" }, { "pye", "pi xe" }, { "pyo", "pi xyo" },
    { "mya", "mi xya" }, { "myi", "mi xi" }, { "myu", "mi xyu" }, { "mye", "mi xe" }, { "myo", "mi xyo" },
    { "rya", "ri xya" }, { "ryi", "ri xi" }, { "ryu", "ri xyu" }, { "rye", "ri xe" }, { "ryo", "ri xyo" },
    { "fa", "hu xa" }, { "fi", "hu xi" }, { "fe", "hu xe" }, { "fo", "hu xo" },
    { "fya", "hu xya" }, { "fyu", "hu xyu" }, { "fyo", "hu xyo" },
    { "va", "vu xa" }, { "vi", "vu xi" }, { "vu", "vu" }, { "ve", "vu xe" }, { "vo", "vu xo" },
    { "kwa", "ku xwa" }, { "gwa", "gu xwa" },
    { "qa", "ku xa" }, { "qi", "ku xi" }, { "qe", "ku xe" }, { "qo", "ku xo" },
    { "xa", "xa" }, { "xi", "xi" }, { "xu", "xu" }, { "xe", "xe" }, { "xo", "xo" },
    { "la", "xa" }, { "li", "xi" }, { "lu", "xu" }, { "le", "xe" }, { "lo", "xo" },
    { "xya", "xya" }, { "xyu", "xyu" }, { "xyo", "xyo" },
    { "lya", "xya" }, { "lyu", "xyu" }, { "lyo", "xyo" },
    { "xtu", "xtu" }, { "xtsu", "xtu" }, { "ltu", "xtu" }, { "ltsu", "xtu" },
    { "xwa", "xwa" }, { "lwa", "xwa" },
    { "-", "-" }, { ",", "@8141" }, { ".", "@8142" }, { "[", "@8175" }, { "]", "@8176" }, { "/", "@8145" },
    { 0, 0 }
};

char const* const g_hkdef[] = {
    "@8142", "@8175", "@8176", "@8141", "@8145",
    "wo", "xa", "xi", "xu", "xe", "xo", "xya", "xyu", "xyo", "xtu", "-",
    "a", "i", "u", "e", "o", "ka", "ki", "ku", "ke", "ko",
    "sa", "si", "su", "se", "so", "ta", "ti", "tu", "te", "to",
    "na", "ni", "nu", "ne", "no", "ha", "hi", "hu", "he", "ho",
    "ma", "mi", "mu", "me", "mo", "ya", "yu", "yo",
    "ra", "ri", "ru", "re", "ro", "wa", "nn",
    0
};

char const* const g_enddef[WC_MAX] = {
    "",
    "ka/ki/ku/ke/ko/ko u/+i",
    "ga/gi/gu/ge/go/go u/+i",
    "sa/si/su/se/so/so u",
    "ta/ti/tu/te/to/to u/+xtu",
    "na/ni/nu/ne/no/no u/+nn",
    "ba/bi/bu/be/bo/bo u/+nn",
    "ma/mi/mu/me/mo/mo u/+nn",
    "ra/ri/ru/re/ro/ro u/+xtu",
    "wa/i/u/e/o/o u/+xtu",
    "wa/i/u/e/o/o u/+u",
    "ra/ri/ru/re/i/ro u/+xtu",
    "ka/ki/ku/ke/ko/ko u/+xtu",
    "/ru/re/ro/yo",
    "su ru/si/sa/se/su re/si ro/se yo/su",
    "zu ru/zi/ze/zu re/zi ro/ze yo",
    "i/ku/ka xtu/ke re/sa/ka ro/ki/mi/ge"
};

char const* const g_fuzdef[] = {
    "#ga", "no", "#wo", "ni", "#he", "to", "de", "ya", "ka", "mo", "ha", "ne", "yo", "na", "wa", "sa", "zo",
    "#sa nn", "#sa ma", "#ku nn", "#ti xya nn", "#ta ti",
    "*ba", "*te", "*ta", "da", "*na ga ra", "*na ke re ba",
    "ka ra", "ma de", "yo ri", "ho do", "da ke", "si ka", "ko so", "de mo", "na do", "no de", "no ni",
    "ke do", "ke re do", "ke re do mo", "ba ka ri", "*ta ri", "*ta ra", "na ra", "to ka", "xtu te", "de ha",
    "de su", "de si ta", "de si xyo u", "*ma su", "*ma si ta", "*ma se nn", "*ma si xyo u", "*ma se", "*ma si",
    "*na i", "*na ku", "*na ka xtu", "*na ke re", "*zu", "*nu",
    "*re ru", "*ra re ru", "*re", "*ra re", "*se ru", "*sa se ru", "*se", "*sa se",
    "*ta i", "*ta ku", "*ta ka xtu", "*yo u",
    "*i ru", "*i ta", "*i te", "*i ma", "*i na",
    "!su ru", "!si", "!su re", "!si ro", "!se yo",
    "so u", "ra si i", "mi ta i", "da xtu", "da ro u", "de si",
    "ku da sa i", "*te i ru", "*te i ta", "*te i ma su", "*te i ma si ta", "*te i ma se nn", "*te i na i",
    "*de i ru", "*de i ta", "*de i ma su", "*de i ma si ta", "*te mo", "*te ha", "*te ku da sa i", "*de ku da sa i",
    0
};

char const* const g_wcname[WC_MAX] = {
    "N", "K5", "G5", "S5", "T5", "N5", "B5", "M5", "R5", "W5", "U5", "L5", "C5", "KS", "SX", "ZX", "KY"
};

unsigned short const g_fwascii[95] = {
    0x8140, 0x8149, 0x8168, 0x8194, 0x8190, 0x8193, 0x8195, 0x8166,
    0x8169, 0x816A, 0x8196, 0x817B, 0x8143, 0x817C, 0x8144, 0x815E,
    0x824F, 0x8250, 0x8251, 0x8252, 0x8253, 0x8254, 0x8255, 0x8256,
    0x8257, 0x8258, 0x8146, 0x8147, 0x8183, 0x8181, 0x8184, 0x8148,
    0x8197, 0x8260, 0x8261, 0x8262, 0x8263, 0x8264, 0x8265, 0x8266,
    0x8267, 0x8268, 0x8269, 0x826A, 0x826B, 0x826C, 0x826D, 0x826E,
    0x826F, 0x8270, 0x8271, 0x8272, 0x8273, 0x8274, 0x8275, 0x8276,
    0x8277, 0x8278, 0x8279, 0x816D, 0x815F, 0x816E, 0x814F, 0x8151,
    0x814D, 0x8281, 0x8282, 0x8283, 0x8284, 0x8285, 0x8286, 0x8287,
    0x8288, 0x8289, 0x828A, 0x828B, 0x828C, 0x828D, 0x828E, 0x828F,
    0x8290, 0x8291, 0x8292, 0x8293, 0x8294, 0x8295, 0x8296, 0x8297,
    0x8298, 0x8299, 0x829A, 0x816F, 0x8162, 0x8170, 0x8160
};
