import SwiftUI

// mTAPES — choix du pointeur du film : bibliothèque de formes, couleur, taille, effet de clic, halo et ombre.

/// Fenêtre « Pointeur » : le pointeur de toutes les prises (chaque prise peut garder le sien dans Montage).
struct PointerWindow: View {
    @State private var cursor = CursorDefaults.load() ?? FinishingSpec.Cursor()

    var body: some View {
        ZStack(alignment: .top) {
            Socle.C.bg.ignoresSafeArea()
            VStack(alignment: .leading, spacing: Socle.M.space4) {
                Text(branded: "mTAPES").socle(Socle.T.display).foregroundStyle(Socle.C.textStrong)
                PointerPanel(cursor: cursor, isDefault: true) { c in cursor = c; try? CursorDefaults.save(c) }
                Text(L.t("ptr.window.hint")).socle(Socle.T.meta).foregroundStyle(Socle.C.textSubtle).fixedSize(horizontal: false, vertical: true)
            }
            .padding(Socle.M.space6)
        }
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { cursor = CursorDefaults.load() ?? FinishingSpec.Cursor() }      // a pu changer dans Montage
    }
}

struct PointerPanel: View {
    let cursor: FinishingSpec.Cursor
    var isDefault = false                              // fenêtre « Pointeur » : le choix vaut déjà pour toutes les prises
    let set: (FinishingSpec.Cursor) -> Void
    @State private var defaults: FinishingSpec.Cursor? = CursorDefaults.load()

    static let palette: [(name: String, rgb: [Double])] = [
        ("white", [1, 1, 1]), ("black", [0.07, 0.07, 0.08]), ("amber", [0.984, 0.749, 0.141]), ("orange", [0.976, 0.451, 0.086]),
        ("red", [0.957, 0.247, 0.369]), ("violet", [0.545, 0.361, 0.965]), ("blue", [0.055, 0.647, 0.914]), ("green", [0.133, 0.773, 0.369]),
    ]
    static let sizes: [(key: String, percent: Double)] = [("s", 100), ("m", 140), ("l", 200), ("xl", 270)]

