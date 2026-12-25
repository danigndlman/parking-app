import MapKit
import ParkingCore
import SwiftUI

struct ParkedCarView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var note = ""
    @State private var confirmsClearing = false
    @State private var hasNoLocation = false

    private let reminderMinutes = [30, 60, 120, 180, 240]

    var body: some View {
        let t = model.localizer
        NavigationStack {
            Group {
                if let car = model.car.car {
                    details(car, t)
                } else {
                    empty(t)
                }
            }
            .navigationTitle(t(.carTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(t(.commonDone)) { dismiss() }
                }
            }
            .alert(t(.carNoLocation), isPresented: $hasNoLocation) {
                Button(t(.commonClose), role: .cancel) {}
            }
        }
        .onAppear { note = model.car.car?.note ?? "" }
    }

    private func empty(_ t: Localizer) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            StreetScene(car: model.carStyle)
                .clipShape(RoundedRectangle(cornerRadius: 26))
            Text(t(.carEmptyTitle)).font(.title.bold()).padding(.top, 10)
            Text(t(.carEmptyText)).foregroundStyle(.secondary)
            Button(t(.homeSaveHere)) {
                if let here = model.here {
                    model.car.park(at: here, placeName: nil)
                    note = ""
                } else {
                    hasNoLocation = true
                }
            }
            .buttonStyle(MainActionStyle())
            .accessibilityIdentifier("car.save")
            .padding(.top, 10)
        }
        .padding(20)
    }

    private func details(_ car: ParkedCar, _ t: Localizer) -> some View {
        List {
            Section {
                StreetScene(car: model.carStyle)
                    .frame(height: 210)
                    .listRowInsets(EdgeInsets())
                if let reminder = activeReminder(car) {
                    countdown(from: car.parkedAt, to: reminder, t)
                }
                Button {
                    model.report(.leaving)
                    dismiss()
                } label: {
                    Label(t(.carLeave), systemImage: "megaphone.fill")
                }
                .buttonStyle(MainActionStyle(tone: .sun))
                .accessibilityIdentifier("car.leave")
            }
            Section {
                Map(initialPosition: .region(MKCoordinateRegion(
                    center: car.coordinate.clCoordinate, latitudinalMeters: 350, longitudinalMeters: 350))) {
                    UserAnnotation()
                    Marker(t(.carTitle), systemImage: "car.fill", coordinate: car.coordinate.clCoordinate)
                        .tint(.green)
                }
                .frame(height: 220)
                .listRowInsets(EdgeInsets())
                Button {
                    car.coordinate.openInAppleMaps(name: t(.carTitle),
                                                   mode: MKLaunchOptionsDirectionsModeWalking)
                } label: {
                    Label(t(.carWalk), systemImage: "figure.walk")
                }
            }
            Section {
                if let place = car.placeName {
                    LabeledContent(t(.carPlace), value: place)
                }
                LabeledContent(t(.carParkedAt), value: t.time(car.parkedAt))
                TextField(t(.carNote), text: $note)
                    .submitLabel(.done)
                    .onChange(of: note) { model.car.setNote(note) }
            }
            Section {
                Menu {
                    ForEach(reminderMinutes, id: \.self) { minutes in
                        Button(label(minutes, t)) { setReminder(minutes, t) }
                    }
                    if activeReminder(car) != nil {
                        Button(t(.carReminderNone), role: .destructive) { setReminder(nil, t) }
                    }
                } label: {
                    Label(t(.carReminder), systemImage: "bell")
                }
            } footer: {
                if model.car.remindersDenied {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(t(.carReminderDenied))
                        Button(t(.commonOpenSettings)) { openSystemSettings() }.font(.footnote)
                    }
                } else if let date = activeReminder(car) {
                    Text(t(.carReminderSet, t.time(date)))
                }
            }
            Section {
                Button(t(.carClear), role: .destructive) { confirmsClearing = true }
                    .confirmationDialog(t(.carClearConfirm), isPresented: $confirmsClearing,
                                        titleVisibility: .visible) {
                        Button(t(.carClear), role: .destructive) {
                            model.car.clear()
                            note = ""
                        }
                        Button(t(.commonCancel), role: .cancel) {}
                    }
            }
        }
    }

    private func countdown(from start: Date, to end: Date, _ t: Localizer) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let left = max(0, end.timeIntervalSince(timeline.date))
            let total = max(1, end.timeIntervalSince(start))
            HStack(spacing: 18) {
                Image(systemName: "parkingsign")
                    .font(.largeTitle.weight(.heavy))
                    .foregroundStyle(.tint)
                    .frame(width: 92, height: 92)
                    .overlay {
                        Circle().stroke(Color("PanelFill"), lineWidth: 10)
                        Circle()
                            .trim(from: 0, to: min(1, left / total))
                            .stroke(Color("CurbBlue"), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                    .padding(6)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t(.carTimeLeft)).foregroundStyle(.secondary)
                    Text(end, style: .timer).font(.largeTitle.weight(.heavy)).monospacedDigit()
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func activeReminder(_ car: ParkedCar) -> Date? {
        car.reminderAt.flatMap { $0 > Date() ? $0 : nil }
    }

    private func label(_ minutes: Int, _ t: Localizer) -> String {
        if minutes < 60 { return t(.carReminderMinutes, minutes) }
        if minutes == 60 { return t(.carReminderHoursOne) }
        return t(.carReminderHours, minutes / 60)
    }

    private func setReminder(_ minutes: Int?, _ t: Localizer) {
        let title = t(.carNotificationTitle)
        let body = t(.carNotificationText)
        Task {
            await model.car.setReminder(after: minutes.map { TimeInterval($0 * 60) },
                                        title: title, body: body)
        }
    }
}
