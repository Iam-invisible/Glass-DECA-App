//
//  AppControls.swift
//  LCVI DECA Study App
//
//  Custom inline controls that render consistently from iOS 16 onward. System
//  sheets and dialogs remain native. Each custom control supplies its own
//  accessibility semantics, hit target, motion response and text scaling.
//

import SwiftUI

// MARK: - Toggle

/// App-wide toggle style applied from the root environment.
struct AppToggleStyle: ToggleStyle {
    @Environment(\.glassReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .body) private var trackWidth: CGFloat = 50
    @ScaledMetric(relativeTo: .body) private var trackHeight: CGFloat = 30

    func makeBody(configuration: Configuration) -> some View {
        // At AX sizes the label wraps into a tall narrow column beside a track
        // that is still 50pt wide, so the row goes vertical instead. The track
        // scales already (`@ScaledMetric`); it is the arrangement that did not.
        AdaptiveStack(horizontalSpacing: 12, verticalSpacing: 10) {
            configuration.label
                .frame(maxWidth: .infinity, alignment: .leading)
            track(configuration)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            Haptics.tap()
            withAnimation(reduceMotion ? nil : Motion.snappy) {
                configuration.isOn.toggle()
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
        .accessibilityAction {
            configuration.isOn.toggle()
        }
    }

    /// Uses the text colour for the active track and the card colour for contrast.
    private func track(_ configuration: Configuration) -> some View {
        let knob = trackHeight - 4
        return ZStack(alignment: configuration.isOn ? .trailing : .leading) {
            Capsule(style: .continuous)
                .fill(configuration.isOn ? Palette.textPrimary : Palette.inactive)
            Circle()
                .fill(Palette.card)
                .frame(width: knob, height: knob)
                .shadow(color: Palette.shadow.opacity(0.18), radius: 2, y: 1)
                .padding(2)
        }
        .frame(width: trackWidth, height: trackHeight)
        .opacity(isEnabled ? 1 : 0.5)
    }
}

extension ToggleStyle where Self == AppToggleStyle {
    static var app: AppToggleStyle { AppToggleStyle() }
}

// MARK: - Segmented picker

/// The app's segmented control.
///
/// `PickerStyle` is not a protocol third parties can implement, so unlike the
/// toggle this cannot be applied through the environment; the call sites have
/// to use it directly.
struct AppSegmentedPicker<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let options: [Value]
    let label: (Value) -> String

    @Environment(\.glassReduceMotion) private var reduceMotion
    @Namespace private var namespace
    @ScaledMetric(relativeTo: .callout) private var height: CGFloat = 36

    init(_ title: String,
         selection: Binding<Value>,
         options: [Value],
         label: @escaping (Value) -> String) {
        self.title = title
        self._selection = selection
        self.options = options
        self.label = label
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    guard !isSelected else { return }
                    Haptics.select()
                    withAnimation(reduceMotion ? nil : Motion.snappy) { selection = option }
                } label: {
                    Text(label(option))
                        .font(.appFootnote)
                        .fontWeight(isSelected ? .semibold : .regular)
                        .foregroundStyle(isSelected ? Palette.textPrimary : Palette.textSecondary)
                        .lineLimit(1)
                        .axScale(0.75)
                        .frame(maxWidth: .infinity)
                        .frame(height: height - 6)
                        .background {
                            if isSelected {
                                // One capsule shared across the options, so it
                                // travels to the new selection instead of
                                // cross-fading in place.
                                Capsule(style: .continuous)
                                    .fill(Palette.card)
                                    .shadow(color: Palette.shadow.opacity(0.10), radius: 3, y: 1)
                                    .matchedGeometryEffect(id: "segment", in: namespace)
                            }
                        }
                        .contentShape(Capsule(style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(label(option))
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(3)
        .frame(height: height)
        .background(
            Capsule(style: .continuous).fill(Palette.cardSunken)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

extension AppSegmentedPicker where Value: CaseIterable & Hashable, Value.AllCases == [Value] {
    init(_ title: String, selection: Binding<Value>, label: @escaping (Value) -> String) {
        self.init(title, selection: selection, options: Array(Value.allCases), label: label)
    }
}

// MARK: - Menu picker

/// A dropdown whose *inline* row we draw and whose popup stays native.
struct AppMenuPicker<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let options: [Value]
    let label: (Value) -> String

    init(_ title: String,
         selection: Binding<Value>,
         options: [Value],
         label: @escaping (Value) -> String) {
        self.title = title
        self._selection = selection
        self.options = options
        self.label = label
    }

    var body: some View {
        Menu {
            // The popup is system chrome, like an alert; left alone on purpose.
            ForEach(options, id: \.self) { option in
                Button {
                    Haptics.select()
                    selection = option
                } label: {
                    if option == selection {
                        Label(label(option), systemImage: "checkmark")
                    } else {
                        Text(label(option))
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(label(selection))
                    .font(.appCallout)
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(1)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Palette.textTertiary)
            }
            .padding(.horizontal, 15)
            .frame(minHeight: 38)
            .background(Capsule(style: .continuous).fill(Palette.cardSunken))
            // The capsule stays 38 and the touch box goes to 44; the extra
            // 3pt above and below is transparent, so the control looks
            // identical and is hittable at the size HIG asks for.
            .hitTarget()
        }
        .accessibilityLabel(title)
        .accessibilityValue(label(selection))
    }
}

// MARK: - Stepper

/// The app's stepper. Holding a button repeats, which is the one behaviour
/// people miss most when a system stepper is replaced.
struct AppStepper<Label: View>: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    var step: Int = 1
    var ink: Color = Palette.textPrimary
    /// The capsule behind the two buttons.
    var plate: Color = Palette.cardSunken
    @ViewBuilder var label: () -> Label

    @Environment(\.isEnabled) private var isEnabled
    @State private var repeater: Task<Void, Never>?
    /// When a hold last stepped the value. See `tapped`.
    @State private var lastHeldStep: Date?

    init(value: Binding<Int>,
         in range: ClosedRange<Int>,
         step: Int = 1,
         ink: Color = Palette.textPrimary,
         plate: Color = Palette.cardSunken,
         @ViewBuilder label: @escaping () -> Label) {
        self._value = value
        self.range = range
        self.step = step
        self.ink = ink
        self.plate = plate
        self.label = label
    }

    var body: some View {
        // "Daily question goal" beside a capsule of two buttons: at AX sizes
        // the label is the part that needs the width, and it was the part
        // giving it up.
        AdaptiveStack(horizontalSpacing: 12, verticalSpacing: 10) {
            label()
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 0) {
                button(systemImage: "minus", delta: -step, enabled: value > range.lowerBound)
                Rectangle()
                    .fill(ink.opacity(0.14))
                    .frame(width: 1, height: 20)
                button(systemImage: "plus", delta: step, enabled: value < range.upperBound)
            }
            .background(Capsule(style: .continuous).fill(plate))
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(value)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: bump(step)
            case .decrement: bump(-step)
            @unknown default: break
            }
        }
    }

    private func button(systemImage: String, delta: Int, enabled: Bool) -> some View {
        Button {
            tapped(delta)
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(enabled ? ink : ink.opacity(0.35))
                // The header above claims a 44pt hit target; this was 44×38,
                // so it claimed it on one axis only. The capsule wraps both
                // buttons, so the 6pt has to be real rather than transparent
                // overflow; a row is `Metrics.rowMinHeight` 56, which absorbs
                // it without moving anything else.
                .hitTarget()
        }
        .buttonStyle(.plain)
        .disabled(!enabled || !isEnabled)
        .accessibilityHidden(true)
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.45)
                .onEnded { _ in startRepeating(delta) }
        )
        .onDisappear { stopRepeating() }
        // Any touch ending anywhere stops the repeat.
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onEnded { _ in stopRepeating() }
        )
    }

