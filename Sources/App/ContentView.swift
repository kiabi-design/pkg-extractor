import SwiftUI
import UniformTypeIdentifiers

private let bg1 = Color(red: 0.024, green: 0.012, blue: 0.059)
private let bg2 = Color(red: 0.082, green: 0.039, blue: 0.212)
private let cardBg = Color(red: 0.078, green: 0.055, blue: 0.188).opacity(0.94)
private let stroke = Color(red: 0.2, green: 0.149, blue: 0.42)
private let cyan = Color(red: 0.31, green: 0.82, blue: 1.0)
private let violet = Color(red: 0.545, green: 0.361, blue: 0.965)
private let green = Color(red: 0.204, green: 0.827, blue: 0.6)
private let red = Color(red: 0.973, green: 0.443, blue: 0.443)
private let txt = Color(red: 0.9, green: 0.929, blue: 0.969)
private let txt2 = Color(red: 0.706, green: 0.725, blue: 0.902)

struct ContentView: View {
    @EnvironmentObject var engine: ExtractEngine

    @State private var pkgURL: URL?
    @State private var pkgName = ""
    @State private var pkgSize: Int64 = 0
    @State private var customDir: URL?
    @State private var picker: PickerKind?
    @State private var localPkgs: [URL] = []
    @State private var message = ""
    @State private var scopedURLs: [URL] = []

    private let customKey = "customOutputBookmark"

