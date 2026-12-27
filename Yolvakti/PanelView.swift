import SwiftUI
import YolvaktiCore

/// Denetim Merkezi düzeninde, her biri kendi camında duran karolar.
struct PanelView: View {
    @Bindable var model: AppModel
    let presentation: PanelPresentation
    @Namespace private var glass

    private let gap: CGFloat = 10
    private let tileHeight: CGFloat = 64

    var body: some View {
        // Aynı kimliği taşıyan camlar sayfa değişince birbirine dönüşür.
        GlassEffectContainer(spacing: 4) {
            if presentation.showsSettings {
                PanelSettings(model: model, glass: glass) { show(settings: false) }
            } else {
                home
            }
        }
        .foregroundStyle(.white)
        .padding(12)
        .frame(width: 324)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func show(settings: Bool) {
        withAnimation(.spring(duration: 0.45, bounce: 0.18)) { presentation.showsSettings = settings }
    }

    private var home: some View {
        VStack(spacing: gap) {
            if model.settings.destination == nil {
                welcome
            } else {
                HStack(spacing: gap) {
                    duration
                    VStack(spacing: gap) {
                        watchToggle
                        HStack(spacing: gap) {
                            measureButton.glassTile(.circle, interactive: true)
                            RoundButton(title: "Ayarlar", symbol: "gearshape.fill") { show(settings: true) }
                                .glassTile(.circle, interactive: true, id: "gezinme", in: glass)
                        }
                    }
                }
                threshold
                status
            }
        }
    }

    // MARK: Karolar

    private var duration: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(model.settings.destination?.name ?? "").font(.system(size: 13, weight: .semibold)).lineLimit(2)
            Spacer(minLength: 4)
            if let minutes = model.snapshot?.apple.minutes {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(verbatim: "\(minutes)").font(.system(size: 42, weight: .semibold, design: .rounded)).monospacedDigit()
                        .contentTransition(.numericText()).animation(.snappy, value: minutes)
                    Text("dk").font(.system(size: 15, weight: .medium)).foregroundStyle(.secondary)
                }
                .foregroundStyle(minutes < model.settings.thresholdMinutes ? Color.green : .primary)
            } else {
                Text(model.snapshot?.apple.problem ?? String(localized: "Henüz ölçülmedi")).font(.system(size: 13)).foregroundStyle(.secondary)
            }
            if let snapshot = model.snapshot {
                Text("Son ölçüm \(snapshot.measuredText())").font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: tileHeight * 2 + gap)
        .glassTile(.rect(cornerRadius: 26), id: "guzergah", in: glass)
        .accessibilityElement(children: .combine)
    }

    private var watchToggle: some View {
        let isOn = !model.settings.isPaused
        return Button { model.settings.isPaused.toggle() } label: {
            HStack(spacing: 10) {
                Image(systemName: isOn ? "bell.fill" : "bell.slash.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(isOn ? Color.selected : .white)
                    .frame(width: 38, height: 38)
                    .background(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.white.opacity(0.18)), in: .circle)
                VStack(alignment: .leading, spacing: 1) {
                    Text("İzleme").font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.75)
                    Text(isOn ? "Açık" : "Kapalı").font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 13)
            .frame(maxWidth: .infinity)
            .frame(height: tileHeight)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .glassTile(.capsule, interactive: true)
        .accessibilityLabel("İzleme")
        .accessibilityValue(isOn ? "Açık" : "Kapalı")
    }

    private var measureButton: some View {
        RoundButton(title: "Şimdi Ölç", symbol: "arrow.clockwise", isBusy: model.isMeasuring, action: model.measureNow)
    }

    private var threshold: some View {
        let minutes = model.settings.thresholdMinutes
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Uyarı eşiği").font(.system(size: 13, weight: .semibold))
                Spacer()
                Text("\(minutes) dk").font(.system(size: 13)).monospacedDigit().foregroundStyle(.secondary)
            }
            Slider(value: Binding { Double(model.settings.thresholdMinutes) } set: { value in
                let rounded = Int((value / 5).rounded()) * 5
                if rounded != model.settings.thresholdMinutes { model.settings.thresholdMinutes = rounded }
            }, in: 5...Double(max(120, minutes))) {
                Text("Uyarı eşiği")
            } minimumValueLabel: {
                Image(systemName: "hare.fill").font(.system(size: 11))
            } maximumValueLabel: {
                Image(systemName: "tortoise.fill").font(.system(size: 11))
            }
            .labelsHidden()
            .tint(.white)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .glassTile(.rect(cornerRadius: 24), id: "zaman", in: glass)
    }

    private var status: some View {
        HStack(spacing: gap) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Nereden: \(model.settings.origin?.name ?? String(localized: "Bulunduğum konum"))").lineLimit(1)
                if let problem = model.problem {
                    Text(problem).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(model.statusText).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                }
            }
            .font(.system(size: 11, weight: .medium))
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .glassTile(.rect(cornerRadius: 22), id: "alt", in: glass)
            quitButton
        }
    }

    private var welcome: some View {
        VStack(spacing: gap) {
            VStack(spacing: 10) {
                Image(systemName: "mappin.and.ellipse").font(.system(size: 28)).foregroundStyle(.secondary)
                Text("Nereye gidiyorsunuz?").font(.system(size: 15, weight: .semibold))
                Text("Hedefinizi seçin, yol kısalınca haber verelim.").font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .padding(20)
            .frame(maxWidth: .infinity)
            .glassTile(.rect(cornerRadius: 26))
            HStack(spacing: gap) {
                Button { show(settings: true) } label: {
                    Text("Hedef Seç").font(.system(size: 13, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 44).contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .glassTile(.capsule, interactive: true, tint: .blue)
                quitButton
            }
        }
    }

    private var quitButton: some View {
        RoundButton(title: "Çık", symbol: "power", size: 44) { NSApp.terminate(nil) }
            .glassTile(.circle, interactive: true)
    }
}
