import MapKit
import ParkingCore
import SwiftUI

struct SpotDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let spot: ParkingSpot
    let navigate: () -> Void
    @State private var street: MKLookAroundScene?

    var body: some View {
        let t = model.localizer
        NavigationStack {
            List {
                if let street {
                    // Apple's Look Around: the street can be opened and walked through.
                    LookAroundPreview(initialScene: street)
                        .frame(height: 210)
                        .listRowInsets(EdgeInsets())
                }
                Section {
                    if let distance = model.distance(to: spot) {
                        LabeledContent(t(.spotDistance), value: t.distance(distance))
                        if model.hasDestination {
                            LabeledContent(t(.spotWalk),
                                           value: t(.unitMinutes, DisplayMinutes.walking(metres: distance)))
                        }
                    }
                    if let time = model.driveTimes[spot.id] {
                        LabeledContent(t(.spotDriveTime), value: t.minutes(time))
                    }
                    if let address = spot.address {
                        LabeledContent(t(.spotAddress), value: address)
                            .textSelection(.enabled)
                    }
                } footer: {
                    Text(t(.spotDisclaimer))
                }
                Section {
                    if let phone = phoneLink {
                        Link(destination: phone) { Label(t(.spotCall), systemImage: "phone") }
                    }
                    if let website = spot.website {
                        Link(destination: website) { Label(t(.spotWebsite), systemImage: "safari") }
                    }
                    Menu {
                        OpenInButtons(spot: spot)
                    } label: {
                        Label(t(.spotOpenIn), systemImage: "arrow.up.forward.app")
                    }
                    Button {
                        model.toggleFull(spot)
                    } label: {
                        Label(model.isFull(spot) ? t(.spotUnmarkFull) : t(.spotMarkFull),
                              systemImage: model.isFull(spot) ? "arrow.uturn.backward" : "nosign")
                    }
                }
            }
            .navigationTitle(spot.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(t(.commonClose)) { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: navigate) {
                    Label(t(.homeNavigate), systemImage: "location.north.fill")
                }
                .buttonStyle(MainActionStyle())
                .padding(16)
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(Color("Panel"))
        .task {
            street = try? await MKLookAroundSceneRequest(coordinate: spot.coordinate.clCoordinate).scene
        }
    }

    private var phoneLink: URL? {
        guard let phone = spot.phone else { return nil }
        let digits = phone.filter { $0.isASCII && ($0.isNumber || $0 == "+" || $0 == "*") }
        return digits.isEmpty ? nil : URL(string: "tel:\(digits)")
    }
}

/// Other navigation apps. Web links open the app when it is installed.
struct OpenInButtons: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    let spot: ParkingSpot

    var body: some View {
        let t = model.localizer
        Button(t(.spotAppleMaps)) { spot.openInAppleMaps() }
        if let waze = NavigationLinks.waze(to: spot.coordinate) {
            Button(t(.spotWaze)) { openURL(waze) }
        }
        if let google = NavigationLinks.googleMaps(to: spot.coordinate) {
            Button(t(.spotGoogleMaps)) { openURL(google) }
        }
    }
}
