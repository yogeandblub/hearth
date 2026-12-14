import AuthenticationServices
import SwiftUI

/// The calendar at the top of Plan: connect Google Calendar (or a sample), see when it last synced, refresh, disconnect
struct CalendarCard: View {
    @Environment(AppStore.self) private var store
    @Environment(\.webAuthenticationSession) private var webAuth
    @State private var working = false
    @State private var error: String?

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
    }

    private var notConnected: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            Label("Your calendar", systemImage: "calendar").font(.hearthHeadline).foregroundStyle(Color.hearthInk)
            Text("Grandma reads when you're busy, never what the events are, and plans quick dinners on those nights.")
                .font(.hearthBody).foregroundStyle(Color.hearthInk).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Space.m) {
                if GoogleConfig.isSetUp {
                    Button(working ? "Connecting…" : "Connect Google Calendar") { Task { await connectGoogle() } }
                        .buttonStyle(.hearthPrimary)
                    Button("Try a sample") { useSample() }.buttonStyle(.hearthQuiet)
                } else {
                    Button("Use a sample calendar") { useSample() }.buttonStyle(.hearthPrimary)
                }
            }
            .disabled(working)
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
            ChipRow(chips: [
                Chip(text: "\(thisWeek) busy night\(thisWeek == 1 ? "" : "s") left this week", kind: .busy),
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
