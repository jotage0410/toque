// The three steps of the welcome window (WelcomeWindowController.swift).

import AppKit
import Combine
import SwiftUI

struct WelcomeView: View {
    static let size = CGSize(width: 720, height: 540)

    @ObservedObject var model: WelcomeModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                page
                    .id(model.step)
                    .transition(pageTransition)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.horizontal, 44)
            .padding(.top, 18)
            .clipped()

            footer
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }

    @ViewBuilder private var page: some View {
        switch model.step {
        case .intro: WelcomeIntroPage(model: model)
        case .access: WelcomeAccessPage(model: model)
        case .bar: WelcomeBarPage(model: model)
        }
    }

    private var pageTransition: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(insertion: .opacity.combined(with: .offset(x: 18)), removal: .opacity)
    }

    private func go(to step: WelcomeModel.Step) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) { model.step = step }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            WelcomeStepMeter(step: model.step, accessDone: model.trusted)
            Spacer()
            if let previous = WelcomeModel.Step(rawValue: model.step.rawValue - 1) {
                Button(action: { go(to: previous) }) { Text("Back").frame(minWidth: 64) }
                    .controlSize(.large)
            }
            if let next = WelcomeModel.Step(rawValue: model.step.rawValue + 1) {
                Button(action: { go(to: next) }) { Text("Continue").frame(minWidth: 96) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
            } else {
                Button(action: model.finish) { Text("Start Using Toque").frame(minWidth: 96) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .overlay(Divider(), alignment: .top)
    }
}

// MARK: - Shared pieces

private enum WelcomeStyle {
    static let title = Font.system(size: 28, weight: .bold)
    static let body = Font.system(size: 14)
    static let note = Font.system(size: 12)
    static let label = Font.system(size: 12, weight: .semibold)
    static let panel = Color.primary.opacity(0.045)
    static let hairline = Color.primary.opacity(0.1)
}

private struct WelcomeTitle: View {
    let title: Text
    let message: Text

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            title
                .font(WelcomeStyle.title)
                .tracking(-0.4)
            message
                .font(WelcomeStyle.body)
                .foregroundColor(.secondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 600, alignment: .leading)
        }
    }
}

/// Three short segments: done, current, to come. The Accessibility segment turns green once allowed.
private struct WelcomeStepMeter: View {
    let step: WelcomeModel.Step
    let accessDone: Bool

    var body: some View {
        HStack(spacing: 5) {
            ForEach(WelcomeModel.Step.allCases, id: \.self) { item in
                Capsule()
                    .fill(color(for: item))
                    .frame(width: item == step ? 26 : 14, height: 4)
            }
        }
        .animation(.easeOut(duration: 0.2), value: step)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: String(format: NSLocalizedString("Step %ld of %ld", bundle: L10n.bundle, comment: "Welcome progress; step number, step count"), step.rawValue + 1, WelcomeModel.Step.allCases.count)))
    }

    private func color(for item: WelcomeModel.Step) -> Color {
        if item == .access && accessDone && item != step { return .green }
        return item.rawValue <= step.rawValue ? .accentColor : WelcomeStyle.hairline
    }
}

// MARK: - 1. What Toque is

private struct WelcomeIntroPage: View {
    @ObservedObject var model: WelcomeModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showcase = 0
    private let timer = Timer.publish(every: 3.4, on: .main, in: .common).autoconnect()

    private var showcasePresets: [BuiltInPreset] { BuiltInPreset.allCases.filter { $0.data != nil } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            stage
            WelcomeTitle(
                title: Text("Welcome to Toque"),
                message: Text("Toque puts your own buttons on the Touch Bar: shortcuts, sliders, scripts, live status from your tools, and themes you share as a file.")
            )
            .padding(.top, 30)
            VStack(alignment: .leading, spacing: 13) {
                WelcomeFeature(symbol: "slider.horizontal.3", text: Text("Arrange items by dragging in Customize Touch Bar."))
                WelcomeFeature(symbol: "dot.radiowaves.left.and.right", text: Text("Show live status from Claude Code, CI or any script."))
                WelcomeFeature(symbol: "paintpalette", text: Text("Switch themes from the menu, or write your own in JSON."))
            }
            .padding(.top, 24)
        }
        .onReceive(timer) { _ in
            guard !reduceMotion, showcasePresets.count > 1 else { return }
            withAnimation(.easeInOut(duration: 0.6)) { showcase = (showcase + 1) % showcasePresets.count }
        }
    }

    /// The built-in bars in turn, each in its own theme.
    private var stage: some View {
        let presets = showcasePresets
        let preset = presets.isEmpty ? nil : presets[showcase % presets.count]
        let items = preset.map { model.items(of: .preset($0)) } ?? []
        return VStack(spacing: 12) {
            ZStack {
                BarSketchView(items: items, theme: BarSketchTheme.resolve(items: items, override: nil), maxScale: 1.1)
                    .id(showcase)
                    .transition(.opacity)
            }
            .frame(height: 52)
            if let preset = preset {
                Text(verbatim: preset.title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)
                    .id("caption-\(showcase)")
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(WelcomeStyle.panel))
    }
}

private struct WelcomeFeature: View {
    let symbol: String
    let text: Text

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.accentColor)
                .frame(width: 18)
            text
                .font(WelcomeStyle.body)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - 2. Accessibility

