/// The numbering audit's committed list (`NumberingAuditTests`): every verse of the bundled
/// Synodal (`russyn`) and KJV (`kjv`) that has no counterpart in the other, and every verse that
/// two or more verses of the other map to, with the reason. Locations and reasons only, no text.
///
/// `direction` is the mapping, from → to. For `.noCounterpart` the location is a verse of the
/// `from` translation; for `.sharedByTwo` it is a verse of the `to` translation.
enum NumberingAuditList {
    enum Kind { case noCounterpart, sharedByTwo }

    struct Line {
        var direction: String
        var location: String
        var kind: Kind
        var reason: String

        init(_ direction: String, _ location: String, _ kind: Kind, _ reason: String) {
            self.direction = direction
            self.location = location
            self.kind = kind
            self.reason = reason
        }
    }

    static let lines: [Line] = [
        Line("russyn→kjv", "JOS 24:34", .noCounterpart, "Only in the Synodal: the KJV has no such verse (the Synodal's edition correction pairs it with nothing)."),
        Line("russyn→kjv", "JOS 24:35", .noCounterpart, "Only in the Synodal: the KJV has no such verse (the Synodal's edition correction pairs it with nothing)."),
        Line("russyn→kjv", "JOS 24:36", .noCounterpart, "Only in the Synodal: the KJV has no such verse (the Synodal's edition correction pairs it with nothing)."),
        Line("russyn→kjv", "PSA 2:0", .noCounterpart, "Title only in the Synodal."),
        Line("russyn→kjv", "PSA 90:0", .noCounterpart, "Title only in the Synodal."),
        Line("russyn→kjv", "PSA 92:0", .noCounterpart, "Title only in the Synodal."),
        Line("russyn→kjv", "PSA 93:0", .noCounterpart, "Title only in the Synodal."),
        Line("russyn→kjv", "PSA 94:0", .noCounterpart, "Title only in the Synodal."),
        Line("russyn→kjv", "PSA 95:0", .noCounterpart, "Title only in the Synodal."),
        Line("russyn→kjv", "PSA 96:0", .noCounterpart, "Title only in the Synodal."),
        Line("russyn→kjv", "PSA 98:0", .noCounterpart, "Title only in the Synodal."),
        Line("russyn→kjv", "PSA 105:0", .noCounterpart, "Title only in the Synodal; the KJV has its words at the start of its verse 1, not as a verse of their own."),
        Line("russyn→kjv", "PSA 106:0", .noCounterpart, "Title only in the Synodal."),
        Line("russyn→kjv", "PSA 110:0", .noCounterpart, "Title only in the Synodal; the KJV has its words at the start of its verse 1, not as a verse of their own."),
        Line("russyn→kjv", "PSA 111:0", .noCounterpart, "Title only in the Synodal; the KJV has its words at the start of its verse 1, not as a verse of their own."),
        Line("russyn→kjv", "PSA 112:0", .noCounterpart, "Title only in the Synodal; the KJV has its words at the start of its verse 1, not as a verse of their own."),
        Line("russyn→kjv", "PSA 113:0", .noCounterpart, "Title only in the Synodal."),
        Line("russyn→kjv", "PSA 114:0", .noCounterpart, "Title only in the Synodal."),
        Line("russyn→kjv", "PSA 115:0", .noCounterpart, "Title only in the Synodal."),
        Line("russyn→kjv", "PSA 116:0", .noCounterpart, "Title only in the Synodal."),
        Line("russyn→kjv", "PSA 117:0", .noCounterpart, "Title only in the Synodal."),
        Line("russyn→kjv", "PSA 118:0", .noCounterpart, "Title only in the Synodal."),
        Line("russyn→kjv", "PSA 134:0", .noCounterpart, "Title only in the Synodal; the KJV has its words at the start of its verse 1, not as a verse of their own."),
        Line("russyn→kjv", "PSA 135:0", .noCounterpart, "Title only in the Synodal."),
        Line("russyn→kjv", "PSA 136:0", .noCounterpart, "Title only in the Synodal."),
        Line("russyn→kjv", "PSA 145:0", .noCounterpart, "Title only in the Synodal; the KJV has its words at the start of its verse 1, not as a verse of their own."),
        Line("russyn→kjv", "PSA 146:0", .noCounterpart, "Title only in the Synodal; the KJV has its words at the start of its verse 1, not as a verse of their own."),
        Line("russyn→kjv", "PSA 147:0", .noCounterpart, "Title only in the Synodal."),
        Line("russyn→kjv", "PSA 148:0", .noCounterpart, "Title only in the Synodal; the KJV has its words at the start of its verse 1, not as a verse of their own."),
        Line("russyn→kjv", "PSA 149:0", .noCounterpart, "Title only in the Synodal; the KJV has its words at the start of its verse 1, not as a verse of their own."),
        Line("russyn→kjv", "PSA 150:0", .noCounterpart, "Title only in the Synodal; the KJV has its words at the start of its verse 1, not as a verse of their own."),
        Line("russyn→kjv", "PRO 4:28", .noCounterpart, "Only in the Synodal: the KJV has no such verse (the Synodal's edition correction pairs it with nothing)."),
        Line("russyn→kjv", "PRO 4:29", .noCounterpart, "Only in the Synodal: the KJV has no such verse (the Synodal's edition correction pairs it with nothing)."),
        Line("russyn→kjv", "PRO 13:14", .noCounterpart, "Only in the Synodal: the KJV has no such verse (the Synodal's edition correction pairs it with nothing)."),
        Line("russyn→kjv", "1SA 20:42", .sharedByTwo, "The KJV's 20:42 holds the Synodal's 20:42 and 20:43."),
        Line("russyn→kjv", "PSA 51:0", .sharedByTwo, "The KJV's title holds the Synodal's two title verses, 50:1 and 50:2."),
        Line("russyn→kjv", "PSA 52:0", .sharedByTwo, "The KJV's title holds the Synodal's two title verses, 51:1 and 51:2."),
        Line("russyn→kjv", "PSA 54:0", .sharedByTwo, "The KJV's title holds the Synodal's two title verses, 53:1 and 53:2."),
        Line("russyn→kjv", "PSA 60:0", .sharedByTwo, "The KJV's title holds the Synodal's two title verses, 59:1 and 59:2."),
        Line("russyn→kjv", "PSA 85:0", .sharedByTwo, "The KJV's title holds the Synodal's 84:0 and 84:1, over which the bundled Synodal splits its title."),
        Line("russyn→kjv", "3JN 1:14", .sharedByTwo, "The KJV's 14 holds the Synodal's 14 and 15 (the KJV's edition correction)."),
        Line("kjv→russyn", "SNG 1:1", .noCounterpart, "Title only in the KJV (its 1:1); the Synodal's 1:1 is the KJV's 1:2."),
        Line("kjv→russyn", "LEV 14:55", .sharedByTwo, "The Synodal's 14:55 holds the KJV's 14:55 and 14:56."),
        Line("kjv→russyn", "PSA 12:6", .sharedByTwo, "The Synodal's 12:6 holds the KJV's 13:5 and 13:6."),
        Line("kjv→russyn", "PSA 65:1", .sharedByTwo, "The Synodal's 65:1 holds the KJV's title 66:0 and 66:1."),
        Line("kjv→russyn", "PSA 86:2", .sharedByTwo, "The Synodal's 86:2 holds the KJV's 87:1 and 87:2."),
        Line("kjv→russyn", "PSA 89:6", .sharedByTwo, "The Synodal's 89:6 holds the KJV's 90:5 and 90:6."),
        Line("kjv→russyn", "ISA 3:19", .sharedByTwo, "The Synodal's 3:19 holds the KJV's 3:19 and 3:20."),
        Line("kjv→russyn", "ACT 19:40", .sharedByTwo, "The Synodal's 19:40 holds the KJV's 19:40 and 19:41."),
        Line("kjv→russyn", "2CO 11:32", .sharedByTwo, "The Synodal's 11:32 holds the KJV's 11:32 and 11:33."),
        Line("kjv→russyn", "2CO 13:12", .sharedByTwo, "The Synodal's 13:12 holds the KJV's 13:12 and 13:13."),
    ]
}
