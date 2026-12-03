import SwiftUI
import OpenMealCore

enum FriendlyFormat {
    static func shifting(_ date: Date, days: Int, zone: String) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone) ?? .current
        return calendar.date(byAdding: .day, value: days, to: date) ?? date
    }

    static func date(_ date: Date, zone: String) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = TimeZone(identifier: zone) ?? .current
        formatter.setLocalizedDateFormatFromTemplate("EEE d MMM yyyy")
        return formatter.string(from: date)
    }

    static func dayLabel(_ day: String, zone: String, relativeTo: Date = .now) -> String {
        guard let instant = try? DateRules.instant(date: day, time: "12:00", timeZone: zone) else { return day }
        let description = date(instant, zone: zone)
        if day == Format.date(relativeTo, zone: zone) { return "Today · " + description }
        if day == Format.date(shifting(relativeTo, days: -1, zone: zone), zone: zone) { return "Yesterday · " + description }
        return description
    }

    static func nutrition(_ estimate: NutritionEstimate) -> String {
        let calories = estimate.values.calories ?? estimate.knownValues?.calories
        let protein = estimate.values.protein ?? estimate.knownValues?.protein
        let energy = calories.map { Format.number($0) + " kcal" } ?? "Calories unknown"
        let proteinText = protein.map { Format.number($0) + " g protein" } ?? "Protein unknown"
        let qualifier = [estimate.hasEstimates ? "Estimated" : nil, estimate.hasCompleteMacros ? nil : "partial nutrition"].compactMap { $0 }.joined(separator: " · ")
        return [energy, proteinText, qualifier.isEmpty ? nil : qualifier].compactMap { $0 }.joined(separator: " · ")
    }
}

struct MealNutritionLine: View {
    let estimate: NutritionEstimate
    var body: some View {
        Text(FriendlyFormat.nutrition(estimate)).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }
}

struct EatenDatePicker: View {
    @Environment(\.dynamicTypeSize) private var textSize
    @Binding var selection: Date
    let timeZone: String
    var plannedDate: String? = nil
    @State private var showCalendar = false
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(FriendlyFormat.dayLabel(Format.date(selection, zone: timeZone), zone: timeZone))
                .font(.headline).accessibilityIdentifier("selected-consumed-date")
                .accessibilityValue(Format.date(selection, zone: timeZone))
            Group {
                if textSize.isAccessibilitySize { VStack(alignment: .leading, spacing: 8) { shortcuts } }
                else {
                    ViewThatFits(in: .horizontal) {
                        HStack { shortcuts }
                        VStack(alignment: .leading) { shortcuts }
                    }
                }
            }.buttonStyle(.bordered)
            Button(showCalendar ? "Hide calendar" : "Choose another date", systemImage: "calendar") { showCalendar.toggle() }
                .buttonStyle(.borderless).fixedSize(horizontal: false, vertical: true).frame(minHeight: 44).accessibilityIdentifier("choose-consumed-date")
            if showCalendar {
                DatePicker("Date eaten", selection: $selection, displayedComponents: .date)
                    .datePickerStyle(.graphical).accessibilityIdentifier("edit-consumed-date")
            }
        }.environment(\.timeZone, TimeZone(identifier: timeZone) ?? .current)
    }
    @ViewBuilder private var shortcuts: some View {
        Button("Today") { selection = .now }.fixedSize(horizontal: false, vertical: true).frame(minHeight: 44).accessibilityIdentifier("consumed-date-today")
        Button("Yesterday") { selection = FriendlyFormat.shifting(.now, days: -1, zone: timeZone) }.fixedSize(horizontal: false, vertical: true).frame(minHeight: 44).accessibilityIdentifier("consumed-date-yesterday")
        if let plannedDate, let date = try? DateRules.instant(date: plannedDate, time: "12:00", timeZone: timeZone) {
            Button("Planned · " + FriendlyFormat.date(date, zone: timeZone)) { selection = date }.fixedSize(horizontal: false, vertical: true).frame(minHeight: 44).accessibilityIdentifier("use-planned-consumption-date")
        }
    }
}

struct DayPicker: View {
    @Environment(\.dynamicTypeSize) private var textSize
    @Binding var selection: Date
    let timeZone: String
    var onToday: (() -> Void)? = nil
    @State private var showCalendar = false
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button { selection = FriendlyFormat.shifting(selection, days: -1, zone: timeZone) } label: { Image(systemName: "chevron.left").frame(minWidth: 44, minHeight: 44) }
                    .accessibilityLabel("Previous day").accessibilityIdentifier("previous-day")
                Text(FriendlyFormat.dayLabel(Format.date(selection, zone: timeZone), zone: timeZone)).font(.headline).frame(maxWidth: .infinity, alignment: .center)
                Button { selection = FriendlyFormat.shifting(selection, days: 1, zone: timeZone) } label: { Image(systemName: "chevron.right").frame(minWidth: 44, minHeight: 44) }
                    .accessibilityLabel("Next day").accessibilityIdentifier("next-day")
            }
            if textSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) { todayControl; calendarControl }
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack { todayControl; Spacer(); calendarControl }
            }
            if showCalendar { DatePicker("Day", selection: $selection, displayedComponents: .date).datePickerStyle(.graphical).accessibilityIdentifier("browse-day-calendar") }
        }.buttonStyle(.borderless).environment(\.timeZone, TimeZone(identifier: timeZone) ?? .current)
    }
    private var todayControl: some View {
        Button("Today") { if let onToday { onToday() } else { selection = .now } }
            .frame(minHeight: 44).accessibilityIdentifier("jump-to-today")
    }
    private var calendarControl: some View {
        Button("Choose day", systemImage: "calendar") { showCalendar.toggle() }
            .fixedSize(horizontal: false, vertical: true).frame(minHeight: 44)
    }
}