private struct WelcomeAccessPage: View {
    @ObservedObject var model: WelcomeModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Image(systemName: "hand.point.up.left")
                .font(.system(size: 24, weight: .medium))
                .foregroundColor(.accentColor)
                .frame(width: 52, height: 52)
                .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Color.accentColor.opacity(0.12)))
                .padding(.top, 14)
            WelcomeTitle(
                title: Text("Allow Accessibility"),
                message: Text("Toque presses keys for you: Escape, media keys and the shortcuts on your buttons. macOS asks you to allow this once.")
            )
            .padding(.top, 22)
            status
                .padding(.top, 28)
            Text("In the list, turn on Toque. If it is not there, click + and choose Toque in Applications. You can skip this and allow it later.")
                .font(WelcomeStyle.note)
                .foregroundColor(.secondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 600, alignment: .leading)
                .padding(.top, 14)
                .opacity(model.trusted ? 0 : 1)
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: model.trusted)
    }

    private var status: some View {
        HStack(spacing: 14) {
            Image(systemName: model.trusted ? "checkmark.circle.fill" : "circle.dashed")
                .font(.system(size: 24, weight: .regular))
                .foregroundColor(model.trusted ? .green : .secondary)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 3) {
                if model.trusted {
                    Text("Toque is allowed").font(.system(size: 14, weight: .semibold))
                    Text("Everything is ready. You can continue.").font(WelcomeStyle.note).foregroundColor(.secondary)
                } else {
                    Text("Not allowed yet").font(.system(size: 14, weight: .semibold))
                    Text("This page notices by itself when you turn Toque on.").font(WelcomeStyle.note).foregroundColor(.secondary)
                }
            }
            Spacer(minLength: 12)
            if !model.trusted {
                Button(action: model.openAccessibilitySettings) { Text("Open Accessibility Settings") }
                    .controlSize(.large)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(WelcomeStyle.panel))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(model.trusted ? Color.green.opacity(0.45) : Color.clear, lineWidth: 1))
    }
}

// MARK: - 3. Starting bar and theme

private struct WelcomeBarPage: View {
    @ObservedObject var model: WelcomeModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WelcomeTitle(
                title: Text("Choose a starting bar"),
                message: Text("You can change everything later in Customize Touch Bar or in the Presets menu.")
            )
            BarSketchView(items: model.previewItems, theme: model.previewTheme, maxScale: 1)
                .frame(height: 50)
                .padding(.top, 20)
                .animation(.easeOut(duration: 0.2), value: model.bar)
            Text("Bar")
                .font(WelcomeStyle.label)
                .foregroundColor(.secondary)
                .padding(.top, 20)
            // Same height for every card: the row takes the tallest card's height, the cards fill it.
            HStack(alignment: .top, spacing: 10) {
                ForEach(model.barChoices) { choice in
                    WelcomeBarCard(title: model.title(of: choice), summary: model.summary(of: choice), selected: model.bar == choice) {
                        model.bar = choice
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)
            Text("Theme")
                .font(WelcomeStyle.label)
                .foregroundColor(.secondary)
                .padding(.top, 18)
            HStack(alignment: .top, spacing: 12) {
                ForEach(model.themeChoices, id: \.self) { name in
                    WelcomeThemeSwatch(title: model.themeTitle(name), theme: model.sketchTheme(name), selected: model.theme == name) {
                        model.theme = name
                    }
                }
            }
            .padding(.top, 8)
            Text(verbatim: model.changeNote)
                .font(WelcomeStyle.note)
                .foregroundColor(.secondary)
                .padding(.top, 16)
        }
    }
}

private struct WelcomeBarCard: View {
    let title: String
    let summary: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(verbatim: title).font(.system(size: 13, weight: .semibold))
                    Spacer(minLength: 0)
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 13))
                        .foregroundColor(selected ? .accentColor : Color.secondary.opacity(0.5))
                }
                Text(verbatim: summary)
                    .font(.system(size: 11.5))
                    .foregroundColor(.secondary)
                    .lineSpacing(1.5)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 84, maxHeight: .infinity, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(selected ? Color.accentColor.opacity(0.09) : WelcomeStyle.panel))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(selected ? Color.accentColor : WelcomeStyle.hairline, lineWidth: selected ? 1.5 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct WelcomeThemeSwatch: View {
    let title: String
    let theme: BarSketchTheme
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous).fill(theme.background)
                    HStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: min(theme.cornerRadius, 8) * 0.5, style: .continuous)
                            .fill(theme.button)
                            .overlay(RoundedRectangle(cornerRadius: min(theme.cornerRadius, 8) * 0.5, style: .continuous)
                                .strokeBorder(theme.border ?? .clear, lineWidth: theme.border == nil ? 0 : 1))
                            .frame(width: 18, height: 16)
                        Capsule().fill(theme.track).frame(width: 20, height: 3)
                    }
                }
                .frame(width: 62, height: 30)
                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Color.primary.opacity(0.12), lineWidth: 1))
                .padding(3)
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(selected ? Color.accentColor : Color.clear, lineWidth: 2))
                Text(verbatim: title)
                    .font(.system(size: 11, weight: selected ? .semibold : .regular))
                    .foregroundColor(selected ? .primary : .secondary)
                    .lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
