import SwiftUI
import WidgetKit
import YolvaktiCore

struct Entry: TimelineEntry {
    let date: Date
    let snapshot: Snapshot?
    var isStale: Bool { snapshot.map { date.timeIntervalSince($0.measuredAt) >= Provider.staleAfter } ?? false }
}

/// Makes no network requests; shows the last reading saved by the app, which reloads it after every measurement.
struct Provider: TimelineProvider {
    static let staleAfter: TimeInterval = 30 * 60

    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, snapshot: Snapshot(destinationName: String(localized: "Home"), thresholdMinutes: 35, measuredAt: .now,
                                             apple: Reading(seconds: 32 * 60), google: nil))
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : Entry(date: .now, snapshot: SharedStore().snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let snapshot = SharedStore().snapshot
        var entries = [Entry(date: .now, snapshot: snapshot)]
        if let staleDate = snapshot?.measuredAt.addingTimeInterval(Self.staleAfter), staleDate > .now {
            entries.append(Entry(date: staleDate, snapshot: snapshot))
        }
        completion(Timeline(entries: entries, policy: .never))
    }
}

struct WidgetView: View {
    let entry: Entry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let snapshot = entry.snapshot {
                VStack(alignment: .leading, spacing: 6) {
                    Label(snapshot.destinationName, systemImage: "mappin.circle.fill")
                        .font(.caption.weight(.semibold)).lineLimit(1)
                    Spacer(minLength: 0)
                    if family == .systemSmall {
                        row("Apple", snapshot.apple, snapshot.thresholdMinutes)
                        if let google = snapshot.google { row("Google", google, snapshot.thresholdMinutes) }
                    } else {
                        HStack(spacing: 28) {
                            column("Apple", snapshot.apple, snapshot.thresholdMinutes)
                            if let google = snapshot.google { column("Google", google, snapshot.thresholdMinutes) }
                        }
                    }
                    Spacer(minLength: 0)
                    Group {
                        let measured = snapshot.measuredText(relativeTo: entry.date)
                        if entry.isStale {
                            Text("Last checked \(measured) · Alert \(snapshot.thresholdMinutes) min")
                        } else {
                            Text("\(measured) · Alert \(snapshot.thresholdMinutes) min")
                        }
                    }
                        .font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(spacing: 8) {
                    Image("Logo")
                    Text("No reading yet").font(.caption)
                }
                .foregroundStyle(.secondary)
            }
        }
        .widgetURL(URL(string: "yolvakti://measure"))
        .containerBackground(.background, for: .widget)
    }

    private func row(_ title: String, _ reading: Reading, _ threshold: Int) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Spacer()
            value(reading, threshold, size: 24)
        }
    }

    private func column(_ title: String, _ reading: Reading, _ threshold: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            value(reading, threshold, size: 34)
        }
    }

    private func value(_ reading: Reading, _ threshold: Int, size: CGFloat) -> some View {
        Text(reading.minutes.map { String(localized: "\($0) min") } ?? "—")
            .font(.system(size: size, weight: .semibold, design: .rounded)).monospacedDigit()
            .lineLimit(1).minimumScaleFactor(0.6)
            .contentTransition(.numericText())
            .foregroundStyle(entry.isStale ? Color.secondary : (reading.minutes ?? .max) <= threshold ? .green : .primary)
    }
}

@main
struct YolvaktiWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "YolvaktiWidget", provider: Provider()) { WidgetView(entry: $0) }
            .configurationDisplayName("Yolvakti")
            .description("Current driving time to your destination.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}