    private func change(_ edit: (inout FinishingSpec.Cursor) -> Void) {
        var c = cursor
        c.style = c.styleValue.rawValue                  // un pointeur choisi ici est conservé quand le montage est recalculé
        edit(&c)
        set(c)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Socle.M.space3) {
            HStack {
                Text(L.t("ptr.title")).socle(Socle.T.label).foregroundStyle(Socle.C.textMuted)
                Spacer()
            }
            .overlay(alignment: .trailing) {
                Toggle("", isOn: Binding(get: { cursor.show }, set: { v in change { $0.show = v } }))
                    .toggleStyle(.switch).tint(Socle.C.accentFill).labelsHidden().accessibilityLabel(L.t("ptr.show"))
            }
            if cursor.show {
                stage
                styles
                labeled(L.t("ptr.color")) { colors }
                labeled(L.t("ptr.size")) {
                    SocleSegmented(options: Self.sizes.map(\.key), selection: Self.sizes.min { abs($0.percent - cursor.sizePercent) < abs($1.percent - cursor.sizePercent) }!.key,
                                   label: { L.t("ptr.size." + $0) }) { k in change { $0.sizePercent = Self.sizes.first { $0.key == k }!.percent } }
                }
            }
            labeled(L.t("ptr.click")) {
                SocleSegmented(options: ClickEffect.allCases, selection: cursor.clickValue, label: { L.t("ptr.click." + $0.rawValue) }) { e in
                    change { $0.click = e.rawValue; $0.ripple = e != .none }
                }
            }
            if cursor.show {
                VStack(alignment: .leading, spacing: Socle.M.space1) {
                    SwitchRow(title: L.t("ptr.halo"), isOn: Binding(get: { cursor.halo ?? false }, set: { v in change { $0.halo = v } }))
                    SwitchRow(title: L.t("ptr.shadow"), isOn: Binding(get: { cursor.shadow ?? false }, set: { v in change { $0.shadow = v } }))
                }
            }
            if !isDefault { HStack {
                if defaults == cursor {
                    Text(L.t("ptr.isdefault")).socle(Socle.T.meta).foregroundStyle(Socle.C.textSubtle).frame(height: 28)
                } else {
                    Button(L.t("ptr.default")) { var c = cursor; c.style = c.styleValue.rawValue; try? CursorDefaults.save(c); set(c); defaults = c }
                        .buttonStyle(SocleButtonStyle(.secondary, height: 28)).fixedSize()
                }
                Spacer(minLength: 0)
            } }
        }
    }

    private func labeled<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: Socle.M.space1_5) {
            Text(title).socle(Socle.T.meta).foregroundStyle(Socle.C.textSubtle)
            content()
        }
    }

    /// Le pointeur sur fond clair et sur fond sombre, avec ses effets.
    private var stage: some View {
        HStack(spacing: 0) {
            ForEach([0.94, 0.13], id: \.self) { g in
                Color(white: g)
                    .overlay { art(cursor, size: CGSize(width: 180, height: 104), height: 22 * cursor.sizePercent / 140, effects: true) }
                    .clipped()
            }
        }
        .frame(height: 104)
        .clipShape(RoundedRectangle(cornerRadius: Socle.M.radiusMd, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Socle.M.radiusMd, style: .continuous).strokeBorder(Socle.C.border, lineWidth: 1))
        .accessibilityHidden(true)
    }

    private var styles: some View {
        Grid(horizontalSpacing: Socle.M.space2, verticalSpacing: Socle.M.space2) {
            ForEach([0, 4], id: \.self) { start in
                GridRow {
                    ForEach(CursorStyle.allCases[start..<start + 4], id: \.self) { s in tile(s) }
                }
            }
        }
    }

    private func tile(_ s: CursorStyle) -> some View {
        let on = cursor.styleValue == s
        var c = cursor
        c.style = s.rawValue; c.halo = false; c.shadow = false
        return Button { change { $0.style = s.rawValue } } label: {
            VStack(spacing: 0) {
                art(c, size: CGSize(width: 60, height: 44), height: 24, effects: false)
                Text(L.t("ptr.style." + s.rawValue)).socle(Socle.T.meta).foregroundStyle(on ? Socle.C.textStrong : Socle.C.textMuted).lineLimit(1).minimumScaleFactor(0.85)
            }
            .padding(.vertical, Socle.M.space2)
            .frame(maxWidth: .infinity)
            .background(on ? Socle.C.surfaceSelected : Socle.C.bgSunken, in: RoundedRectangle(cornerRadius: Socle.M.radius))
            .overlay(RoundedRectangle(cornerRadius: Socle.M.radius).strokeBorder(on ? Socle.C.accent : .clear, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var colors: some View {
        HStack(spacing: Socle.M.space2) {
            ForEach(Self.palette, id: \.name) { p in
                let on = zip(cursor.rgb, p.rgb).allSatisfy { abs($0 - $1) < 0.01 }
                Button { change { $0.color = p.rgb } } label: {
                    Circle().fill(Color(.sRGB, red: p.rgb[0], green: p.rgb[1], blue: p.rgb[2]))
                        .overlay(Circle().strokeBorder(Socle.C.borderControl, lineWidth: 1))
                        .padding(3)
                        .overlay(Circle().strokeBorder(on ? Socle.C.accent : .clear, lineWidth: 2))
                        .frame(width: 28, height: 28).contentShape(Circle())
                }
                .buttonStyle(.plain).accessibilityLabel(L.t("ptr.color." + p.name)).accessibilityAddTraits(on ? .isSelected : [])
            }
            ColorPicker("", selection: Binding(
                get: { Color(.sRGB, red: cursor.rgb[0], green: cursor.rgb[1], blue: cursor.rgb[2]) },
                set: { v in
                    guard let n = NSColor(v).usingColorSpace(.sRGB) else { return }
                    change { $0.color = [n.redComponent, n.greenComponent, n.blueComponent].map { (Double($0) * 1000).rounded() / 1000 } }
                }), supportsOpacity: false)
                .labelsHidden().accessibilityLabel(L.t("ptr.color.custom")).help(L.t("ptr.color.custom"))
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder private func art(_ c: FinishingSpec.Cursor, size: CGSize, height: CGFloat, effects: Bool) -> some View {
        if let img = CursorArt.preview(c, size: CGSize(width: size.width * 2, height: size.height * 2), height: height * 2, effects: effects) {
            Image(decorative: img, scale: 2).frame(width: size.width, height: size.height)
        }
    }
}
