import SwiftUI

#if os(iOS)
    let ToolbarLeading = ToolbarItemPlacement.topBarLeading
    let ToolbarTrailing = ToolbarItemPlacement.topBarTrailing
#else
    let ToolbarLeading = ToolbarItemPlacement.navigation
    let ToolbarTrailing = ToolbarItemPlacement.primaryAction
#endif

extension View {
    func decimalKeyboardType() -> some View {
#if os(iOS)
        return self.keyboardType(.decimalPad)
#else
        return self
#endif
    }
    
    func numberKeyboardType() -> some View {
#if os(iOS)
        return self.keyboardType(.numberPad)
#else
        return self
#endif
    }
    
    func adaptiveNavigationBarTitleInline() -> some View {
#if os(iOS)
        return self.navigationBarTitleDisplayMode(.inline)
#else
        return self
#endif
    }
    
    func adaptiveNoTextInputAutocapitalization() -> some View {
#if os(iOS)
        return self.textInputAutocapitalization(.never)
#else
        return self
#endif
    }

    @ViewBuilder
    func adaptiveToolbarLabelStyle(padding: CGFloat) -> some View {
        if #available(iOS 27.1, macOS 27.1, *) {
            modifier(VerticalBarAwareLabelStyle(padding: padding))
        } else {
            self.labelStyle(.titleAndIcon).padding(padding)
        }
    }
}

@available(iOS 27.1, macOS 27.1, *)
private struct VerticalBarAwareLabelStyle: ViewModifier {
    @Environment(\.toolbarVerticalEdge) private var toolbarVerticalEdge
    let padding: CGFloat

    func body(content: Content) -> some View {
        if toolbarVerticalEdge != nil {
            content.labelStyle(.iconOnly)
        } else {
            content.labelStyle(.titleAndIcon).padding(padding)
        }
    }
}

extension ToolbarContent {
    /// Prefers placing the item in the vertical bar (e.g. on iPhone Duo) when one is present.
    ///
    /// Note: the iOS 27.1 `axisBehavior(.verticalPreferred)` modifier cannot be
    /// applied from here on an iOS 15 deployment target: branching inside
    /// `@ToolbarContentBuilder` (`buildEither`) is only available from iOS 16.
    /// Keep this as identity; the vertical-bar behavior is purely cosmetic.
    func adaptiveVerticalPreferred() -> some ToolbarContent {
        self
    }
}

// MARK: - iOS 15 compatibility shims
// The minimum deployment target is iOS 15.0 (for TrollStore jailbreak devices
// that cannot upgrade past 15.x / 16.x). The following wrappers provide the
// iOS 16+ SwiftUI APIs used throughout the app, with reasonable fallbacks.

/// `NavigationStack` replacement; falls back to `NavigationView` on iOS 15.
struct CompatNavigationStack<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
#if os(iOS)
        if #available(iOS 16.0, *) {
            NavigationStack { content }
        } else {
            NavigationView { content }
        }
#else
        NavigationStack { content }
#endif
    }
}

/// `LabeledContent` replacement built from plain HStack, works on all versions
/// while keeping localized label keys.
struct CompatLabeledContent<Content: View, Label: View>: View {
    private let label: Label
    private let content: () -> Content

    private init(label: Label, content: @escaping () -> Content) {
        self.label = label
        self.content = content
    }

    init(_ labelKey: LocalizedStringKey, @ViewBuilder content: @escaping () -> Content) where Label == Text {
        self.init(label: Text(labelKey), content: content)
    }

    init<S: StringProtocol>(_ label: S, @ViewBuilder content: @escaping () -> Content) where Label == Text {
        self.init(label: Text(String(label)), content: content)
    }

    init<S: StringProtocol>(_ labelKey: LocalizedStringKey, value: S) where Content == Text, Label == Text {
        self.init(label: Text(labelKey), content: { Text(value) })
    }

    init<S1: StringProtocol, S2: StringProtocol>(_ label: S1, value: S2) where Content == Text, Label == Text {
        self.init(label: Text(String(label)), content: { Text(value) })
    }

    init(@ViewBuilder content: @escaping () -> Content, @ViewBuilder label: () -> Label) {
        self.init(label: label(), content: content)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            label
            Spacer(minLength: 8)
            content()
                .multilineTextAlignment(.trailing)
        }
    }
}

extension Font {
    /// `Font.monospaced()` (iOS 16+) with a `monospacedDigit()` fallback.
    static func compatMono(_ base: Font) -> Font {
#if os(iOS)
        if #available(iOS 16.0, *) {
            return base.monospaced()
        } else {
            return base.monospacedDigit()
        }
#else
        return base.monospaced()
#endif
    }
}

