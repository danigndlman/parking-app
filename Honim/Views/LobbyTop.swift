import ParkingCore
import SwiftUI

/// The search with the driver's own places, and the ways to the car and the settings.
struct LobbyTop: View {
    @Environment(AppModel.self) private var model
    @Binding var sheet: LobbyView.Sheet?

    private var t: Localizer { model.localizer }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                search
                square(t(.homeSettings), "home.settings") { sheet = .settings } label: {
                    Image(systemName: "gearshape.fill").font(.title3)
                }
                square(t(.homeParkedCar), "home.car") { sheet = .car } label: {
                    model.carStyle.side.resizable().scaledToFit().frame(width: 46)
                        .overlay(alignment: .topTrailing) {
                            if model.car.car != nil {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.caption.bold())
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(Color("Ink"), Color("Paint"))
                                    .offset(x: 4, y: -9)
                                    .transition(.scale)
                            }
                        }
                }
            }
            .padding(.trailing, 8)
            Rectangle().fill(Color("PanelFill")).frame(height: 1)
            places
        }
        .foregroundStyle(Color("Paint"))
        .background(Color("Panel"))
        .clipShape(Plate(22))
        .shadow(color: .black.opacity(0.3), radius: 14, y: 6)
        .padding(.horizontal, 12)
        .padding(.top, 6)
    }

    private var search: some View {
        Button { sheet = .search(.destination) } label: {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass").font(.title3.bold())
                Text(title).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .font(.app(.title3, .bold))
            .padding(.leading, 18)
            .frame(minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("home.search")
    }

    private var title: String {
        switch model.area {
        case .aroundMe: return t(.homeSearch)
        case .destination(let name, _): return name
        case .mapArea: return t(.homeArea)
        }
    }

    private func square<Content: View>(_ name: String, _ id: String, action: @escaping () -> Void,
                                       @ViewBuilder label: () -> Content) -> some View {
        Button(action: action) {
            label().frame(width: 52, height: 52).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(name)
        .accessibilityIdentifier(id)
    }

    // MARK: - Home, work and saved places

    private var places: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                place(t(.lobbyHome), "house.fill", model.places.saved.home, .home)
                place(t(.lobbyWork), "briefcase.fill", model.places.saved.work, .work)
                ForEach(model.places.saved.favourites) { place($0.name, "star.fill", $0, .favourite) }
                ForEach(model.places.saved.otherRecent.prefix(3)) { recent($0) }
                tile(t(.lobbyAdd), "plus") { sheet = .search(.favourite) }
                    .accessibilityLabel(t(.placeAddFavourite))
            }
            .padding(.horizontal, 6)
        }
        .scrollIndicators(.hidden)
    }

    private func place(_ name: String, _ symbol: String, _ place: Place?, _ purpose: PlacePurpose) -> some View {
        tile(name, symbol, isSet: place != nil) {
            if let place { model.go(to: place) } else { sheet = .search(purpose) }
        }
        .contextMenu {
            if let place {
                if purpose != .favourite {
                    Button(t(.placeChange)) { sheet = .search(purpose) }
                }
                Button(t(.placeRemove), role: .destructive) { remove(place, purpose) }
            }
        }
    }

    private func recent(_ place: Place) -> some View {
        tile(place.name, "clock.arrow.circlepath", isSet: true) { model.go(to: place) }
            .contextMenu { Button(t(.spotFavourite)) { model.places.toggleFavourite(place) } }
    }

    private func remove(_ place: Place, _ purpose: PlacePurpose) {
        model.places.change {
            switch purpose {
            case .home: $0.home = nil
            case .work: $0.work = nil
            case .favourite: $0.removeFavourite(place)
            case .destination: break
            }
        }
    }

    private func tile(_ title: String, _ symbol: String, isSet: Bool = false,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.app(.subheadline, .semibold))
                .lineLimit(1)
                .frame(maxWidth: 170)
                .fixedSize(horizontal: true, vertical: false)
                .opacity(isSet ? 1 : 0.78)
                .padding(.horizontal, 12)
                .frame(minHeight: 46)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }
}
