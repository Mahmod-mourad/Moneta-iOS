import SwiftUI

/// A text field with a visible label and an error line. The error uses an icon and
/// text, never colour alone.
///
/// ```swift
/// DSTextField(title: Text("Email"), text: $email, kind: .email)
/// DSTextField(title: Text("Password"), text: $password, kind: .password, error: passwordError)
/// ```
///
/// A `.password` field hides its text and has a button to show it. It hides the text again
/// whenever the app leaves the foreground, so it is not left visible in the app switcher.
public struct DSTextField: View {
    private let title: Text
    private let error: Text?
    private let kind: DSTextFieldKind
    @Binding private var text: String
    @State private var isRevealed = false
    @FocusState private var isFocused: Bool
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.layoutDirection) private var layoutDirection

    public init(title: Text, text: Binding<String>, kind: DSTextFieldKind = .plain, error: Text? = nil) {
        self.title = title
        _text = text
        self.kind = kind
        self.error = error
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.xs) {
            title
                .font(DSFont.caption)
                .foregroundStyle(DSColor.textSecondary)
            HStack(spacing: DSSpacing.xs) {
                input
                    .font(DSFont.body)
                    .foregroundStyle(DSColor.textPrimary)
                    .keyboardType(kind.keyboard)
                    .textContentType(kind.contentType)
                    .textInputAutocapitalization(kind.capitalization)
                    .autocorrectionDisabled(!kind.autocorrects)
                    .environment(\.layoutDirection, kind.isLeftToRight ? .leftToRight : layoutDirection)
                    .focused($isFocused)
                    .accessibilityLabel(title)
                    .accessibilityHint(error ?? Text(verbatim: ""))
                if kind.canRevealText { revealButton }
            }
            .frame(minHeight: DSTarget.minimum)
            .padding(.horizontal, DSSpacing.md)
            .background(DSColor.surface, in: shape)
            .overlay(shape.stroke(error == nil ? DSColor.border : DSColor.danger, lineWidth: error == nil ? 1 : 2))
            if let error {
                Label { error } icon: { Image(systemName: "exclamationmark.circle.fill") }
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.danger)
                    // The same words are already the hint of the field. Reading both is noise.
                    .accessibilityHidden(true)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { isRevealed = false }
        }
    }

    @ViewBuilder private var input: some View {
        if kind.canRevealText, !isRevealed {
            SecureField("", text: $text)
        } else {
            TextField("", text: $text)
        }
    }

    private var revealButton: some View {
        Button {
            isRevealed.toggle()
            isFocused = true
        } label: {
            Label {
                if isRevealed {
                    Text("ds.field.password.hide", bundle: .module)
                } else {
                    Text("ds.field.password.show", bundle: .module)
                }
            } icon: {
                Image(systemName: isRevealed ? "eye.slash" : "eye")
            }
            .labelStyle(.iconOnly)
            .frame(minWidth: DSTarget.minimum, minHeight: DSTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(DSColor.textSecondary)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: DSRadius.md)
    }
}
