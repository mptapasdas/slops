import SwiftUI

enum SlopTheme {
    // Backgrounds
    static let bg          = Color(red: 0.09, green: 0.09, blue: 0.10)
    static let sidebar     = Color(red: 0.07, green: 0.07, blue: 0.08)
    static let surface     = Color(red: 0.14, green: 0.14, blue: 0.16)
    static let surfaceHigh = Color(red: 0.19, green: 0.19, blue: 0.22)
    static let border      = Color.white.opacity(0.07)

    // Accent
    static let accent      = Color(red: 1.0,  green: 0.78, blue: 0.35) // warm gold

    // Priority
    static let priorityHigh   = Color(red: 1.0,  green: 0.40, blue: 0.40) // coral
    static let priorityMedium = Color(red: 1.0,  green: 0.75, blue: 0.28) // amber
    static let priorityLow    = Color(red: 0.45, green: 0.72, blue: 1.0)  // sky

    // Text
    static let textPrimary   = Color.white
    static let textSecondary = Color.white.opacity(0.55)
    static let textTertiary  = Color.white.opacity(0.30)
    static let textDisabled  = Color.white.opacity(0.18)

    // Bucket accent colors
    static let bucketAlert    = Color(red: 1.0,  green: 0.55, blue: 0.2)
    static let bucketOverdue  = Color(red: 1.0,  green: 0.38, blue: 0.38)
    static let bucketToday    = Color(red: 1.0,  green: 0.82, blue: 0.30)
    static let bucketUpcoming = Color(red: 0.45, green: 0.72, blue: 1.0)
    static let bucketStale    = Color(red: 0.65, green: 0.55, blue: 1.0)
    static let bucketOther    = Color.white.opacity(0.35)
}

extension Priority {
    var color: Color {
        switch self {
        case .high:   return SlopTheme.priorityHigh
        case .medium: return SlopTheme.priorityMedium
        case .low:    return SlopTheme.priorityLow
        }
    }
}
