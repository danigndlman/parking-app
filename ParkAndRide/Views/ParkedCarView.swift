import MapKit
import ParkingCore
import PhotosUI
import SwiftUI

struct ParkedCarView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var note = ""
    @State private var takesPhoto = false
    @State private var chosenPhoto: PhotosPickerItem?
    @State private var confirmsClearing = false
    @State private var hasNoLocation = false

    private let reminderMinutes = [30, 60, 120, 180, 240]

    var body: some View {
        let t = model.localizer
        SheetPage(title: model.car.car == nil ? t(.carEmptyTitle) : t(.carTitle)) {
            BayScene(car: model.carStyle, drivesIn: true)
                .frame(height: 230)
                .padding(.horizontal, -20)
                .padding(.top, -20)
            if let car = model.car.car { details(car, t) } else { empty(t) }
        }
        .alert(t(.carNoLocation), isPresented: $hasNoLocation) {
            Button(t(.commonClose), role: .cancel) {}
        }
        .onAppear { note = model.car.car?.note ?? "" }
    }

    @ViewBuilder
    private func empty(_ t: Localizer) -> some View {
        Text(t(.carEmptyText)).opacity(0.85)
        Button(t(.homeSaveHere)) {
            if let here = model.exactHere {
                model.car.park(at: here, placeName: nil)
                note = ""
            } else {
                model.location.askForExactPlace()
                hasNoLocation = true
            }
        }
        .buttonStyle(MainActionStyle())
        .accessibilityIdentifier("car.save")
    }

    @ViewBuilder
    private func details(_ car: ParkedCar, _ t: Localizer) -> some View {
        if let reminder = activeReminder(car) { countdown(from: car.parkedAt, to: reminder, t) }
        Button {
            car.coordinate.openInAppleMaps(name: t(.carTitle), mode: MKLaunchOptionsDirectionsModeWalking)
        } label: {
            RoadLabel(text: t(.carWalk))
        }
        .buttonStyle(MainActionStyle())
        ShareLink(item: shareText(car, t)) { Label(t(.carShare), systemImage: "square.and.arrow.up") }
            .buttonStyle(MainActionStyle(isQuiet: true))
            .accessibilityIdentifier("car.share")
        Button {
            model.report(.leaving)
            dismiss()
        } label: {
            Label(t(.carLeave), systemImage: "megaphone.fill")
        }
        .buttonStyle(MainActionStyle(isQuiet: true))
        .accessibilityIdentifier("car.leave")
        Map(initialPosition: .region(MKCoordinateRegion(
            center: car.coordinate.clCoordinate, latitudinalMeters: 350, longitudinalMeters: 350)),
            interactionModes: []) {
            UserAnnotation()
            Annotation("", coordinate: car.coordinate.clCoordinate, anchor: .bottom) {
                PinShape().fill(Color("Pin"))
                    .overlay(alignment: .top) {
                        Circle().fill(.white).padding(8)
                            .overlay { Image(systemName: "car.fill").font(.headline).foregroundStyle(Color("Ink")) }
                            .aspectRatio(1, contentMode: .fit)
                    }
                    .frame(width: 48, height: 64)
            }
        }
        .frame(height: 190)
        .clipShape(Plate(20))
        Rows {
            if let place = car.placeName { Fact(t(.carPlace), place) }
            Fact(t(.carParkedAt), t.time(car.parkedAt))
            TextField(text: $note) { Text(t(.carNote)).foregroundStyle(Color("Paint").opacity(0.65)) }
                .submitLabel(.done)
                .onChange(of: note) { model.car.setNote(note) }
                .row()
        }
        photo(t)
        reminder(car, t)
        Button(t(.carClear), role: .destructive) { confirmsClearing = true }
            .font(.app(.body, .semibold))
            .frame(maxWidth: .infinity, minHeight: 48)
            .confirmationDialog(t(.carClearConfirm), isPresented: $confirmsClearing, titleVisibility: .visible) {
                Button(t(.carClear), role: .destructive) {
                    model.car.clear()
                    note = ""
                }
                Button(t(.commonCancel), role: .cancel) {}
            }
    }

    /// The floor or the pillar in one picture, which stays on the phone.
    @ViewBuilder
    private func photo(_ t: Localizer) -> some View {
        if let picture = model.car.photo {
            Image(uiImage: picture).resizable().scaledToFill()
                .frame(maxWidth: .infinity).frame(height: 240)
                .clipShape(Plate(20))
                .overlay(alignment: .topTrailing) {
                    Button { model.car.setPhoto(nil) } label: {
                        Image(systemName: "xmark").font(.headline.bold()).frame(width: 44, height: 44)
                            .background(Color("Panel"), in: Plate(13))
                    }
                    .buttonStyle(PressStyle())
                    .padding(8)
                    .accessibilityLabel(t(.carPhotoRemove))
                }
                .accessibilityLabel(t(.carPhoto))
        } else {
            Rows {
                if CameraPicker.isAvailable {
                    Button { takesPhoto = true } label: { ActionRow(t(.carPhotoTake), "camera.fill") }
                        .buttonStyle(PressStyle())
                }
                PhotosPicker(selection: $chosenPhoto, matching: .images) { ActionRow(t(.carPhotoChoose), "photo.fill") }
                    .buttonStyle(PressStyle())
            }
            .fullScreenCover(isPresented: $takesPhoto) {
                CameraPicker { model.car.setPhoto($0) }.ignoresSafeArea()
            }
            .onChange(of: chosenPhoto) {
                guard let item = chosenPhoto else { return }
                chosenPhoto = nil
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) { model.car.setPhoto(UIImage(data: data)) }
                }
            }
        }
    }

    @ViewBuilder
    private func reminder(_ car: ParkedCar, _ t: Localizer) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Rows {
                Menu {
                    ForEach(reminderMinutes, id: \.self) { minutes in
                        Button(label(minutes, t)) { setReminder(minutes, t) }
                    }
                    if activeReminder(car) != nil {
                        Button(t(.carReminderNone), role: .destructive) { setReminder(nil, t) }
                    }
                } label: { ActionRow(t(.carReminder), "bell.fill") }
            }
            if model.car.remindersDenied {
                Text(t(.carReminderDenied)).font(.app(.footnote)).opacity(0.75)
                Button(t(.commonOpenSettings)) { openSystemSettings() }
                    .font(.app(.subheadline, .bold))
                    .frame(minHeight: 44)
            } else if let date = activeReminder(car) {
                Text(t(.carReminderSet, t.time(date))).font(.app(.footnote)).opacity(0.75)
            }
        }
    }

    /// The bays of time that are left, as a line that gets shorter.
    private func countdown(from start: Date, to end: Date, _ t: Localizer) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let left = max(0, end.timeIntervalSince(timeline.date))
            let total = max(1, end.timeIntervalSince(start))
            VStack(alignment: .leading, spacing: 8) {
                Text(t(.carTimeLeft)).opacity(0.75)
                Text(end, style: .timer).font(.app(size: 46)).monospacedDigit()
                TripKerb(fraction: min(1, left / total)).clipShape(Plate(4))
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func shareText(_ car: ParkedCar, _ t: Localizer) -> String {
        [t(.carShareText), car.placeName, car.note, NavigationLinks.map(of: car.coordinate)?.absoluteString]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n")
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