    var body: some View {
        ZStack {
            LinearGradient(colors: [bg1, bg2], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    Text("PKG Extractor")
                        .font(.system(size: 26, weight: .semibold)).foregroundColor(txt)
                    Text("PS4 .pkg → files, on device").font(.footnote).foregroundColor(txt2)

                    ProgressRing(engine: engine).frame(width: 220, height: 220).padding(.top, 6)

                    card {
                        VStack(spacing: 6) {
                            Text(headline).font(.headline).foregroundColor(txt)
                                .lineLimit(2).multilineTextAlignment(.center)
                            Text(subline).font(.footnote).foregroundColor(txt2)
                                .lineLimit(2).multilineTextAlignment(.center)
                            if engine.state == .running {
                                HStack {
                                    stat("Items", engine.count > 0 ? "\(engine.index) / \(engine.count)" : "—")
                                    stat("Data", engine.totalBytes > 0 ? "\(Format.bytes(engine.doneBytes)) / \(Format.bytes(engine.totalBytes))" : "—")
                                    stat("Time", Format.clock(engine.elapsed))
                                }.padding(.top, 8)
                                if !engine.etaText.isEmpty {
                                    Text(engine.etaText).font(.caption).foregroundColor(txt2)
                                }
                            }
                        }.frame(maxWidth: .infinity)
                    }

                    card {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Output folder").font(.caption).foregroundColor(txt2)
                            Text("→ \(outputDisplay)").font(.footnote).foregroundColor(txt)
                                .lineLimit(3).truncationMode(.middle)
                            HStack {
                                Button(customDir == nil ? "Choose folder…" : "Change folder…") { picker = .folder }
                                if customDir != nil {
                                    Button("Use default") { setCustom(nil) }
                                }
                            }.font(.footnote).disabled(engine.isRunning)
                            Divider().background(stroke)
                            Text(storageLine).font(.caption).foregroundColor(txt2)
                            if let w = storageWarning {
                                Text(w).font(.caption).foregroundColor(red)
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if engine.state != .running {
                        card {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("PKG files in the app folder").font(.caption).foregroundColor(txt2)
                                    Spacer()
                                    Button("Refresh") { refreshLocal() }.font(.caption)
                                }
                                if localPkgs.isEmpty {
                                    Text("Nothing here yet. Copy a .pkg with the Files app into the app's Documents folder (On My iPhone › PKG Extractor, or the LiveContainer folder), then tap Refresh.")
                                        .font(.caption2).foregroundColor(txt2)
                                }
                                ForEach(localPkgs, id: \.path) { u in
                                    Button { selectPkg(u, copied: false) } label: {
                                        HStack {
                                            Text(u.lastPathComponent).font(.footnote).foregroundColor(txt).lineLimit(1).truncationMode(.middle)
                                            Spacer()
                                            Text(Format.bytes(Int64((try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)))
                                                .font(.caption2).foregroundColor(txt2)
                                        }
                                    }
                                }
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }

                    if !message.isEmpty {
                        Text(message).font(.footnote).foregroundColor(red).multilineTextAlignment(.center)
                    }
                    if engine.state == .failed {
                        Text(engine.errorText).font(.footnote).foregroundColor(red).multilineTextAlignment(.center)
                    }

                    buttons

                    Text("Only PS4 packages are supported. Use it only with packages you own. While extracting, keep the app open: iOS pauses background apps.")
                        .font(.caption2).foregroundColor(txt2).multilineTextAlignment(.center).padding(.top, 4)
                }
                .padding(18)
            }
        }
        .sheet(item: $picker) { kind in
            DocumentPicker(kind: kind, onPick: { urls in
                picker = nil
                guard let u = urls.first else { return }
                if kind == .folder { setCustom(u) } else { selectPkg(u, copied: kind == .fileCopy) }
            }, onCancel: { picker = nil })
        }
        .onAppear { loadCustom(); refreshLocal() }
    }

    // MARK: - parts

    private var buttons: some View {
        VStack(spacing: 10) {
            switch engine.state {
            case .running:
                bigButton("Cancel", color: red) { engine.cancel() }
            case .done:
                bigButton("Extract another", color: cyan) { engine.reset(); clearPkg() }
            case .idle, .failed, .cancelled:
                bigButton(pkgURL == nil ? "Choose PKG file" : "Choose another PKG", color: violet) { picker = .file }
                if pkgURL != nil {
                    bigButton("Extract", color: green) { startExtract() }
                }
                Button("Picker not working? Import a copy instead") { picker = .fileCopy }
                    .font(.footnote).foregroundColor(txt2)
            }
        }
    }

    private var headline: String {
        switch engine.state {
        case .idle: return pkgURL == nil ? "No package selected" : pkgName
        case .running: return engine.file.isEmpty ? "Reading package…" : engine.file
        case .done: return "All done!"
        case .failed: return "Something went wrong"
        case .cancelled: return "Cancelled"
        }
    }

    private var subline: String {
        switch engine.state {
        case .idle: return pkgURL == nil ? "Pick a .pkg from Files" : "\(Format.bytes(pkgSize)) · ready to extract"
        case .running: return engine.file.isEmpty ? engine.phase : "\(Format.bytes(engine.fileSize)) · \(engine.phase)"
        case .done: return "Extracted in \(Format.clock(engine.elapsed)) · \(engine.resultPath.isEmpty ? outputDisplay : engine.resultPath)"
        case .failed: return ""
        case .cancelled: return "Partial files may remain in the output folder"
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.caption2).foregroundColor(txt2)
            Text(value).font(.caption).foregroundColor(txt).minimumScaleFactor(0.7).lineLimit(1)
        }.frame(maxWidth: .infinity)
    }

    private func card<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        c().padding(16)
            .background(RoundedRectangle(cornerRadius: 18).fill(cardBg))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(stroke, lineWidth: 1))
    }

    private func bigButton(_ title: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 16, weight: .bold)).foregroundColor(.black)
                .frame(maxWidth: .infinity).padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: 14).fill(color))
        }
    }

    // MARK: - output folder

    private var defaultOut: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("Extracted")
    }
    private var outBase: URL { customDir ?? defaultOut }
    private var outputDisplay: String {
        customDir != nil ? customDir!.lastPathComponent
                         : "On My iPhone › PKG Extractor › Extracted"
    }

    private func setCustom(_ url: URL?) {
        if let old = customDir, scopedURLs.contains(old) { old.stopAccessingSecurityScopedResource(); scopedURLs.removeAll { $0 == old } }
        guard let url = url else {
            customDir = nil
            UserDefaults.standard.removeObject(forKey: customKey)
            return
        }
        if url.startAccessingSecurityScopedResource() { scopedURLs.append(url) }
        if let data = try? url.bookmarkData() {
            UserDefaults.standard.set(data, forKey: customKey)
        }
        customDir = url
    }

    private func loadCustom() {
        guard customDir == nil, let data = UserDefaults.standard.data(forKey: customKey) else { return }
        var stale = false
        if let url = try? URL(resolvingBookmarkData: data, bookmarkDataIsStale: &stale) {
            if url.startAccessingSecurityScopedResource() { scopedURLs.append(url) }
            customDir = url
        }
    }

    // MARK: - package

    private func selectPkg(_ url: URL, copied: Bool) {
        clearPkg()
        // Access may be refused or not required (e.g. inside LiveContainer); ignore the result and test reading instead.
        if url.startAccessingSecurityScopedResource() { scopedURLs.append(url) }
        guard FileManager.default.isReadableFile(atPath: url.path) else {
            message = "Cannot read this file. Use “Import a copy instead”, or copy the .pkg into the app's Documents folder with Files and pick it from the list."
            return
        }
        pkgURL = url
        pkgName = url.lastPathComponent
        pkgSize = Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        message = ""
        engine.reset()
    }

    /// .pkg files lying in the app's Documents folder (and the Inbox iOS uses for "Open in…").
    private func refreshLocal() {
        let fm = FileManager.default
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        var found: [URL] = []
        for dir in [docs, docs.appendingPathComponent("Inbox")] {
            if let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.fileSizeKey]) {
                found += items.filter { $0.pathExtension.lowercased() == "pkg" }
            }
        }
        localPkgs = found.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    private func clearPkg() {
        if let u = pkgURL, scopedURLs.contains(u) { u.stopAccessingSecurityScopedResource(); scopedURLs.removeAll { $0 == u } }
        pkgURL = nil; pkgName = ""; pkgSize = 0
    }

    private func startExtract() {
        guard let pkg = pkgURL else { return }
        message = ""
        if let free = Format.freeBytes(at: outBase), pkgSize > 0, free < pkgSize {
            message = "Not enough space: the package is \(Format.bytes(pkgSize)) and extracted data can be larger. Only \(Format.bytes(free)) free."
            return
        }
        var out = outBase
        if customDir != nil && !FileManager.default.isWritableFile(atPath: out.path) {
            message = "The chosen folder is not writable here, using the app folder instead."
            out = defaultOut
        }
        engine.start(pkgURL: pkg, outDir: out)
    }

    private var storageLine: String {
        guard let free = Format.freeBytes(at: outBase) else { return "Storage info unavailable" }
        if let total = Format.totalBytes(at: outBase) {
            return "Used \(Format.bytes(total - free))  ·  Free \(Format.bytes(free))  ·  Total \(Format.bytes(total))"
        }
        return "Free \(Format.bytes(free))"
    }

    private var storageWarning: String? {
        guard let free = Format.freeBytes(at: outBase) else { return nil }
        if pkgSize > 0 && free < pkgSize {
            return "Not enough space: the package is \(Format.bytes(pkgSize)) and extracted data can be larger. Only \(Format.bytes(free)) free."
        }
        if free < 1024 * 1024 * 1024 {
            return "Low storage. Extraction stops automatically if less than 300 MB is left."
        }
        return nil
    }
}

