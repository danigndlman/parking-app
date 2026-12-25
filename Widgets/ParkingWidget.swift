import ParkingCore
import SwiftUI
import WidgetKit

/// On the home screen: where the car is, or a button that looks for parking.
struct ParkingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "parking", provider: Provider()) { entry in
            ParkingWidgetView(entry: entry)
        }
        .configurationDisplayName("widget.name")
        .description("widget.text")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct ParkingEntry: TimelineEntry {
    let date: Date
    let car: ParkedCar?
    let language: String
}

/// The app reloads the widget when the car is parked or fetched, so one entry is enough.
private struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> ParkingEntry { entry }
    func getSnapshot(in context: Context, completion: @escaping (ParkingEntry) -> Void) { completion(entry) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<ParkingEntry>) -> Void) {
        completion(Timeline(entries: [entry], policy: .never))
    }

    private var entry: ParkingEntry {
        let snapshot = WidgetSnapshot.load()
        let phone = Bundle.main.preferredLocalizations.first == "he" ? "he" : "en"
        return ParkingEntry(date: Date(), car: snapshot?.car, language: snapshot?.language ?? phone)
    }
}

struct ParkingWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ParkingEntry

    var body: some View {
        Group {
            if family == .systemMedium {
                HStack(spacing: 14) {
                    Link(destination: AppLink.car.url) { car }
                    Link(destination: AppLink.find.url) { find }.frame(width: 116)
                }
            } else if entry.car != nil {
                car
            } else {
                find
            }
        }
        .foregroundStyle(Color("Paint"))
        .environment(\.layoutDirection, entry.language == "he" ? .rightToLeft : .leftToRight)
        .containerBackground(Color("Panel"), for: .widget)
        .widgetURL(entry.car == nil ? AppLink.find.url : AppLink.car.url)
    }

    private var car: some View {
        VStack(alignment: .leading, spacing: 3) {
            pin("car.fill").padding(.bottom, 2)
            Spacer(minLength: 0)
            Text(text(entry.car == nil ? .carEmptyTitle : .carTitle)).font(.app(size: 19)).lineLimit(2)
            if let car = entry.car {
                if let detail = [car.note, car.placeName ?? ""].first(where: { !$0.isEmpty }) {
                    Text(detail).font(.app(.subheadline, .medium)).lineLimit(1)
                }
                Text(text(.carParkedAt) + " " + time(car.parkedAt)).font(.app(.footnote)).opacity(0.75).lineLimit(1)
            }
        }
        .minimumScaleFactor(0.75)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var find: some View {
        VStack(spacing: 8) {
            pin("parkingsign")
            Text(text(.widgetFind)).font(.app(.headline, .bold)).multilineTextAlignment(.center).minimumScaleFactor(0.75)
        }
        .foregroundStyle(Color("Ink"))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color("Paint"), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func pin(_ symbol: String) -> some View {
        PinShape().fill(Color("Pin"))
            .overlay(alignment: .top) {
                Circle().fill(.white).frame(width: 24, height: 24).padding(.top, 6)
                    .overlay(alignment: .top) {
                        Image(systemName: symbol).font(.system(size: 12, weight: .heavy)).foregroundStyle(Color("Ink"))
                            .frame(height: 24).padding(.top, 6)
                    }
            }
            .frame(width: 36, height: 48)
            .accessibilityHidden(true)
    }

    private func text(_ key: TextKey) -> String {
        let bundle = Bundle.main.path(forResource: entry.language, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
        return bundle.localizedString(forKey: key.rawValue, value: nil, table: nil)
    }

    private func time(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute().locale(Locale(identifier: entry.language == "he" ? "he_IL" : "en_IL")))
    }
}
