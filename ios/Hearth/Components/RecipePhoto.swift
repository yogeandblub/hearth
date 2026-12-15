import PhotosUI
import SwiftUI

/// Where a recipe's picture comes from
enum PhotoSource: Equatable {
    /// A photo the user added to their own recipe (from their library or camera)
    case mine(Data)
    /// The photo that came with a recipe found on the internet
    case web(URL)
    /// The sample photo shipped with the app (`Assets.xcassets/Recipes/recipe-<id>`)
    case bundled(String)
    /// No photo yet: show the illustration
    case none
}

/// The illustration shown when there's no photo, while a web photo loads, or if it fails to load
struct RecipePlaceholder: View {
    var color: Color = .sunTint
    var symbol = "fork.knife"
    var body: some View {
        ZStack {
            color
            Image(systemName: symbol)
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(Palette.indigo.opacity(0.8))
        }
    }
}

/**
 * A recipe picture that fills whatever frame it's given. It never clips itself: callers choose the
 * shape (`RecipeThumb` for small ones, a rounded rectangle for big photos). Food is never tilted.
 */
struct RecipePhoto: View {
    var source: PhotoSource
    var placeholder = RecipePlaceholder()

    var body: some View {
        Group {
            switch source {
            case .mine(let data):
                if let ui = UIImage(data: data) { photo(Image(uiImage: ui)) } else { placeholder }
            case .web(let url):
                AsyncImage(url: url, transaction: Transaction(animation: .easeOut(duration: 0.25))) { phase in
                    switch phase {
                    case .success(let image): photo(image)
                    case .failure: placeholder
                    default: placeholder.overlay(alignment: .bottomTrailing) { ProgressView().padding(Space.m) }
                    }
                }
            case .bundled(let name):
                photo(Image(name))
            case .none:
                placeholder
            }
        }
        .accessibilityHidden(true)
    }

    private func photo(_ image: Image) -> some View {
        // Fill the frame and crop the overflow; Color.clear keeps the layout size from the frame, not the photo
        Color.clear.overlay { image.resizable().scaledToFill() }.clipped()
    }
}

/// A small recipe thumbnail: a rounded box the photo fills edge to edge. `RecipePhoto` scales to fill and
/// crops, so a box wider or taller than the photo enlarges it instead of leaving bars at the sides.
struct RecipeThumb: View {
    var source: PhotoSource = .none
    var placeholder = RecipePlaceholder()
    var size: CGFloat = 56
    var body: some View {
        RecipePhoto(source: source, placeholder: placeholder)
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: Metrics.innerRadius, style: .continuous))
    }
}

/// A small thumbnail with a chosen placeholder colour and symbol
struct FoodArt: View {
    var source: PhotoSource = .none
    var color: Color = Palette.sun
    var symbol = "fork.knife"
    var size: CGFloat = 56
    var body: some View {
        RecipeThumb(source: source, placeholder: RecipePlaceholder(color: color, symbol: symbol), size: size)
    }
}

/// Lets the user pick a photo for their own recipe. Apple's photo picker runs outside the app, so it
/// needs no photo-library permission prompt: the app only ever sees the one photo chosen.
struct AddPhotoButton: View {
    @Binding var source: PhotoSource
    @State private var item: PhotosPickerItem?

    var body: some View {
        PhotosPicker(selection: $item, matching: .images) {
            Label(source == .none ? "Add a photo" : "Change photo", systemImage: "camera.fill")
                .font(.hearthHeadline)
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(Capsule().fill(.white))
                .foregroundStyle(Palette.indigo)
        }
        .onChange(of: item) { _, picked in
            Task {
                if let data = try? await picked?.loadTransferable(type: Data.self) {
                    withAnimation(.easeOut(duration: 0.25)) { source = .mine(data) }
                }
            }
        }
    }
}
