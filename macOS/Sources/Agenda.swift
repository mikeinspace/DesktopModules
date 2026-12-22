import EventKit
import SwiftUI

@MainActor
final class Agenda: ObservableObject {
    static let shared = Agenda()
    private let store = EKEventStore()
    @Published var events: [EKEvent] = []
    @Published var reminders: [EKReminder] = []
    @Published var issue = ""
    private var fetching = false
    private var lastRead = Date.distantPast

    func allowed(_ tasks: Bool) -> Bool {
        EKEventStore.authorizationStatus(for: tasks ? .reminder : .event) == .fullAccess
    }
    func connect(_ tasks: Bool, then: (() -> Void)? = nil) {
        NSApp.activate()
        Task {
            do {
                let granted =
                    try await (tasks ? store.requestFullAccessToReminders() : store.requestFullAccessToEvents())
                if granted {
                    issue = ""
                    refresh(tasks)
                    then?()
                } else {
                    issue = "Allow access in System Settings → Privacy & Security."
                }
            } catch { issue = error.localizedDescription }
        }
    }
    func refresh(_ tasks: Bool, force: Bool = true) {
        guard allowed(tasks) else {
            if tasks { reminders = [] } else { events = [] }
            return
        }
        if tasks {
            guard !fetching else { return }
            fetching = true
            let predicate = store.predicateForIncompleteReminders(
                withDueDateStarting: nil, ending: nil, calendars: nil)
            store.fetchReminders(matching: predicate) { [weak self] result in
                DispatchQueue.main.async {
                    self?.fetching = false
                    self?.reminders = (result ?? []).sorted {
                        ($0.dueDateComponents?.date ?? .distantFuture)
                            < ($1.dueDateComponents?.date ?? .distantFuture)
                    }
                }
            }
        } else {
            guard force || -lastRead.timeIntervalSinceNow >= 30 else { return }
            lastRead = Date()
            let query = store.predicateForEvents(
                withStart: lastRead, end: lastRead.addingTimeInterval(7 * 86400), calendars: nil)
            events = store.events(matching: query).filter { $0.status != .canceled && $0.endDate > Date() }.sorted
            { $0.startDate < $1.startDate }
        }
    }
    static func meeting(_ event: EKEvent) -> URL? {
        let text = [event.url?.absoluteString, event.location, event.notes].compactMap { $0 }.joined(
            separator: " ")
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        return detector?.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap(\.url).first {
            url in
            guard url.scheme == "https", let host = url.host?.lowercased() else { return false }
            return [
                "zoom.us", "meet.google.com", "teams.microsoft.com", "teams.live.com", "webex.com",
                "facetime.apple.com",
            ].contains { host == $0 || host.hasSuffix("." + $0) }
        }
    }
    func complete(_ reminder: EKReminder) {
        reminder.isCompleted = true
        do {
            try store.save(reminder, commit: true)
            reminders.removeAll { $0 === reminder }
        } catch {
            reminder.isCompleted = false
            issue = error.localizedDescription
        }
    }
    func quickAdd() {
        guard allowed(true) else {
            connect(true) { self.quickAdd() }
            return
        }
        guard let title = studioPrompt("New Reminder", placeholder: "What would you like to remember?"),
            !title.isEmpty
        else { return }
        guard let list = store.defaultCalendarForNewReminders() else {
            NSAlert(
                error: NSError(
                    domain: "Reminders", code: 1,
                    userInfo: [NSLocalizedDescriptionKey: "Set a default list in Reminders."])
            ).runModal()
            return
        }
        let task = EKReminder(eventStore: store)
        task.title = title
        task.calendar = list
        do {
            try store.save(task, commit: true)
            refresh(true)
        } catch { NSAlert(error: error).runModal() }
    }
}

@MainActor func studioPrompt(_ title: String, initial: String = "", placeholder: String = "") -> String? {
    NSApp.activate()
    let alert = NSAlert()
    alert.messageText = title
    let field = NSTextField(string: initial)
    field.frame.size = CGSize(width: 320, height: 24)
    field.placeholderString = placeholder
    alert.accessoryView = field
    alert.window.initialFirstResponder = field
    alert.addButton(withTitle: "Save")
    alert.addButton(withTitle: "Cancel")
    guard alert.runModal() == .alertFirstButtonReturn else { return nil }
    return field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
}

struct AgendaCard: View {
    @Environment(\.macAccent) private var macAccent
    @Environment(\.themeCraft) private var craft
    @ObservedObject private var agenda = Agenda.shared
    let tasks: Bool
    let now: Date
    let keepOpen: () -> Void
    private var departure: EKEvent? {
        guard craft == .departures, !tasks, agenda.allowed(false) else { return nil }
        return DepartureBoard.next(in: agenda.events, after: now)
    }
    var body: some View {
        HStack(spacing: 9) {
            if !tasks, departure == nil {
                if let craft, craft.isRetro {
                    CraftDay(craft: craft, date: now).frame(width: 50)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(now.formatted(date: .complete, time: .omitted))
                } else { VStack(spacing: 0) {
                    Text(now, format: .dateTime.weekday(.abbreviated))
                        .cardFont(size: 11, weight: .bold).textCase(.uppercase)
                    if craft == .riso {
                        RisoDay(day: now.formatted(.dateTime.day()))
                    } else {
                        Text(now, format: .dateTime.day())
                            .cardFont(size: 34, weight: .bold, design: .serif)
                    }
                    Text(now, format: .dateTime.month(.abbreviated))
                        .cardFont(size: 11, weight: .semibold).textCase(.uppercase)
                }
                .foregroundStyle(macAccent ?? (CardArtwork.stationery(.calendar) ? CardArtwork.color(0xb42a2e) : .white))
                .frame(width: craft == .riso ? 58 : 50)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(now.formatted(date: .complete, time: .omitted)) }
                Rectangle().fill(.primary.opacity(0.16)).frame(width: 1, height: 72)
            }
            entries.frame(maxWidth: .infinity, alignment: tasks ? .leading : .center)
                .padding(.top, tasks ? 0 : 5)
        }
        .buttonStyle(.plain)
        .task(id: Int(now.timeIntervalSince1970) / 30) { agenda.refresh(tasks) }
    }

