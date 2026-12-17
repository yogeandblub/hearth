import CoreLocation
import MapKit
import SwiftUI

/**
 * Where the household shops. Grandma asks for their location (or an address) and finds grocery stores
 * nearby with Apple Maps; they pick one, or several if they like chasing deals at different stores.
 * Coupons then come from those stores (`Catalog.deals`), and with more than one, the List groups the
 * groceries by the store to buy them at. Only the picked stores' names and addresses are saved, on the
 * phone; the location itself isn't kept.
 */
struct StoresScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var picked: [GroceryStore] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xxl) {
                    HStack(alignment: .top, spacing: Space.m) {
                        GrandmaView().frame(width: 40)
                        Text(StoreFinder.why).font(.hearthBody)
                    }
                    StoreFinder(picked: $picked)
                }
                .foregroundStyle(Color.hearthInk)
                .padding(.horizontal, Metrics.gutter)
                .padding(.vertical, Space.l)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(Color.hearthBackground)
            .navigationTitle("Your stores")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.tint(Color.hearthInk) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { store.setStores(picked); dismiss() }
                        .fontWeight(.semibold).tint(Color.hearthInk).disabled(picked.isEmpty)
                }
            }
            .onAppear { picked = store.data.stores ?? [] }
        }
    }
}

/// Use my location or an address, then the grocery stores nearby to pick from. Shared by onboarding and
/// the Your stores sheet; the caller decides when the picks are saved.
struct StoreFinder: View {
    @Environment(AppStore.self) private var store
    @Binding var picked: [GroceryStore]
    @State private var address = ""
    @State private var found: [GroceryStore] = []
    @State private var several = false
    @State private var searching = false
    @State private var problem: String?
    @State private var near: String? // where the search was centred, said back so it's clear it used their location
    @State private var locator = Locator()

