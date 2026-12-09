import SwiftUI

struct DailyDateNavigator: View {
    @Binding var selection: Date
    let today: Date
    let calendar: Calendar

    @ScaledMetric(relativeTo: .body) private var dayWidth = 44.0
    @State private var showingCalendar = false

    private var selectedDay: Date { calendar.startOfDay(for: selection) }
    private var currentDay: Date { calendar.startOfDay(for: today) }

    private var days: [Date] {
        let start = calendar.dateInterval(of: .weekOfYear, for: selectedDay)?.start ?? selectedDay
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    private var hasNextWeek: Bool {
        guard let weekEnd = calendar.dateInterval(of: .weekOfYear, for: selectedDay)?.end else { return false }
        return weekEnd <= currentDay
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    calendarButton.fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 0)
                    weekControls.fixedSize(horizontal: true, vertical: false)
                }
                VStack(alignment: .leading, spacing: 2) {
                    calendarButton
                    weekControls
                }
            }

            ViewThatFits(in: .horizontal) {
                weekStrip(scrollable: false)
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) {
                        weekStrip(scrollable: true)
                    }
                    .scrollIndicators(.hidden)
                    .onAppear { proxy.scrollTo(selectedDay, anchor: .center) }
                    .onChange(of: selectedDay) { _, day in proxy.scrollTo(day, anchor: .center) }
                }
            }
        }
        .padding(8)
        .background(.background, in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tracking date")
        .sheet(isPresented: $showingCalendar) {
            NavigationStack {
                ScrollView {
                    DatePicker("Tracking date", selection: $selection, in: ...currentDay, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .labelsHidden()
                        .accessibilityIdentifier("daily-date-month-picker")
                        .environment(\.calendar, calendar)
                        .padding()
                }
                .navigationTitle("Choose a date")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showingCalendar = false }
                    }
                }
            }
        }
    }

    private var calendarButton: some View {
        Button {
            showingCalendar = true
        } label: {
            HStack(spacing: 6) {
                Text(selectedDay, format: .dateTime.month(.wide).year())
                    .font(.subheadline.weight(.semibold))
                Image(systemName: "calendar")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 4)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open month calendar")
        .accessibilityValue(Text(selectedDay, format: .dateTime.month(.wide).year()))
        .accessibilityIdentifier("daily-date-calendar")
    }

    private var weekControls: some View {
        HStack(spacing: 0) {
            if selectedDay != currentDay {
                Button {
                    selection = currentDay
                } label: {
                    Text("Today")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 4)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("daily-date-today")
            }
            weekButton("Previous week", symbol: "chevron.left", offset: -7, identifier: "daily-date-previous-week")
            weekButton("Next week", symbol: "chevron.right", offset: 7, identifier: "daily-date-next-week")
                .disabled(!hasNextWeek)
        }
    }

    private func weekButton(_ label: String, symbol: String, offset: Int, identifier: String) -> some View {
        Button {
            guard let day = calendar.date(byAdding: .day, value: offset, to: selectedDay) else { return }
            selection = min(day, currentDay)
        } label: {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }

    private func weekStrip(scrollable: Bool) -> some View {
        let width = max(44, dayWidth)
        return HStack(spacing: 2) {
            ForEach(days, id: \.self) { day in
                dayButton(day)
                    .frame(minWidth: width)
                    .frame(maxWidth: scrollable ? width : .infinity)
                    .id(day)
            }
        }
    }

    private func dayButton(_ day: Date) -> some View {
        let selected = calendar.isDate(day, inSameDayAs: selectedDay)
        let isToday = calendar.isDate(day, inSameDayAs: currentDay)
        let accent = Color("AccentColor")
        let parts = calendar.dateComponents([.year, .month, .day], from: day)
        return Button {
            selection = day
        } label: {
            VStack(spacing: 2) {
                Text(day, format: .dateTime.weekday(.narrow))
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                Text(day, format: .dateTime.day())
                    .font(.subheadline.weight(selected ? .bold : .medium).monospacedDigit())
                    .foregroundStyle(selected ? accent : .primary)
                Circle()
                    .fill(isToday ? accent : .clear)
                    .frame(width: 3, height: 3)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(selected ? accent.opacity(0.15) : .clear, in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(day > currentDay)
        .accessibilityLabel(Text(day, format: .dateTime.weekday(.wide).month(.wide).day().year()))
        .accessibilityValue(isToday ? "Today" : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("daily-date-day-\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)")
    }
}
