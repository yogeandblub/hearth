import SwiftUI

/**
 * Three quick questions: who's eating, which meals, which nights are busy. Everything else Grandma learns
 * in chat. Shown on first launch, and again from Your kitchen to change the answers.
 */
struct OnboardingScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var onFinish: () -> Void = {}

    @State private var p = Profile(people: 2, meals: [.dinner], likes: [], avoid: [], busyDays: [], busyMinutes: 30, ratings: [:], budget: 100, notes: [])
    @State private var step = 0
    @State private var planning = false
    private let questions = ["Who are you cooking for?", "Which meals should I plan?", "Which nights are busy?"]

    var body: some View {
        ZStack {
            Color.hearthBackground.ignoresSafeArea()
            if planning { planningView } else { questionsView }
        }
        .foregroundStyle(Color.hearthInk)
        .onAppear { if let existing = store.profile { p = existing } }
    }

    private var questionsView: some View {
        VStack(alignment: .leading, spacing: Space.xxl) {
            HStack {
                GrandmaView().frame(width: 52)
                Spacer()
                HStack(spacing: 6) {
                    ForEach(0..<questions.count, id: \.self) { i in
                        Capsule().fill(i <= step ? Color.hearthAction : Color.lilac).frame(width: i == step ? 28 : 10, height: 10)
                    }
                }
                .animation(.snappy, value: step)
                .accessibilityLabel("Question \(step + 1) of \(questions.count)")
            }
            Text(questions[step]).font(.hearthHero).fixedSize(horizontal: false, vertical: true)
                .id(step).transition(.push(from: .trailing))
            ScrollView { choices.padding(.vertical, Space.xs) }
            HStack {
                if step > 0 { Button("Back") { withAnimation(.snappy) { step -= 1 } }.buttonStyle(.hearthQuiet) }
                Spacer()
                Button(step == questions.count - 1 ? "Plan my week" : "Next") {
                    if step == questions.count - 1 { finish(p) } else { withAnimation(.snappy) { step += 1 } }
                }
                .buttonStyle(.hearthPrimary)
                .disabled(step == 1 && p.meals.isEmpty)
            }
            if store.profile == nil {
                Button("Use a sample household") { finish(Catalog.sampleProfile) }
                    .buttonStyle(.hearthQuiet).frame(maxWidth: .infinity)
            }
        }
        .padding(Metrics.gutter)
    }

    @ViewBuilder private var choices: some View {
        let grid = [GridItem(.flexible(), spacing: Space.m), GridItem(.flexible(), spacing: Space.m)]
        switch step {
        case 0:
            LazyVGrid(columns: grid, spacing: Space.m) {
                ForEach(1...6, id: \.self) { n in
                    choice(on: p.people == n, big: "\(n)", label: n == 1 ? "Just me" : n == 6 ? "6 or more" : "\(n) people") { p.people = n }
                }
            }
        case 1:
            VStack(spacing: Space.m) {
                ForEach(Slot.allCases) { s in
                    choice(on: p.meals.contains(s), big: nil, label: s.rawValue, symbol: s.symbol) {
                        if let i = p.meals.firstIndex(of: s) { p.meals.remove(at: i) } else { p.meals.append(s) }
                    }
                }
            }
        default:
            LazyVGrid(columns: grid, spacing: Space.m) {
                ForEach(0..<7, id: \.self) { d in
                    choice(on: p.busyDays.contains(d), big: Days.short[d], label: p.busyDays.contains(d) ? "Busy every week" : "Normal") {
                        if let i = p.busyDays.firstIndex(of: d) { p.busyDays.remove(at: i) } else { p.busyDays.append(d) }
                    }
                }
            }
        }
    }

    private func choice(on: Bool, big: String?, label: String, symbol: String? = nil, action: @escaping () -> Void) -> some View {
        Button { withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { action() } } label: {
            HStack(spacing: Space.m) {
                if let symbol { Image(systemName: symbol).font(.system(size: 20, weight: .semibold)) }
                VStack(alignment: .leading, spacing: Space.xs) {
                    if let big { Text(big).font(.hearthNumber) }
                    Text(label.uppercased()).font(.hearthData)
                }
                Spacer()
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 22, weight: .semibold))
            }
            .padding(Space.l)
            .foregroundStyle(on ? Color.hearthOnAction : Color.hearthInk)
            .background(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous).fill(on ? Color.hearthAction : Color.hearthCard))
            .softShadow(on ? 0.4 : 0.6)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: on)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var planningView: some View {
        VStack(spacing: Space.xl) {
            GrandmaView().frame(width: 120)
            Text("Planning your week").font(.hearthTitle)
            ProgressView().tint(Palette.indigo)
        }
        .transition(.opacity)
    }

    private func finish(_ profile: Profile) {
        withAnimation { planning = true }
        Task {
            // A short "Grandma at work" moment, skipped when the user prefers less motion
            if !reduceMotion { try? await Task.sleep(for: .seconds(1.6)) }
            store.finishOnboarding(profile)
            onFinish()
        }
    }
}
