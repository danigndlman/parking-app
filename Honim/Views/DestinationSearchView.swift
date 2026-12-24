import MapKit
import ParkingCore
import SwiftUI

struct DestinationSearchView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let purpose: PlacePurpose
    @State private var search = DestinationSearch()
    @State private var query = ""
    @State private var isPresented = true
    @State private var isResolving = false
    @State private var failed = false

    var body: some View {
        let t = model.localizer
        NavigationStack {
            List(search.results, id: \.self) { result in
                Button { choose(result) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(result.title)
                        if !result.subtitle.isEmpty {
                            Text(result.subtitle).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .disabled(isResolving)
            .overlay {
                if isResolving {
                    ProgressView()
                } else if search.results.isEmpty {
                    ContentUnavailableView(
                        search.hasNoResults ? t(.searchNoResults) : t(emptyKey),
                        systemImage: "mappin.and.ellipse")
                }
            }
            .navigationTitle(t(titleKey))
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, isPresented: $isPresented,
                        placement: .navigationBarDrawer(displayMode: .always),
                        prompt: Text(t(.searchPrompt)))
            .onChange(of: query) {
                search.update(query: query, near: model.here)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(t(.commonClose)) { dismiss() }
                }
            }
            .alert(t(.homeErrorTitle), isPresented: $failed) {
                Button(t(.commonClose), role: .cancel) {}
            } message: {
                Text(t(.homeErrorText))
            }
        }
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

    private func choose(_ result: MKLocalSearchCompletion) {
        isResolving = true
        Task {
            defer { isResolving = false }
            do {
                guard let coordinate = try await search.coordinate(of: result) else {
                    failed = true
                    return
                }
                let place = Place(name: result.title, coordinate: coordinate)
                if purpose == .destination {
                    model.go(to: place)
                } else {
                    model.places.store(place, as: purpose)
                }
                dismiss()
            } catch {
                failed = true
            }
        }
    }
}