    /// Why Grandma asks, said wherever she asks
    static let why = "To clip coupons for you, I need to know which grocery stores you shop at. Share where you are, or type an address, and I'll find the ones nearby."

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xxl) {
            VStack(alignment: .leading, spacing: Space.m) {
                Button { Task { await searchHere() } } label: {
                    Label("Use my location", systemImage: "location.fill")
                }
                .buttonStyle(HearthButtonStyle(kind: .primary, fullWidth: true))
                HStack(spacing: Space.m) {
                    TextField("Or type an address or town", text: $address)
                        .textContentType(.fullStreetAddress)
                        .submitLabel(.search)
                        .onSubmit { Task { await searchAddress() } }
                        .padding(.horizontal, Space.l).frame(minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous).fill(Color.hearthCard))
                    Button("Search") { Task { await searchAddress() } }
                        .buttonStyle(.hearthSecondary)
                        .disabled(address.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                if let problem { Text(problem).font(.hearthCaption) }
            }

            if searching {
                ProgressView().frame(maxWidth: .infinity)
            } else if !found.isEmpty {
                VStack(alignment: .leading, spacing: Space.m) {
                    Toggle(isOn: $several.animation(.snappy)) {
                        Text("I shop at more than one store").font(.hearthHeadline)
                    }
                    .tint(Color.hearthAction)
                    .onChange(of: several) { if !several, picked.count > 1 { picked = [picked[0]] } }
                    if let near { Label("Stores near \(near)", systemImage: "location.fill").font(.hearthHeadline) }
                    Text(several ? "Pick every store you like. I'll tell you which one has the deal for each item."
                                 : "Pick the one you go to most. I'll find its coupons.")
                        .font(.hearthCaption)
                    CardSurface {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(found) { s in
                                storeRow(s)
                                if s.id != found.last?.id { Divider().overlay(Color.hearthLine) }
                            }
                        }
                    }
                }
            } else if !picked.isEmpty {
                VStack(alignment: .leading, spacing: Space.s) {
                    Text("YOU SHOP AT").font(.hearthData)
                    ForEach(picked) { s in Text(s.name).font(.hearthHeadline) }
                }
            }
        }
        .foregroundStyle(Color.hearthInk)
        .onAppear {
            several = picked.count > 1
            if let a = DebugLaunch.value("storesNear"), found.isEmpty { address = a; Task { await searchAddress() } }
        }
    }

    private func storeRow(_ s: GroceryStore) -> some View {
        let on = picked.contains(s)
        return Button {
            withAnimation(.snappy) {
                if on { picked.removeAll { $0 == s } }
                else if several { picked.append(s) }
                else { picked = [s] }
            }
        } label: {
            HStack(spacing: Space.m) {
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 24, weight: .semibold))
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.name).font(.hearthHeadline)
                    Text([s.distance.map(Self.distance), s.address].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.hearthCaption).lineLimit(1)
                }
                Spacer(minLength: 0)
                if on, several, picked.first == s { Chip(text: "Main store", kind: .neutral) }
            }
            .padding(.vertical, Space.s)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // iOS 26 replaced placemarks on map items; iOS 18 still needs them
    private static func location(of item: MKMapItem) -> CLLocation? {
        if #available(iOS 26, *) { return item.location }
        return item.placemark.location
    }
    private static func street(of item: MKMapItem) -> String {
        if #available(iOS 26, *) { return item.address?.shortAddress ?? "" }
        let p = item.placemark
        return [[p.subThoroughfare, p.thoroughfare].compactMap { $0 }.joined(separator: " "), p.locality ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// "Trader Joe’s" and "Trader Joe's #123" are one chain
    private static func chain(_ name: String) -> String {
        name.lowercased().replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: #"\s*#?\d+$"#, with: "", options: .regularExpression)
            .filter { $0.isLetter || $0 == " " }.trimmingCharacters(in: .whitespaces)
    }

    /// "Mission District, San Francisco" for where a location reading landed
    private static func placeName(_ location: CLLocation) async -> String? {
        guard let p = try? await CLGeocoder().reverseGeocodeLocation(location).first else { return nil }
        let name = [p.subLocality, p.locality].compactMap { $0 }.joined(separator: ", ")
        return name.isEmpty ? nil : name
    }

    /// "0.4 mi" or "0.7 km": one unit, one decimal, never yards
    private static func distance(_ metres: Double) -> String {
        let us = Locale.current.measurementSystem == .us
        let value = us ? metres / 1609.344 : metres / 1000
        return String(format: "%.1f %@", value, us ? "mi" : "km")
    }

    // MARK: Finding stores

    private func searchHere() async {
        problem = nil
        searching = true
        defer { searching = false }
        guard let here = await locator.current() else {
            problem = "I couldn't get your location. Check that Kitchenfolk may use it in Settings, or type an address or town instead."
            return
        }
        near = await Self.placeName(here) ?? "you"
        await search(near: here)
    }

    private func searchAddress() async {
        let text = address.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        problem = nil
        searching = true
        defer { searching = false }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = text
        guard let place = try? await MKLocalSearch(request: request).start().mapItems.first else {
            problem = "I couldn't find that place. Try a street and town, or a ZIP code."
            return
        }
        guard let location = Self.location(of: place) else { problem = "I couldn't find that place. Try a street and town, or a ZIP code."; return }
        near = text
        await search(near: location)
    }

    private func search(near here: CLLocation) async {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = "grocery store"
        request.resultTypes = .pointOfInterest
        request.pointOfInterestFilter = MKPointOfInterestFilter(including: [.foodMarket, .store])
        request.region = MKCoordinateRegion(center: here.coordinate, latitudinalMeters: 8000, longitudinalMeters: 8000)
        let items = (try? await MKLocalSearch(request: request).start().mapItems) ?? []
        let all = items.compactMap { item -> GroceryStore? in
            guard let name = item.name else { return nil }
            return GroceryStore(name: name, address: Self.street(of: item), distance: Self.location(of: item)?.distance(from: here))
        }
        .sorted { ($0.distance ?? 0) < ($1.distance ?? 0) }
        // Each chain once, the nearest branch: people shop at "Trader Joe's", not at two of them
        var chains = Set<String>()
        found = all.filter { chains.insert(Self.chain($0.name)).inserted }.prefix(10).map { $0 }
        // Keep what they had picked at the top, so changing stores doesn't lose them
        found = picked + found.filter { f in !picked.contains { Self.chain($0.name) == Self.chain(f.name) } }
        if found.isEmpty { problem = "I couldn't find grocery stores there. Try a nearby town." }
    }
}

/// One location reading, when the household asks ("Use my location"). Asks permission the first time.
@MainActor
final class Locator: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<CLLocation?, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func current() async -> CLLocation? {
        switch manager.authorizationStatus {
        case .denied, .restricted: return nil
        default: break
        }
        return await withCheckedContinuation { c in
            waiting?.resume(returning: nil)
            waiting = c
            if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
            else { manager.requestLocation() }
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        let status = m.authorizationStatus
        Task { @MainActor in
            guard waiting != nil else { return }
            switch status {
            case .authorizedWhenInUse, .authorizedAlways: manager.requestLocation()
            case .denied, .restricted: finish(nil)
            default: break
            }
        }
    }
    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let last = locations.last
        Task { @MainActor in finish(last) }
    }
    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in finish(nil) }
    }
    private func finish(_ location: CLLocation?) {
        waiting?.resume(returning: location)
        waiting = nil
    }
}