    /// The button's own action. It still fires on the lift that ends a hold,
    /// which stepped the value once more after the student let go: held to 17
    /// and released, the goal read 18. A lift within half a second of the
    /// last held step is that lift. A timestamp rather than a flag, because a
    /// hold that slides off the button never delivers the action, and a flag
    /// left set would swallow the next real tap.
    private func tapped(_ delta: Int) {
        if let last = lastHeldStep, Date().timeIntervalSince(last) < 0.5 {
            lastHeldStep = nil
            return
        }
        bump(delta)
    }

    private func bump(_ delta: Int) {
        let next = min(max(value + delta, range.lowerBound), range.upperBound)
        guard next != value else { return }
        Haptics.select()
        value = next
    }

    private func startRepeating(_ delta: Int) {
        stopRepeating()
        repeater = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 90_000_000)
                if Task.isCancelled { return }
                let next = min(max(value + delta, range.lowerBound), range.upperBound)
                if next == value { return }
                value = next
                lastHeldStep = Date()
            }
        }
    }

    private func stopRepeating() {
        repeater?.cancel()
        repeater = nil
    }
}

extension AppStepper where Label == EmptyView {
    init(value: Binding<Int>, in range: ClosedRange<Int>, step: Int = 1) {
        self.init(value: value, in: range, step: step) { EmptyView() }
    }
}

// MARK: - Time picker

