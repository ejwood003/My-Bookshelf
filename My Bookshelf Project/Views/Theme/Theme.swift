import SwiftUI

/// Warm neutrals and muted earth tones so the book covers stay the brightest thing on screen.
enum Theme {
    // Surfaces: aged paper
    static let paper = Color(hex: 0xF6EFE3)
    static let paperDeep = Color(hex: 0xECE0CC)
    static let surface = Color(hex: 0xFFFCF6)
    static let surfaceSunk = Color(hex: 0xF2E9DA)

    // Ink
    static let ink = Color(hex: 0x2C241D)
    static let inkSoft = Color(hex: 0x5D5046)
    static let inkFaint = Color(hex: 0x8C7C6C)
    static let inkInverse = Color(hex: 0xFDF8F0)

    // Lines
    static let line = Color(hex: 0xE2D5C0)
    static let lineStrong = Color(hex: 0xD0BFA4)

    // Accents: deep russet for actions, olive and gold for support
    static let accent = Color(hex: 0x9A4B2C)
    static let accentSoft = Color(hex: 0xF4E2D7)
    static let olive = Color(hex: 0x5E7052)
    static let oliveSoft = Color(hex: 0xE6EBE0)
    static let gold = Color(hex: 0xB8863A)
    static let goldSoft = Color(hex: 0xF6EAD2)

    // The shelf itself
    static let shelfTop = Color(hex: 0xA3805F)
    static let shelfFace = Color(hex: 0x7D5C41)
    static let shelfEdge = Color(hex: 0x5A4029)
    /// The dark back panel inside the bookcase, so covers stand out against it.
    static let bookcaseBack = Color(hex: 0x3A2A1D)
    static let bookcaseBackDeep = Color(hex: 0x2A1E15)

    static let pageBackground = LinearGradient(
        colors: [paper, paperDeep],
        startPoint: .top,
        endPoint: .bottom
    )

    static let cardRadius: CGFloat = 22
    /// Keeps lines of text readable on iPad and in landscape.
    static let readableWidth: CGFloat = 960
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

extension Font {
    /// The serif used for titles, standing in for the web app's Fraunces.
    static func display(_ style: Font.TextStyle) -> Font {
        .system(style, design: .serif, weight: .semibold)
    }
}

extension ReadingStatus {
    /// One colour means one status everywhere: quiet while it waits, russet while it's open,
    /// gold once it's done.
    var tone: Color {
        switch self {
        case .wantToRead: Color(hex: 0xA4907A)
        case .currentlyReading: Theme.accent
        case .finished: Theme.gold
        }
    }
}

extension CoverPalette {
    var lightTone: Color {
        switch self {
        case .clay: Color(hex: 0xB4674A)
        case .sage: Color(hex: 0x86977A)
        case .indigo: Color(hex: 0x4E5F86)
        case .plum: Color(hex: 0x7B4C65)
        case .amber: Color(hex: 0xB9822F)
        case .teal: Color(hex: 0x4F8279)
        case .rust: Color(hex: 0xB45B33)
        case .slate: Color(hex: 0x6D7883)
        case .moss: Color(hex: 0x6D8154)
        case .cocoa: Color(hex: 0x8B6B50)
        case .sand: Color(hex: 0xA98F5F)
        case .ink: Color(hex: 0x4D4956)
        }
    }

    var darkTone: Color {
        switch self {
        case .clay: Color(hex: 0x833F29)
        case .sage: Color(hex: 0x566B4B)
        case .indigo: Color(hex: 0x2C3757)
        case .plum: Color(hex: 0x4D2C44)
        case .amber: Color(hex: 0x7F5315)
        case .teal: Color(hex: 0x2B544D)
        case .rust: Color(hex: 0x86381A)
        case .slate: Color(hex: 0x434D59)
        case .moss: Color(hex: 0x445333)
        case .cocoa: Color(hex: 0x5A4130)
        case .sand: Color(hex: 0x74603A)
        case .ink: Color(hex: 0x29262F)
        }
    }
}
