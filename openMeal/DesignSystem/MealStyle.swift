import SwiftUI

@MainActor enum MealStyle {
    static var accent: Color { Color("AccentColor") }
    static let compactSpacing: CGFloat = 8
    static let rowSpacing: CGFloat = 12
    static let sectionSpacing: CGFloat = 16
    static let largeSpacing: CGFloat = 24
    static let minimumControlSize: CGFloat = 44
    static let thumbnailRadius: CGFloat = 8
}
