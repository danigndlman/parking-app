import SwiftUI

/// Every screen that opens over the map: a large title, a road line under it, and the content.
struct SheetPage<Content: View, Footer: View>: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    let title: String
    /// Opened from another sheet, so the button goes back instead of closing.
    var isInside = false
    @ViewBuilder let content: () -> Content
    @ViewBuilder let footer: () -> Footer

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                Text(title)
                    .font(.app(.title, .heavy))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Button { dismiss() } label: {
                    Image(systemName: isInside ? "chevron.backward" : "xmark")
                        .font(.headline.bold())
                        .frame(width: 44, height: 44)
                        .background(Color("PanelFill"), in: Plate(13))
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(model.localizer(.commonClose))
            }
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .padding(.bottom, 12)
            RoadDashes()
            ScrollView {
                VStack(alignment: .leading, spacing: 16, content: content)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
            }
            .scrollDismissesKeyboard(.immediately)
            footer()
        }
        .font(.app(.body))
        .foregroundStyle(Color("Paint"))
        .background(Color("Panel").ignoresSafeArea())
        .presentationBackground(Color("Panel"))
        .presentationCornerRadius(30)
        .toolbar(.hidden, for: .navigationBar)
    }
}

extension SheetPage where Footer == EmptyView {
    init(title: String, isInside: Bool = false, @ViewBuilder content: @escaping () -> Content) {
        self.init(title: title, isInside: isInside, content: content) { EmptyView() }
    }
}

/// Rows that belong together. The panel shows between them as a thin line.
struct Rows<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 2, content: content).clipShape(Plate(18))
    }
}

extension View {
    func row() -> some View {
        padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
            .background(Color("PanelFill"))
            .contentShape(Rectangle())
    }
}

/// A name and what is known about it.
struct Fact: View {
    let name: String
    let value: String

    init(_ name: String, _ value: String) {
        self.name = name
        self.value = value
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text(name).opacity(0.75)
            Spacer(minLength: 0)
            Text(value).font(.app(.body, .semibold)).multilineTextAlignment(.trailing)
        }
        .row()
        .accessibilityElement(children: .combine)
    }
}

/// A row that does something, with its sign in front.
struct ActionRow: View {
    let title: String
    let symbol: String

    init(_ title: String, _ symbol: String) {
        self.title = title
        self.symbol = symbol
    }

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.headline).frame(width: 26).accessibilityHidden(true)
            Text(title).font(.app(.body, .semibold))
            Spacer(minLength: 0)
        }
        .row()
    }
}

/// A choice between a few words, side by side. The chosen one is white.
struct Choices<Value: Hashable>: View {
    let options: [(value: Value, name: String)]
    @Binding var choice: Value
    @Namespace private var plate

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.value) { option in
                let isChosen = option.value == choice
                Button { withAnimation(Motion.move) { choice = option.value } } label: {
                    Text(option.name)
                        .font(.app(.subheadline, .bold))
                        .foregroundStyle(isChosen ? Color("Ink") : Color("Paint"))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background {
                            if isChosen {
                                Plate(12).fill(Color("Paint")).matchedGeometryEffect(id: "chosen", in: plate)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Color("PanelFill"), in: Plate(16))
        .sensoryFeedback(.selection, trigger: choice)
    }
}

/// A switch drawn as two bays: the car parks on the side that is chosen.
struct BayToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { withAnimation(Motion.move) { configuration.isOn.toggle() } } label: {
            HStack(spacing: 14) {
                configuration.label.font(.app(.body, .semibold))
                Spacer(minLength: 0)
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Plate(11).fill(configuration.isOn ? Color("LevelOpen") : Color("Panel"))
                    BayCar().fill(Color("Paint")).frame(width: 15, height: 26)
                        .rotationEffect(.degrees(90))
                        .frame(width: 30, height: 32)
                        .padding(.horizontal, 3)
                }
                .overlay { Plate(11).strokeBorder(Color("Paint").opacity(0.55), lineWidth: 2) }
                .frame(width: 66, height: 34)
            }
            .row()
        }
        .buttonStyle(PressStyle())
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
        .sensoryFeedback(.selection, trigger: configuration.isOn)
    }
}
