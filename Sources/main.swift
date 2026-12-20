import Cocoa
import UniformTypeIdentifiers

class AppDelegate: NSObject, NSApplicationDelegate {
    private var launchedWithFiles = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Give macOS a brief moment to deliver openFiles if launched by double-clicking an APK
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            if !self.launchedWithFiles {
                self.promptForAPK()
            }
        }
    }

    func application(_ sender: NSApplication, openFiles filenames: [String]) {
        launchedWithFiles = true
        for path in filenames where path.lowercased().hasSuffix(".apk") {
            launchAPK(at: path)
        }
        sender.reply(toOpenOrPrint: .success)
    }

    private func promptForAPK() {
        let panel = NSOpenPanel()
        panel.title = "Pilih file APK untuk dijalankan"
        if let apkType = UTType(filenameExtension: "apk") {
            panel.allowedContentTypes = [apkType]
        }
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, let url = panel.url {
            launchAPK(at: url.path)
        } else {
            NSApp.terminate(nil)
        }
    }

    private func findAndroidCLI() -> String? {
        let fileManager = FileManager.default
        let home = fileManager.homeDirectoryForCurrentUser.path
        let commonPaths = [
            "/opt/homebrew/bin/android",
            "/usr/local/bin/android",
            "\(home)/.local/bin/android",
            "\(home)/bin/android",
            "\(home)/Library/Android/sdk/cmdline-tools/latest/bin/android"
        ]

        for path in commonPaths {
            if fileManager.isExecutableFile(atPath: path) {
                return path
            }
        }

        // Fallback: ask login zsh for `which android`
        let whichProcess = Process()
        whichProcess.executableURL = URL(fileURLWithPath: "/bin/zsh")
        whichProcess.arguments = ["-lc", "which android"]
        let pipe = Pipe()
        whichProcess.standardOutput = pipe
        whichProcess.standardError = Pipe()

        do {
            try whichProcess.run()
            whichProcess.waitUntilExit()
            if whichProcess.terminationStatus == 0 {
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                if let output = String(data: data, encoding: .utf8)?
                    .trimmingCharacters(in: .whitespacesAndNewlines),
                   !output.isEmpty,
                   fileManager.isExecutableFile(atPath: output) {
                    return output
                }
            }
        } catch {
            // Ignore and return nil
        }

        return nil
    }

    private var progressWindow: NSWindow?
    private var progressBar: NSProgressIndicator?
    private var statusLabel: NSTextField?

    private func launchAPK(at apkPath: String) {
        guard let androidPath = findAndroidCLI() else {
            promptInstallAndroidCLI(pendingAPK: apkPath)
            return
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: androidPath)
        process.arguments = ["apksim", "--", apkPath]

        var env = ProcessInfo.processInfo.environment
        env["ANDROID_CLI_APKSIM"] = "1"
        // Ensure common tool paths are available
        let existingPath = env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:\(existingPath)"
        process.environment = env

        let errorPipe = Pipe()
        process.standardError = errorPipe

        do {
            try process.run()
            // Wait until apksim exits; keep ApkRun as accessory so Dock doesn't show 2 icons
            DispatchQueue.global(qos: .userInitiated).async {
                process.waitUntilExit()
                DispatchQueue.main.async {
                    if process.terminationStatus != 0 {
                        let errData = errorPipe.fileHandleForReading.readDataToEndOfFile()
                        let errText = String(data: errData, encoding: .utf8)?
                            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "Exit code \(process.terminationStatus)"
                        self.showAlert(
                            title: "Gagal menjalankan APK",
                            message: errText.isEmpty ? "Exit code \(process.terminationStatus)" : errText
                        )
                    }
                    NSApp.terminate(nil)
                }
            }
        } catch {
            showAlert(
                title: "Gagal menjalankan APK",
                message: error.localizedDescription
            )
            NSApp.terminate(nil)
        }
    }

    private func extractAPKIcon(from apkPath: String) -> NSImage? {
        let listProcess = Process()
        listProcess.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        listProcess.arguments = ["-Z1", apkPath]
        let listPipe = Pipe()
        listProcess.standardOutput = listPipe
        listProcess.standardError = Pipe()

        do {
            try listProcess.run()
            listProcess.waitUntilExit()
            guard listProcess.terminationStatus == 0 else { return nil }
        } catch {
            return nil
        }

        let listData = listPipe.fileHandleForReading.readDataToEndOfFile()
        guard let listOutput = String(data: listData, encoding: .utf8) else { return nil }

        let entries = listOutput.components(separatedBy: .newlines)
        let priorities = ["xxxhdpi", "xxhdpi", "xhdpi", "hdpi", "mdpi"]
        let candidates = entries.filter {
            $0.hasPrefix("res/") && $0.hasSuffix(".png") && $0.contains("ic_launcher")
        }

        var bestEntry: String?
        for density in priorities {
            if let match = candidates.first(where: { $0.contains(density) }) {
                bestEntry = match
                break
            }
        }
        if bestEntry == nil {
            bestEntry = candidates.first
        }
        guard let entry = bestEntry else { return nil }

        let extractProcess = Process()
        extractProcess.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        extractProcess.arguments = ["-p", apkPath, entry]
        let iconPipe = Pipe()
        extractProcess.standardOutput = iconPipe
        extractProcess.standardError = Pipe()

        do {
            try extractProcess.run()
            extractProcess.waitUntilExit()
            guard extractProcess.terminationStatus == 0 else { return nil }
            let iconData = iconPipe.fileHandleForReading.readDataToEndOfFile()
            return NSImage(data: iconData)
        } catch {
            return nil
        }
    }

    private func promptInstallAndroidCLI(pendingAPK: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Android CLI belum terinstal"
        alert.informativeText = "ApkRun membutuhkan Android CLI untuk menjalankan file .apk. Unduh dan instal sekarang?"
        alert.alertStyle = .informational
        alert.addButton(withTitle: "Install Sekarang")
        alert.addButton(withTitle: "Batal")

        if alert.runModal() == .alertFirstButtonReturn {
            installAndroidCLI(pendingAPK: pendingAPK)
        } else {
            NSApp.terminate(nil)
        }
    }

    private func showProgressWindow() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 120),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.title = "ApkRun — Menginstal Android CLI"
        window.center()
        window.isReleasedWhenClosed = false

        let contentView = NSView(frame: NSRect(x: 0, y: 0, width: 420, height: 120))

        let label = NSTextField(labelWithString: "Mengunduh dan menginstal Android CLI...")
        label.frame = NSRect(x: 20, y: 74, width: 380, height: 20)
        label.lineBreakMode = .byTruncatingTail
        contentView.addSubview(label)

        let bar = NSProgressIndicator(frame: NSRect(x: 20, y: 42, width: 380, height: 20))
        bar.style = .bar
        bar.isIndeterminate = true
        bar.startAnimation(nil)
        contentView.addSubview(bar)

        let hint = NSTextField(labelWithString: "Sumber: dl.google.com/android/cli/latest/darwin_arm64/install.sh")
        hint.frame = NSRect(x: 20, y: 16, width: 380, height: 16)
        hint.font = NSFont.systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        contentView.addSubview(hint)

        window.contentView = contentView
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        self.progressWindow = window
        self.progressBar = bar
        self.statusLabel = label
    }

    private func installAndroidCLI(pendingAPK: String) {
        showProgressWindow()

        DispatchQueue.global(qos: .userInitiated).async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/bash")
            process.arguments = [
                "-lc",
                "curl -fsSL https://dl.google.com/android/cli/latest/darwin_arm64/install.sh | bash"
            ]

            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe

            pipe.fileHandleForReading.readabilityHandler = { handle in
                let data = handle.availableData
                guard !data.isEmpty,
                      let text = String(data: data, encoding: .utf8)?
                        .trimmingCharacters(in: .whitespacesAndNewlines),
                      !text.isEmpty else { return }
                let lastLine = text.components(separatedBy: .newlines).last ?? text
                DispatchQueue.main.async {
                    self.statusLabel?.stringValue = lastLine
                }
            }

            do {
                try process.run()
                process.waitUntilExit()
                pipe.fileHandleForReading.readabilityHandler = nil

                DispatchQueue.main.async {
                    self.progressBar?.stopAnimation(nil)
                    self.progressWindow?.close()
                    self.progressWindow = nil

                    if process.terminationStatus == 0 {
                        self.launchAPK(at: pendingAPK)
                    } else {
                        self.showAlert(
                            title: "Gagal menginstal Android CLI",
                            message: "Proses instalasi selesai dengan exit code \(process.terminationStatus)."
                        )
                        NSApp.terminate(nil)
                    }
                }
            } catch {
                DispatchQueue.main.async {
                    self.progressBar?.stopAnimation(nil)
                    self.progressWindow?.close()
                    self.progressWindow = nil
                    self.showAlert(
                        title: "Gagal menginstal Android CLI",
                        message: error.localizedDescription
                    )
                    NSApp.terminate(nil)
                }
            }
        }
    }

    private func showAlert(title: String, message: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
