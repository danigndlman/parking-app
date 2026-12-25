import MapKit
import ParkingCore
import SwiftUI

struct DestinationSearchView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let purpose: PlacePurpose
    @State private var search = DestinationSearch()
    @State private var query = ""
    @State private var isResolving = false
    @State private var failed = false
    @FocusState private var isTyping: Bool

    var body: some View {
        let t = model.localizer
        SheetPage(title: t(titleKey)) {
            field(t)
            if isResolving {
                RunningKerb()
            } else if query.isEmpty {
                recent(t)
            } else if search.hasNoResults {
                Text(t(.searchNoResults)).font(.app(.headline, .semibold))
            }
            LazyVStack(spacing: 2) {
                ForEach(search.results, id: \.self) { result in
                    Button { choose(result) } label: { line(result.title, result.subtitle, "mappin.and.ellipse") }
                        .buttonStyle(PressStyle())
                        .accessibilityIdentifier("search.result")
                }
            }
            .clipShape(Plate(18))
            .disabled(isResolving)
        }
        .onChange(of: query) { search.update(query: query, near: model.here) }
        .onAppear { isTyping = true }
        .alert(t(.homeErrorTitle), isPresented: $failed) {
            Button(t(.commonClose), role: .cancel) {}
        } message: {
            Text(t(.homeErrorText))
        }
    }

    private func field(_ t: Localizer) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass").font(.title3.bold()).accessibilityHidden(true)
            TextField(text: $query) { Text(t(.searchPrompt)).foregroundStyle(Color("Ink").opacity(0.6)) }
                .font(.app(.title3, .semibold))
                .focused($isTyping)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .onSubmit { if let first = search.results.first { choose(first) } }
                .accessibilityIdentifier("search.field")
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark").font(.headline.bold()).frame(width: 44, height: 44) }
                    .accessibilityLabel(t(.lobbyRecentClear))
            }
        }
        .foregroundStyle(Color("Ink"))
        .tint(Color("CurbBlue"))
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .frame(minHeight: 58)
        .background(Color("Paint"), in: Plate(16))
    }

    @ViewBuilder
    private func recent(_ t: Localizer) -> some View {
        let places = model.places.saved.recent
        if places.isEmpty {
            Text(t(emptyKey)).opacity(0.8)
        } else {
            HStack {
                Text(t(.lobbyRecent)).font(.app(.headline, .bold))
                Spacer()
                Button(t(.lobbyRecentClear)) { model.places.change { $0.clearRecent() } }
                    .font(.app(.subheadline, .semibold))
                    .frame(minHeight: 44)
            }
            Rows {
                ForEach(places) { place in
                    let isFavourite = model.places.saved.isFavourite(place)
                    Button { use(place) } label: { line(place.name, "", "clock.arrow.circlepath") }
                        .buttonStyle(PressStyle())
                        .overlay(alignment: .trailing) {
                            Button { model.places.toggleFavourite(place) } label: {
                                Image(systemName: isFavourite ? "star.fill" : "star")
                                    .font(.headline).frame(width: 52, height: 52).contentShape(Rectangle())
                            }
                            .accessibilityLabel(t(isFavourite ? .spotUnfavourite : .spotFavourite))
                        }
                }
            }
        }
    }

    private func line(_ title: String, _ subtitle: String, _ symbol: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.headline).frame(width: 26).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.app(.body, .semibold))
                if !subtitle.isEmpty { Text(subtitle).font(.app(.subheadline)).opacity(0.75) }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .row()
    }

    private var titleKey: TextKey {
        switch purpose {
        case .destination: return .searchTitle
        case .home: return .placeSetHome
        case .work: return .placeSetWork
        case .favourite: return .placeAddFavourite
        }
    }

    private var emptyKey: TextKey { purpose == .destination ? .searchEmpty : .searchPrompt }

    private func use(_ place: Place) {
        if purpose == .destination { model.go(to: place) } else { model.places.store(place, as: purpose) }
        dismiss()
    }

    private func choose(_ result: MKLocalSearchCompletion) {
        isTyping = false
        isResolving = true
        Task {
            defer { isResolving = false }
            do {
                guard let coordinate = try await search.coordinate(of: result) else {
                    failed = true
                    return
                }
                use(Place(name: result.title, coordinate: coordinate))
            } catch {
                failed = true
            }
        }
    }
}