// MARK: - progress ring

struct ProgressRing: View {
    @ObservedObject var engine: ExtractEngine
    @State private var spin = false

    var body: some View {
        ZStack {
            Circle().stroke(violet.opacity(0.2), lineWidth: 14)
            Circle()
                .trim(from: 0, to: CGFloat(engine.percent) / 100)
                .stroke(AngularGradient(colors: [cyan, violet, cyan], center: .center),
                        style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.3), value: engine.percent)
            if engine.state == .running {
                Circle().trim(from: 0, to: 0.08)
                    .stroke(cyan.opacity(0.6), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .padding(-12)
                    .rotationEffect(.degrees(spin ? 360 : 0))
                    .animation(.linear(duration: 2.2).repeatForever(autoreverses: false), value: spin)
            }
            VStack(spacing: 4) {
                switch engine.state {
                case .done:
                    Image(systemName: "checkmark").font(.system(size: 56, weight: .semibold)).foregroundColor(green)
                case .failed:
                    Image(systemName: "xmark").font(.system(size: 56, weight: .semibold)).foregroundColor(red)
                default:
                    Text("\(engine.percent)%").font(.system(size: 44, weight: .light)).foregroundColor(txt)
                    Text(label).font(.footnote).foregroundColor(txt2)
                }
            }
        }
        .onChange(of: engine.state) { s in spin = (s == .running) }
    }

    private var label: String {
        switch engine.state {
        case .running: return "extracting"
        case .cancelled: return "cancelled"
        default: return "ready"
        }
    }
}