extension View {
    /// `View.tint(_:)` (iOS 16+) with an `accentColor(_:)` fallback on iOS 15.
    @ViewBuilder
    func compatTint(_ color: Color) -> some View {
#if os(iOS)
        if #available(iOS 16.0, *) {
            self.tint(color)
        } else {
            self.accentColor(color)
        }
#else
        self.tint(color)
#endif
    }

    /// `View.textSelection(.enabled)` (iOS 16+); no-op on iOS 15.
    @ViewBuilder
    func compatTextSelection() -> some View {
#if os(iOS)
        if #available(iOS 16.0, *) {
            self.textSelection(.enabled)
        } else {
            self
        }
#else
        self
#endif
    }

    /// `View.scrollDismissesKeyboard(.immediately)` (iOS 16+); no-op on iOS 15.
    @ViewBuilder
    func compatScrollDismissesKeyboard() -> some View {
#if os(iOS)
        if #available(iOS 16.0, *) {
            self.scrollDismissesKeyboard(.immediately)
        } else {
            self
        }
#else
        self
#endif
    }

    /// `View.formStyle(.grouped)` (iOS 16+); on iOS 15 `Form` already renders
    /// with the grouped appearance, so this is a no-op there.
    @ViewBuilder
    func compatGroupedFormStyle() -> some View {
#if os(iOS)
        if #available(iOS 16.0, *) {
            self.formStyle(.grouped)
        } else {
            self
        }
#else
        self.formStyle(.grouped)
#endif
    }

    /// Resets SF Symbol variants (iOS 16+ environment key); no-op on iOS 15.
    @ViewBuilder
    func compatResetSymbolVariants() -> some View {
#if os(iOS)
        if #available(iOS 16.0, *) {
            self.environment(\.symbolVariants, .none)
        } else {
            self
        }
#else
        self
#endif
    }
}


/// Navigation list row: `NavigationLink(_:value:)` on iOS 16+ (drives
/// `AdaptiveNavigation` via `List(selection:)`), destination-based link on iOS 15.
struct CompatListLink<V: Hashable, D: View>: View {
    let title: LocalizedStringKey
    let value: V
    @ViewBuilder var destination: () -> D

    var body: some View {
        if #available(iOS 16.0, macOS 13.0, *) {
            NavigationLink(title, value: value)
        } else {
            NavigationLink(destination: CompatLazyView(destination())) {
                Text(title)
            }
        }
    }
}

/// Defers building a destination view until the link is activated.
struct CompatLazyView<Content: View>: View {
    let build: () -> Content
    init(_ build: @autoclosure @escaping () -> Content) {
        self.build = build
    }
    var body: Content {
        build()
    }
}

/// Multi-line `TextField(_:text:prompt:axis: .vertical)` (iOS 16+) with the
/// ordinary single-line field as iOS 15 fallback.
struct CompatVerticalTextField: View {
    let titleKey: LocalizedStringKey
    @Binding var text: String
    var promptKey: LocalizedStringKey?

    init(_ titleKey: LocalizedStringKey, text: Binding<String>, prompt: LocalizedStringKey? = nil) {
        self.titleKey = titleKey
        self._text = text
        self.promptKey = prompt
    }

    var body: some View {
        if #available(iOS 16.0, macOS 13.0, *) {
            if let promptKey {
                TextField(titleKey, text: $text, prompt: Text(promptKey), axis: .vertical)
                    .lineLimit(2...4)
            } else {
                TextField(titleKey, text: $text, axis: .vertical)
                    .lineLimit(2...4)
            }
        } else {
            if let promptKey {
                TextField(titleKey, text: $text, prompt: Text(promptKey))
            } else {
                TextField(titleKey, text: $text)
            }
        }
    }
}

/// `ViewThatFits(in: .horizontal)` (iOS 16+); width-threshold fallback on iOS 15.
struct CompatFitsH<Primary: View, Secondary: View>: View {
    @ViewBuilder var primary: () -> Primary
    @ViewBuilder var secondary: () -> Secondary

    var body: some View {
        if #available(iOS 16.0, macOS 13.0, *) {
            ViewThatFits(in: .horizontal) {
                primary()
                secondary()
            }
        } else {
            GeometryReader { proxy in
                if proxy.size.width >= 700 {
                    primary()
                } else {
                    secondary()
                }
            }
        }
    }
}