    private func ruledRow<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(.horizontal, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 20, alignment: .center)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) {
                if macAccent == nil && CardArtwork.stationery(.reminders) {
                    Rectangle().fill(CardArtwork.color(0xb84059).opacity(0.23)).frame(height: 1)
                        .allowsHitTesting(false)
                }
            }
    }

    private var entries: some View {
        VStack(alignment: .leading, spacing: tasks && agenda.allowed(true) ? 0 : 5) {
            if !agenda.allowed(tasks) {
                Button {
                    keepOpen()
                    agenda.connect(tasks)
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: tasks ? "checklist" : "calendar.badge.plus")
                            .font(.system(size: 22, weight: .medium))
                        Text(tasks ? "Connect Reminders" : "Connect Calendar")
                            .cardFont(size: 12, weight: .semibold, design: .rounded)
                    }.frame(maxWidth: .infinity).contentShape(Rectangle())
                }.foregroundStyle(.tint)
                if !agenda.issue.isEmpty { Text(agenda.issue).cardFont(.caption2, size: 10).padding(.horizontal, 5) }
            } else if tasks {
                Button {
                    keepOpen()
                    agenda.quickAdd()
                } label: {
                    ruledRow {
                        HStack(spacing: 6) {
                            Image(systemName: "plus.circle.fill").frame(width: 13)
                            Text("New reminder")
                        }
                    }
                }.foregroundStyle(.tint)
                .overlay(alignment: .top) {
                    if macAccent == nil && CardArtwork.stationery(.reminders) {
                        Rectangle().fill(CardArtwork.color(0xb84059).opacity(0.23)).frame(height: 1)
                            .allowsHitTesting(false)
                    }
                }
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if agenda.reminders.isEmpty {
                            ruledRow { Text("All caught up").foregroundStyle(.secondary) }
                        }
                        ForEach(agenda.reminders, id: \.calendarItemIdentifier) { item in
                            Button {
                                agenda.complete(item)
                            } label: {
                                ruledRow {
                                    HStack(spacing: 6) {
                                        Image(systemName: "circle").foregroundStyle(.tint).frame(width: 13)
                                        Text(item.title ?? "Reminder").lineLimit(1)
                                    }
                                }
                            }.disabled(!item.calendar.allowsContentModifications)
                        }
                        ForEach(0..<max(0, 4 - max(1, agenda.reminders.count)), id: \.self) { _ in
                            ruledRow { Color.clear }.accessibilityHidden(true)
                        }
                    }
                }
            } else if agenda.events.isEmpty {
                Text("No events in the next week").foregroundStyle(.secondary)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        let departure = departure
                        if let departure {
                            NextDeparture(title: departure.title ?? "Event", start: departure.startDate, now: now,
                                          meeting: Agenda.meeting(departure))
                        }
                        ForEach(Array(agenda.events.filter { $0 !== departure }.prefix(20).enumerated()), id: \.offset) { _, event in
                            HStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 2)
                                    .fill((event.calendar?.cgColor).map { Color(cgColor: $0) } ?? .blue)
                                    .frame(width: 3, height: 26)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(event.title ?? "Event").lineLimit(1).fontWeight(.semibold)
                                    if event.isAllDay {
                                        Text(event.startDate, style: .date).foregroundStyle(.secondary).font(
                                            .caption2)
                                    } else if event.startDate.timeIntervalSince(now) < 3600 {
                                        let countdown = Text(
                                            event.startDate > now
                                                ? "in \(Int(ceil(event.startDate.timeIntervalSince(now)/60)))m"
                                                : "Now"
                                        ).foregroundStyle(.tint)
                                        // Narrow cards keep the countdown and Join, and drop the time.
                                        ViewThatFits(in: .horizontal) {
                                            HStack(spacing: 5) {
                                                Text(event.startDate, style: .time).fixedSize()
                                                countdown.fixedSize()
                                            }
                                            countdown.lineLimit(1)
                                        }.cardFont(.caption2, size: 10)
                                    } else {
                                        Text(Self.startLabel(event.startDate, now: now))
                                            .foregroundStyle(.secondary).cardFont(.caption2, size: 10).lineLimit(1)
                                    }
                                }
                                Spacer(minLength: 0)
                                if let url = Agenda.meeting(event) {
                                    Button("Join") { NSWorkspace.shared.open(url) }.foregroundStyle(.tint).fixedSize().layoutPriority(1).help(
                                        url.absoluteString)
                                }
                            }
                        }
                    }.padding(.bottom, 8)
                }
                // Fade the last row instead of slicing through its text.
                .mask {
                    VStack(spacing: 0) {
                        Color.black
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 12)
                    }
                }
            }
        }
    }

    /// The day is only worth its space when the event isn't today.
    static func startLabel(_ start: Date, now: Date, calendar: Calendar = .current) -> String {
        let time = start.formatted(date: .omitted, time: .shortened)
        if calendar.isDate(start, inSameDayAs: now) { return time }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now), calendar.isDate(start, inSameDayAs: tomorrow) {
            return "Tomorrow, " + time
        }
        return start.formatted(.dateTime.weekday(.abbreviated).day()) + ", " + time
    }
}
