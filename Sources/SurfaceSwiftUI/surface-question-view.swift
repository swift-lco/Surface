#if canImport(SwiftUI)
import Surface
import SwiftUI

/// A question answered with native controls. The controls own only what is
/// being typed; every change goes into `state` as an intent, so the answer
/// obeys the same rules as in the terminal, and only a validated answer, a
/// skip or a dismissal reaches `onEvent`. A refused answer stays on screen with
/// its reason.
public struct SurfaceQuestionView: View {
    @Binding public var state: SurfaceQuestion.State
    public let onEvent: (SurfaceEvent) -> Void

    public init(
        state: Binding<SurfaceQuestion.State>,
        onEvent: @escaping (SurfaceEvent) -> Void
    ) {
        self._state = state
        self.onEvent = onEvent
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch state.kind {
            case .text(let answering):
                text(answering)

            case .choice(let choice):
                self.choice(choice)

            case .confirmation(let confirmation):
                self.confirmation(confirmation)

            case .form(let form):
                self.form(form)
            }

            if let refusal = state.refusal {
                Label(refusal.errorDescription ?? "\(refusal)", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }

            if state.requirement == .optional {
                Button("Skip") { apply(.skip) }
            }
        }
    }

    // MARK: Kinds

    @ViewBuilder
    private func text(
        _ answering: SurfaceTextInput.Answering
    ) -> some View {
        TextField(
            answering.input.placeholder ?? "Answer",
            text: binding(
                get: { answering.state.text },
                set: { apply(.edit(.replace($0))) }
            ),
            axis: answering.input.multiline ? .vertical : .horizontal
        )
        .lineLimit(answering.input.multiline ? 3...8 : 1...1)
        .onSubmit {
            if !answering.input.multiline { apply(.submit) }
        }
        Button("Continue") { apply(.submit) }
            .keyboardShortcut(.return, modifiers: .command)
    }

    @ViewBuilder
    private func choice(
        _ choice: SurfaceChoice.State
    ) -> some View {
        let options = VStack(alignment: .leading, spacing: 6) {
            ForEach(choice.choice.options) { option in
                optionRow(option, in: choice)
            }
            if choice.choice.rule == .one, choice.choice.allowsCustomValue {
                TextField(
                    "Another value",
                    text: binding(
                        get: { choice.custom.text },
                        set: { value in
                            _ = state.prepareForDictation()
                            apply(.edit(.replace(value)))
                        }
                    )
                )
                .onSubmit { apply(.submit) }
            }
            Button(choice.choice.rule == .many ? "Submit" : "Choose") { apply(.submit) }
                .keyboardShortcut(.return, modifiers: .command)
        }

        if choice.choice.options.contains(where: { $0.preview != nil }) {
            HStack(alignment: .top, spacing: 16) {
                options.frame(minWidth: 180, alignment: .leading)
                Divider()
                Group {
                    if let preview = choice.preview {
                        SurfaceContentView(preview)
                    } else {
                        Text("No preview").foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        } else {
            options
        }
    }

    private func optionRow(
        _ option: SurfaceChoice.Option,
        in choice: SurfaceChoice.State
    ) -> some View {
        let isCurrent = choice.list.currentID == .option(option.id) && !choice.isEditingCustom
        let isSelected = choice.choice.rule == .many
            ? choice.selected.contains(option.id)
            : isCurrent
        let symbol = choice.choice.rule == .many
            ? (isSelected ? "checkmark.square.fill" : "square")
            : (isSelected ? "largecircle.fill.circle" : "circle")
        return Button {
            if choice.isEditingCustom {
                apply(.cancel)
            }
            apply(.pick(SurfaceIdentifier(option.id)))
            if choice.choice.rule == .many {
                apply(.toggle)
            }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Label(option.label, systemImage: symbol)
                    .foregroundStyle(option.isDestructive ? Color.red : Color.primary)
                if let description = option.description {
                    Text(description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 24)
                }
            }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func confirmation(
        _ confirmation: SurfaceConfirmation.State
    ) -> some View {
        let spec = confirmation.confirmation
        HStack {
            Button(spec.cancelLabel, role: .cancel) {
                apply(.answer(.confirmation(false)))
            }
            .keyboardShortcut(.cancelAction)
            Button(spec.confirmLabel, role: spec.isDestructive ? .destructive : nil) {
                apply(.answer(.confirmation(true)))
            }
            // Escape always cancels; Return confirms only what is not destructive.
            .keyboardShortcut(spec.isDestructive ? nil : KeyboardShortcut.defaultAction)
        }
    }

    @ViewBuilder
    private func form(
        _ form: SurfaceForm.State
    ) -> some View {
        ForEach(form.form.fields) { field in
            let isFocused = form.focusedField?.id == field.id
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(field.label).font(.subheadline.weight(.semibold))
                    if field.requirement == .optional {
                        Toggle(
                            "Include",
                            isOn: binding(
                                get: { form.included.contains(field.id) },
                                set: { _ in
                                    apply(.pick(SurfaceIdentifier(field.id)))
                                    apply(.toggle)
                                }
                            )
                        )
                        .toggleStyle(.checkbox)
                        .font(.caption)
                    }
                }
                TextField(
                    field.placeholder ?? "",
                    text: binding(
                        get: { form.text(of: field.id) },
                        set: { value in
                            apply(.pick(SurfaceIdentifier(field.id)))
                            apply(.edit(.replace(value)))
                        }
                    ),
                    axis: field.multiline ? .vertical : .horizontal
                )
                .lineLimit(field.multiline ? 2...6 : 1...1)
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(state.refusal != nil && isFocused ? Color.red : Color.clear)
                )
            }
        }
        Button(form.form.submitLabel ?? "Submit") { apply(.submit) }
            .keyboardShortcut(.return, modifiers: .command)
    }

    // MARK: Plumbing

    private func apply(
        _ intent: SurfaceIntent
    ) {
        guard let event = state.apply(intent) else {
            return
        }
        switch event {
        case .answered, .skipped, .dismissed:
            onEvent(event)

        case .changed, .refused, .activated, .toggled:
            break
        }
    }

    private func binding<Value>(
        get: @escaping @MainActor @Sendable () -> Value,
        set: @escaping @MainActor @Sendable (Value) -> Void
    ) -> Binding<Value> {
        Binding(get: get, set: set)
    }
}
#endif
