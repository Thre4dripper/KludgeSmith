import SwiftUI
import S98Kit

struct DailyCardEditor: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var results: [Place] = []
    @State private var searching = false
    @State private var searchError: String?

    var body: some View {
        @Bindable var model = model
        let cfg = model.config.dateCard
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 18) {
                Card("Preview", symbol: "calendar",
                     trailing: AnyView(Chip(text: cfg.animated ? "Animated · 6 frames" : "Still · 1 frame", symbol: "film.stack"))) {
                    TimelineView(.periodic(from: .now, by: cfg.animated ? 0.5 : 60)) { ctx in
                        let phase = cfg.animated ? (ctx.date.timeIntervalSinceReferenceDate / 3).truncatingRemainder(dividingBy: 1) : 0
                        DailyCardView(cfg: cfg, data: model.cardData(), phase: phase)
                            .scaleEffect(1.75)
                            .frame(width: 320 * 1.75, height: 172 * 1.75)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.stroke))
                    }
                    HStack(spacing: 10) {
                        Button { Task { await model.uploadDateCard() } } label: {
                            Label(model.screenMode == .card ? "Upload now" : "Use the daily card", systemImage: "arrow.up.circle.fill")
                        }
                            .buttonStyle(.pillPrimary).disabled(model.isUploading)
                        Button { exportPNG() } label: { Label("Export PNG…", systemImage: "square.and.arrow.up") }.buttonStyle(.pill)
                        Spacer()
                        if let last = cfg.lastUploadedAt {
                            Text("Last upload \(last.formatted(date: .abbreviated, time: .shortened))").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }

                Card("Automatic", symbol: "clock.arrow.circlepath") {
                    SettingRow(symbol: "arrow.triangle.2.circlepath", title: "Keep it updated", subtitle: "Re-renders the card with fresh data and uploads it.") {
                        Toggle("", isOn: $model.config.dateCard.enabled).toggleStyle(.switch).labelsHidden()
                            .onChange(of: model.config.dateCard.enabled) { _, on in if on { Task { await model.dailyDateCardIfNeeded() } } }
                    }
                    Picker("How often", selection: $model.config.dateCard.refresh) {
                        ForEach(DailyCardConfig.Refresh.allCases) { Text($0.rawValue).tag($0) }
                    }
                    SettingRow(symbol: "sparkles", title: "Animate background", subtitle: "6 frames, about 80 s per upload.") {
                        Toggle("", isOn: $model.config.dateCard.animated).toggleStyle(.switch).labelsHidden()
                    }
                    Text("The card lives on the screen's picture page. The keyboard's own clock page stays as it is.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .frame(width: 400)
            }

            Card("Layout", symbol: "rectangle.3.group") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 12)], spacing: 12) {
                    ForEach(DailyCardConfig.Layout.allCases) { l in
                        var c = cfg
                        let _ = { c.layout = l; c.animated = false }()
                        Tile(selected: cfg.layout == l, action: { model.config.dateCard.layout = l }) {
                            VStack(spacing: 6) {
                                DailyCardView(cfg: c, data: model.cardData())
                                    .scaleEffect(0.48).frame(width: 320 * 0.48, height: 172 * 0.48)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                Text(l.rawValue).font(.caption.weight(.semibold))
                            }
                        }
                    }
                }
            }

            HStack(alignment: .top, spacing: 18) {
                Card("Theme", symbol: "paintpalette") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 74), spacing: 10)], spacing: 10) {
                        ForEach(DailyCardConfig.Theme.allCases) { t in
                            let pal = CardPalette.of(t)
                            Button { model.config.dateCard.style = t } label: {
                                VStack(spacing: 5) {
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .fill(LinearGradient(colors: pal.background, startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .overlay(Circle().fill(pal.accent).frame(width: 10, height: 10).offset(x: 16, y: -9))
                                        .frame(height: 40)
                                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(cfg.style == t ? Color.white : Color.white.opacity(0.1), lineWidth: cfg.style == t ? 2 : 1))
                                    Text(t.rawValue).font(.caption2.weight(.medium)).foregroundStyle(cfg.style == t ? .primary : .secondary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Divider().opacity(0.3)
                    SettingRow(symbol: "eyedropper", title: "Custom accent colour") {
                        HStack {
                            if cfg.customAccent {
                                ColorPicker("", selection: Binding(get: { cfg.accent.color }, set: { let v = RGB($0); if !v.isClose(to: cfg.accent) { model.config.dateCard.accent = v } }), supportsOpacity: false)
                                    .labelsHidden()
                            }
                            Toggle("", isOn: $model.config.dateCard.customAccent).toggleStyle(.switch).labelsHidden()
                        }
                    }
                    HStack {
                        Text("Font").font(.callout)
                        Spacer()
                        PillPicker(options: DailyCardConfig.FontStyle.allCases, selection: $model.config.dateCard.font) { $0.rawValue }
                    }
                    Picker("Date format", selection: $model.config.dateCard.format) {
                        ForEach(DailyCardConfig.Format.allCases) { Text($0.rawValue).tag($0) }
                    }
                }

                Card("What to show", symbol: "checklist") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 10) {
                        toggle("calendar", "Weekday", $model.config.dateCard.showWeekday)
                        toggle("cloud.sun.fill", "Weather", $model.config.dateCard.showWeather)
                        toggle("sunrise.fill", "Sunrise & sunset", $model.config.dateCard.showSun)
                        toggle("moonphase.waxing.crescent", "Moon phase", $model.config.dateCard.showMoon)
                        toggle("number", "Week & day number", $model.config.dateCard.showWeek)
                        toggle("chart.bar.fill", "Year progress", $model.config.dateCard.showYearProgress)
                        toggle("hourglass", "Countdown", $model.config.dateCard.showCountdown)
                        toggle("quote.bubble", "Line of the day", $model.config.dateCard.showLine)
                    }
                    if cfg.showCountdown {
                        Divider().opacity(0.3)
                        HStack {
                            TextField("Event", text: $model.config.dateCard.countdownLabel).textFieldStyle(.roundedBorder)
                            DatePicker("", selection: $model.config.dateCard.countdownDate, displayedComponents: .date).labelsHidden()
                        }
                    }
                }
                .frame(width: 440)
            }

            Card("Weather", symbol: "cloud.sun.fill",
                 trailing: AnyView(Text("Open-Meteo · no account").font(.caption).foregroundStyle(.secondary))) {
                HStack(spacing: 10) {
                    TextField("Search a city", text: $query).textFieldStyle(.roundedBorder).frame(maxWidth: 320)
                        .onSubmit { search() }
                    Button("Search") { search() }.buttonStyle(.pill).disabled(query.trimmingCharacters(in: .whitespaces).count < 2)
                    if searching { ProgressView().controlSize(.small) }
                    Spacer()
                    PillPicker(options: [false, true], selection: $model.config.dateCard.fahrenheit) { $0 ? "°F" : "°C" }
                        .onChange(of: model.config.dateCard.fahrenheit) { _, _ in Task { await model.refreshWeather(force: true) } }
                }
                if !results.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(results) { r in
                            Button { pick(r) } label: {
                                HStack { Image(systemName: "mappin.circle.fill").foregroundStyle(Theme.gradient); Text(r.label); Spacer() }
                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.05)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if let e = searchError ?? model.weatherError { Text(e).font(.caption).foregroundStyle(.orange) }
                if let p = cfg.place {
                    HStack(spacing: 12) {
                        Image(systemName: "location.fill").foregroundStyle(Theme.gradient)
                        Text(p.label).font(.callout.weight(.medium))
                        if let w = model.cardData().weather {
                            Text("· \(w.condition), \(Int(w.tempNow.rounded()))°  (\(Int(w.tempMax.rounded()))° / \(Int(w.tempMin.rounded()))°)")
                                .font(.callout).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Refresh") { Task { await model.refreshWeather(force: true) } }.buttonStyle(.pill)
                        Button("Remove") { model.config.dateCard.place = nil; model.weather = nil }.buttonStyle(.pill)
                    }
                } else {
                    Text("Only the chosen city's coordinates are sent to Open-Meteo to get the forecast.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .task { await model.refreshWeather() }
    }

    private func toggle(_ symbol: String, _ title: String, _ b: Binding<Bool>) -> some View {
        Toggle(isOn: b) { Label(title, systemImage: symbol).font(.callout) }.toggleStyle(.switch).controlSize(.small)
    }

    private func search() {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard q.count >= 2 else { return }
        searching = true; searchError = nil
        Task {
            do { results = try await WeatherService.searchPlaces(q); if results.isEmpty { searchError = "No places found." } }
            catch { searchError = error.localizedDescription }
            searching = false
        }
    }

    private func pick(_ p: Place) {
        model.config.dateCard.place = p
        results = []; query = ""
        Task { await model.refreshWeather(force: true) }
    }

    private func exportPNG() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "Daily card.png"
        guard panel.runModal() == .OK, let url = panel.url,
              let img = DailyCardRenderer.render(model.config.dateCard, data: model.cardData(), scale: 2),
              let data = NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:]) else { return }
        try? data.write(to: url)
        model.notify("Saved \(url.lastPathComponent)")
    }
}