/// The app's time picker, replacing `DatePicker`, which iOS 16 and iOS 26
/// draw differently (§2.6). Each part of the time is a small wheel: the value
/// with a button above to go up and one below to go down, which is the
/// gesture a time wheel already teaches. Holding a button repeats.
///
/// Follows the phone's clock: in 12-hour regions the hour runs 1–12 beside an
/// AM/PM switch, and stepping the hour never flips it, as on a wheel. Minutes
/// move in `minuteStep`s and wrap without touching the hour; a stored minute
/// off the step lands on the next one in the direction pressed.
struct AppTimePicker: View {
    @Binding var hour: Int
    @Binding var minute: Int
    var minuteStep: Int = 5

    private var uses12Hour: Bool {
        let format = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? ""
        return format.contains("a")
    }

    private var isPM: Bool { hour >= 12 }

    /// The hour as the student reads it.
    private var shownHour: Int {
        guard uses12Hour else { return hour }
        let h = hour % 12
        return h == 0 ? 12 : h
    }

    var body: some View {
        AdaptiveStack(horizontalSpacing: 16, verticalSpacing: 12) {
            HStack(spacing: 6) {
                TimeWheel(text: uses12Hour ? "\(shownHour)" : String(format: "%02d", hour),
                          label: "Hour",
                          spoken: spokenTime,
                          step: stepHour)
                Text(":")
                    .font(.numeric(32, weight: .semibold))
                    .foregroundStyle(Palette.textSecondary)
                    .padding(.bottom, 4)
                    .decorative()
                TimeWheel(text: String(format: "%02d", minute),
                          label: "Minutes",
                          spoken: spokenTime,
                          step: stepMinute)
            }

            if uses12Hour {
                AppSegmentedPicker("Morning or evening",
                                   selection: Binding(get: { isPM },
                                                      set: { pm in
                                                          guard pm != isPM else { return }
                                                          hour = (hour + 12) % 24
                                                      }),
                                   options: [false, true]) { pm in
                    pm ? Calendar.current.pmSymbol : Calendar.current.amSymbol
                }
                .frame(maxWidth: 140)
            }

            Spacer(minLength: 0)
        }
    }

    /// Read on every part, so whichever one VoiceOver is on says the time.
    private var spokenTime: String {
        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        let date = Calendar.current.date(from: comps) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }

    private func stepHour(_ delta: Int) {
        if uses12Hour {
            // Wrap inside the half of the day already chosen.
            let base = isPM ? 12 : 0
            hour = base + ((hour - base + delta) % 12 + 12) % 12
        } else {
            hour = ((hour + delta) % 24 + 24) % 24
        }
    }

    private func stepMinute(_ delta: Int) {
        let next: Int
        if delta > 0 {
            next = (minute / minuteStep + 1) * minuteStep
        } else {
            next = minute % minuteStep == 0 ? minute - minuteStep : minute - minute % minuteStep
        }
        minute = (next % 60 + 60) % 60
    }
}

/// One part of the time: up, the value, down.
private struct TimeWheel: View {
    let text: String
    let label: String
    let spoken: String
    let step: (Int) -> Void

    @Environment(\.isEnabled) private var isEnabled
    @State private var repeater: Task<Void, Never>?
    /// When a hold last stepped the time. See `AppStepper.tapped`.
    @State private var lastHeldStep: Date?

    var body: some View {
        VStack(spacing: 0) {
            button("chevron.up", delta: 1)
            Text(text)
                .font(.numeric(32, weight: .semibold))
                .foregroundStyle(Palette.textPrimary)
                .frame(minWidth: 52)
                .padding(.vertical, 2)
            button("chevron.down", delta: -1)
        }
        .background(
            RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                .fill(Palette.cardSunken)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(spoken)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: bump(1)
            case .decrement: bump(-1)
            @unknown default: break
            }
        }
    }

    private func button(_ systemImage: String, delta: Int) -> some View {
        Button {
            // The lift that ends a hold still fires this; without the check a
            // minute released at 7:30 landed on 7:35.
            if let last = lastHeldStep, Date().timeIntervalSince(last) < 0.5 {
                lastHeldStep = nil
                return
            }
            bump(delta)
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isEnabled ? Palette.textSecondary : Palette.inactive)
                .frame(maxWidth: .infinity)
                .hitTarget()
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.45)
                .onEnded { _ in startRepeating(delta) }
        )
        .onDisappear { stopRepeating() }
        // Any touch ending anywhere stops the repeat.
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onEnded { _ in stopRepeating() }
        )
    }

    private func bump(_ delta: Int) {
        Haptics.select()
        step(delta)
    }

    /// Slower than the stepper's 90ms, because a time wraps: at that rate a
    /// held minute button laps the hour before a thumb can let go.
    private func startRepeating(_ delta: Int) {
        stopRepeating()
        repeater = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 140_000_000)
                if Task.isCancelled { return }
                step(delta)
                lastHeldStep = Date()
            }
        }
    }

    private func stopRepeating() {
        repeater?.cancel()
        repeater = nil
    }
}
