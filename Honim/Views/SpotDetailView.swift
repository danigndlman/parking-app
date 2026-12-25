import MapKit
import ParkingCore
import SwiftUI

struct SpotDetailView: View {
    @Environment(AppModel.self) private var model
    let spot: ParkingSpot
    let navigate: () -> Void
    @State private var street: MKLookAroundScene?

    var body: some View {
        let t = model.localizer
        let isTaken = model.isTaken(spot)
        let colours = SpotColours(spot.level, isTaken: isTaken)
        SheetPage(title: spot.name) {
            HStack(spacing: 16) {
                BayMeter(level: isTaken ? nil : spot.level, ink: colours.ink, height: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.status(of: spot)).font(.app(.title, .heavy)).lineLimit(2).minimumScaleFactor(0.6)
                    Text(model.source(of: spot) ?? t(.levelUnknown)).font(.app(.subheadline, .medium))
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(colours.ink)
            .padding(16)
            .background(colours.fill, in: Plate(20))
            .accessibilityElement(children: .combine)
            if let street {
                // Apple's Look Around: the street can be opened and walked through.
                LookAroundPreview(initialScene: street).frame(height: 200).clipShape(Plate(20))
            }
            facts(t)
            Rows {
                Menu { OpenInButtons(spot: spot) } label: { ActionRow(t(.spotOpenIn), "arrow.up.forward.app.fill") }
                Button { model.places.toggleFavourite(place) } label: {
                    let isFavourite = model.places.saved.isFavourite(place)
                    ActionRow(t(isFavourite ? .spotUnfavourite : .spotFavourite), isFavourite ? "star.slash.fill" : "star.fill")
                }
                .accessibilityIdentifier("spot.favourite")
                Button { model.toggleTaken(spot) } label: {
                    ActionRow(isTaken ? t(.spotUnmarkTaken) : t(.spotMarkTaken), isTaken ? "arrow.uturn.backward" : "nosign")
                }
            }
            .buttonStyle(PressStyle())
            Text(t(.spotDisclaimer)).font(.app(.footnote)).opacity(0.7)
        } footer: {
            Button(action: navigate) { RoadLabel(text: t(.homeNavigate)) }
                .buttonStyle(MainActionStyle())
                .padding(20)
        }
        .presentationDetents([.medium, .large])
        .task {
            street = try? await MKLookAroundSceneRequest(coordinate: spot.coordinate.clCoordinate).scene
        }
    }

    private var place: Place { Place(name: spot.name, coordinate: spot.coordinate) }

    private func facts(_ t: Localizer) -> some View {
        Rows {
            if let time = model.driveTimes[spot.id] { Fact(t(.spotDriveTime), t.minutes(time)) }
            if let distance = model.distance(to: spot) {
                Fact(t(.spotDistance), t.distance(distance))
                if model.hasDestination {
                    Fact(t(.spotWalk), t(.unitMinutes, DisplayMinutes.walking(metres: distance)))
                }
            }
            if let address = spot.facts?.address, !address.isEmpty { Fact(t(.spotAddress), address) }
            if case .allowed(_, let zone?) = spot.kind { Fact(t(.spotZone), zone) }
            ForEach(model.facts(of: spot), id: \.self) { ActionRow($0, "parkingsign") }
        }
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
