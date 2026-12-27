import MapKit
import ServiceManagement
import SwiftUI
import YolvaktiCore

/// Panelin ayarlar sayfası. Uyarı eşiği ana sayfadaki kaydırıcıdadır.
struct PanelSettings: View {
    @Bindable var model: AppModel
    let glass: Namespace.ID
    let goBack: () -> Void
    @State private var usesChosenOrigin: Bool
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled

    init(model: AppModel, glass: Namespace.ID, goBack: @escaping () -> Void) {
        self.model = model
        self.glass = glass
        self.goBack = goBack
        usesChosenOrigin = model.settings.origin != nil
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                RoundButton(title: "Geri", symbol: "chevron.left", size: 44, action: goBack)
                    .glassTile(.circle, interactive: true, id: "gezinme", in: glass)
                Text("Ayarlar").font(.system(size: 15, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .glassTile(.capsule)
            }
            tile(route, "guzergah")
            tile(schedule, "zaman")
            tile(login, "alt")
        }
        .font(.system(size: 13))
    }

    private func tile(_ content: some View, _ id: String) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassTile(.rect(cornerRadius: 24), id: id, in: glass)
    }

    private var route: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Nereden").fontWeight(.semibold)
                Spacer()
                Picker("Nereden", selection: $usesChosenOrigin) {
                    Text("Bulunduğum konum").tag(false)
                    Text("Başka bir yer").tag(true)
                }
                .labelsHidden().fixedSize()
                .onChange(of: usesChosenOrigin) { _, chosen in
                    if !chosen, model.settings.origin != nil {
                        model.settings.origin = nil
                        model.measureNow()
                    }
                }
            }
            if usesChosenOrigin {
                if let origin = model.settings.origin {
                    PlaceRow(place: origin)
                } else {
                    Text("Yer seçene kadar bulunduğunuz konum kullanılır.").font(.system(size: 11)).foregroundStyle(.secondary)
                }
                PlaceSearch(prompt: "Başlangıç ara") { place in
                    model.settings.origin = place
                    model.measureNow()
                }
            }
            Divider()
            Text("Nereye").fontWeight(.semibold)
            if let destination = model.settings.destination { PlaceRow(place: destination) }
            PlaceSearch(prompt: "Hedef ara") { place in
                model.settings.destination = place
                model.requestNotificationPermission()
                // İzin penceresi ve ilk süre, izleme saatini beklemeden gelsin.
                model.measureNow()
            }
        }
    }

    private var schedule: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("İzleme zamanı").fontWeight(.semibold)
            HStack(spacing: 0) {
                ForEach(orderedWeekdays, id: \.self) { day in
                    DayButton(title: Calendar.current.shortWeekdaySymbols[day - 1], isOn: model.settings.weekdays.contains(day)) {
                        model.settings.weekdays.formSymmetricDifference([day])
                    }
                    if day != orderedWeekdays.last { Spacer(minLength: 0) }
                }
            }
            HStack(spacing: 6) {
                DatePicker("Başlangıç", selection: time(\.startMinute), displayedComponents: .hourAndMinute).labelsHidden()
                Text(verbatim: "–").foregroundStyle(.secondary)
                DatePicker("Bitiş", selection: time(\.endMinute), displayedComponents: .hourAndMinute).labelsHidden()
            }
            HStack {
                Text("Ölçüm sıklığı")
                Spacer()
                Picker("Ölçüm sıklığı", selection: $model.settings.intervalMinutes) {
                    ForEach([3, 5, 10, 15], id: \.self) { Text("\($0) dakikada bir").tag($0) }
                }
                .labelsHidden().fixedSize()
            }
        }
    }

    private var login: some View {
        Toggle(isOn: $opensAtLogin) {
            Text("Oturum açılınca başlat").frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch).controlSize(.small)
        .onChange(of: opensAtLogin) { _, enabled in
            guard enabled != (SMAppService.mainApp.status == .enabled) else { return }
            do {
                if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch { opensAtLogin = !enabled }
        }
    }

    private var orderedWeekdays: [Int] { (0..<7).map { ($0 + Calendar.current.firstWeekday - 1) % 7 + 1 } }

    private func time(_ path: WritableKeyPath<WatchSettings, Int>) -> Binding<Date> {
        Binding {
            let minute = model.settings[keyPath: path]
            return Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: .now) ?? .now
        } set: {
            let parts = Calendar.current.dateComponents([.hour, .minute], from: $0)
            model.settings[keyPath: path] = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        }
    }
}

/// Açık gün, Denetim Merkezi'ndeki gibi beyaz daire ve koyu mavi yazıyla görünür.
private struct DayButton: View {
    let title: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(.system(size: 13, weight: isOn ? .bold : .medium))
                .foregroundStyle(isOn ? Color.selected : .white)
                .frame(width: 37, height: 37)
                .background(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.white.opacity(0.18)), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct PlaceRow: View {
    let place: Destination

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(place.name).lineLimit(1)
            Text(place.address).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PlaceSearch: View {
    let prompt: LocalizedStringKey
    let onChoose: (Destination) -> Void
    @State private var query = ""
    @State private var results: [Destination] = []
    @State private var message: String?

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(prompt, text: $query, prompt: Text(verbatim: "")).textFieldStyle(.plain).onSubmit(search)
                // Sistemin kendi ipucu yazısı camın üstünde fazla koyu kalıyor.
                .background(alignment: .leading) {
                    if query.isEmpty { Text(prompt).foregroundStyle(.white.opacity(0.7)).accessibilityHidden(true) }
                }
        }
        .padding(.horizontal, 10)
        .frame(height: 30)
        .background(.white.opacity(0.14), in: .capsule)
        ForEach(results, id: \.coordinate.latitude) { result in
            Button {
                results = []
                query = ""
                onChoose(result)
            } label: { PlaceRow(place: result).contentShape(.rect) }.buttonStyle(.plain)
        }
        if let message { Text(message).font(.system(size: 11)).foregroundStyle(.secondary) }
    }

    private func search() {
        guard !query.isEmpty else { return }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        message = String(localized: "Aranıyor…")
        Task {
            let items = (try? await MKLocalSearch(request: request).start().mapItems) ?? []
            results = items.prefix(4).map {
                Destination(name: $0.name ?? query, address: $0.address?.fullAddress ?? "", coordinate: Coordinate($0.location))
            }
            message = results.isEmpty ? String(localized: "Sonuç bulunamadı") : nil
        }
    }
}
