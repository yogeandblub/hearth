import AuthenticationServices
import SwiftUI

/// The calendar at the top of Plan: connect Google Calendar (or a sample), see when it last synced, refresh, disconnect
struct CalendarCard: View {
    /// Onboarding keeps the connector actions without the longer explanation.
    var showsExplanation = true
    @Environment(AppStore.self) private var store
    @Environment(\.webAuthenticationSession) private var webAuth
    @State private var working = false
    @State private var error: String?
    @State private var openEvent: BusyBlock?

    var body: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: Space.l) {
                if let c = store.data.calendar { connected(c) } else { notConnected }
                if let error {
                    Label(error, systemImage: "exclamationmark.circle.fill")
                        .font(.hearthCaption).foregroundStyle(Color.hearthInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .sensoryFeedback(.success, trigger: store.data.calendar?.syncedAt)
        .sheet(item: $openEvent) { e in EventSheet(event: e).presentationDetents([.medium, .large]) }
    }

    /// The next few events, soonest first; each opens its detail sheet
    private func comingUp(_ c: CalendarSync) -> some View {
        let next = c.blocks.filter { $0.end > .now && $0.title != nil }.sorted { $0.start < $1.start }.prefix(6)
        return VStack(alignment: .leading, spacing: 0) {
            if !next.isEmpty { Text("COMING UP").font(.hearthData).padding(.bottom, Space.xs) }
            ForEach(Array(next)) { e in
                Button { openEvent = e } label: {
                    HStack(spacing: Space.m) {
                        let r = EventRead.read(e)
                        Image(systemName: r.out != nil ? "fork.knife" : r.potluck ? "takeoutbag.and.cup.and.straw.fill" : "calendar")
                            .font(.system(size: 16, weight: .semibold)).frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(e.title ?? "Busy").font(.hearthBody.weight(.semibold)).lineLimit(1)
                            // "Tue, Dec 22 · 5 PM": the date too, since the list runs into next week
                            Text(e.start.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()) + " · "
                                 + (e.allDay == true ? "All day" : e.start.formatted(.dateTime.hour().minute()).replacingOccurrences(of: ":00", with: "")))
                                .font(.hearthCaption)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold))
                    }
                    .padding(.vertical, Space.s)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .foregroundStyle(Color.hearthInk)
    }

    private var notConnected: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            Label("Your calendar", systemImage: "calendar").font(.hearthHeadline).foregroundStyle(Color.hearthInk)
            if showsExplanation {
                Text("Grandma reads your events (titles, times, places and descriptions) to plan around them: quick meals on busy days, nothing to cook when you're eating out, a dish for a potluck. They stay on your phone, and go to Grandma's chat when you talk to her.")
                    .font(.hearthBody).foregroundStyle(Color.hearthInk).fixedSize(horizontal: false, vertical: true)
            }
            // Labels stay on one line: side by side when they fit, stacked when they don't
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Space.m) { connectButtons }
                VStack(alignment: .leading, spacing: Space.m) { connectButtons }
            }
            .disabled(working)
        }
    }

    @ViewBuilder private var connectButtons: some View {
        if GoogleConfig.isSetUp {
            Button(working ? "Connecting…" : "Connect Google Calendar") { Task { await connectGoogle() } }
                .buttonStyle(.hearthPrimary).lineLimit(1).fixedSize()
            Button("Try a sample") { useSample() }.buttonStyle(.hearthQuiet).lineLimit(1).fixedSize()
        } else {
            Button("Use a sample calendar") { useSample() }.buttonStyle(.hearthPrimary).lineLimit(1).fixedSize()
        }
    }

    private func connected(_ c: CalendarSync) -> some View {
        let nights = BusyNights.nights(c.blocks)
        let thisWeek = nights[.this, default: []].filter { $0 >= Days.today }.count
        return VStack(alignment: .leading, spacing: Space.m) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Label(c.source == .google ? "Google Calendar" : "Sample calendar", systemImage: "calendar")
                        .font(.hearthHeadline)
                    Text(store.calendarNeedsReconnect ? "SIGNED OUT" : "SYNCED \(c.syncedAt.formatted(.relative(presentation: .named)).uppercased())")
                        .font(.hearthData)
                }
                .foregroundStyle(Color.hearthInk)
                Spacer()
                if c.source == .google && !store.calendarNeedsReconnect {
                    IconButton(systemImage: "arrow.clockwise", label: "Sync calendar now") { Task { await refresh() } }
                        .disabled(working)
                }
            }
            comingUp(c)
            ChipRow(chips: [
                Chip(text: "\(thisWeek) busy day\(thisWeek == 1 ? "" : "s") left this week", kind: .busy),
                Chip(text: "\(nights[.next, default: []].count) next week", kind: .busy),
            ])
            HStack(spacing: Space.m) {
                if store.calendarNeedsReconnect && GoogleConfig.isSetUp {
                    Button("Connect again") { Task { await connectGoogle() } }.buttonStyle(.hearthPrimary)
                } else if c.source == .sample && GoogleConfig.isSetUp {
                    Button("Connect Google Calendar") { Task { await connectGoogle() } }.buttonStyle(.hearthSecondary)
                }
                Button("Disconnect") { Task { await disconnect() } }.buttonStyle(.hearthQuiet)
            }
            .disabled(working)
        }
    }

    private func connectGoogle() async {
        working = true; error = nil
        defer { working = false }
        do {
            try await GoogleCalendar.connect(using: webAuth)
            let blocks = try await GoogleCalendar.fetchBusy()
            store.calendarNeedsReconnect = false
            withAnimation(.snappy) { store.syncCalendar(CalendarSync(source: .google, blocks: blocks, syncedAt: .now)) }
        } catch CalendarError.cancelled {
            // Closing the Google sheet is a choice, not an error
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func refresh() async {
        working = true; error = nil
        defer { working = false }
        do {
            let blocks = try await GoogleCalendar.fetchBusy()
            withAnimation(.snappy) { store.syncCalendar(CalendarSync(source: .google, blocks: blocks, syncedAt: .now)) }
        } catch CalendarError.signedOut {
            store.calendarNeedsReconnect = true
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func useSample() {
        error = nil
        withAnimation(.snappy) { store.syncCalendar(CalendarSync(source: .sample, blocks: GoogleCalendar.sampleBusy(), syncedAt: .now)) }
    }

    private func disconnect() async {
        working = true
        if store.data.calendar?.source == .google { await GoogleCalendar.disconnect() }
        store.calendarNeedsReconnect = false
        withAnimation(.snappy) { store.syncCalendar(nil) }
        working = false
    }
}
