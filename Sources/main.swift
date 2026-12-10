import AppKit
import Foundation

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let menu = NSMenu()
    private var refreshTimer: Timer?
    private var busy = false
    private var terminationInProgress = false
    private var lastSleepDisabled: Bool?
    private var healing = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        ProcessInfo.processInfo.disableAutomaticTermination("不眠盒需要常驻菜单栏")
        ProcessInfo.processInfo.disableSuddenTermination()
        NSApp.setActivationPolicy(.accessory)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.autosaveName = "BumianheStatusItem"
        statusItem.behavior = []
        statusItem.isVisible = true
        statusItem.menu = menu
        menu.delegate = self
        menu.autoenablesItems = false
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(workspaceDidWake(_:)),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )

        if let button = statusItem.button {
            button.imagePosition = .imageOnly
            button.toolTip = "不眠盒 · 盒盖不休眠"
        }

        updateStatusIcon()
        refreshTimer = Timer.scheduledTimer(timeInterval: 3.0, target: self, selector: #selector(refreshStatus), userInfo: nil, repeats: true)
        if let refreshTimer {
            RunLoop.main.add(refreshTimer, forMode: .common)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        refreshTimer?.invalidate()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        statusItem?.isVisible = true
        updateStatusIcon()
        return false
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        rebuildMenu()
    }

    @objc private func refreshStatus() {
        statusItem?.isVisible = true
        updateStatusIcon()
    }

    @objc private func workspaceDidWake(_ notification: Notification) {
        // macOS can hide menu bar extras while the display sleeps; bring ours back on wake.
        statusItem?.isVisible = true
        updateStatusIcon()
    }

    private func currentSleepDisabled() -> Bool? {
        guard let output = runProcess("/usr/bin/pmset", ["-g"]) else {
            return nil
        }
        for line in output.split(separator: "\n") {
            let parts = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
            if parts.count >= 2, parts[0] == "SleepDisabled" {
                return parts[1] == "1"
            }
        }
        return nil
    }

    private func updateStatusIcon() {
        guard let button = statusItem?.button else { return }
        let current = currentSleepDisabled()
        if let current {
            lastSleepDisabled = current
        }
        let enabled = lastSleepDisabled == true
        let symbolName = enabled ? "bolt.fill" : "laptopcomputer"
        let description = enabled ? "不眠盒已开启" : "不眠盒已关闭"
        if let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: description) {
            image.isTemplate = true
            button.image = image
        }
        button.contentTintColor = enabled ? NSColor.systemOrange : nil
        button.toolTip = enabled ? "不眠盒：盒盖不休眠已开启" : "不眠盒：盒盖不休眠已关闭"

        // If this app turned the switch on, macOS or another tool resetting
        // SleepDisabled should not silently turn our state off.
        if current == false,
           UserDefaults.standard.bool(forKey: "EnabledByApp"),
           !busy,
           !healing,
           hasSudoersRule() {
            healing = true
            setSleepDisabled(true) { [weak self] ok, _ in
                self?.healing = false
                if ok {
                    self?.updateStatusIcon()
                }
            }
        }
    }

    private func rebuildMenu() {
        menu.removeAllItems()

        let header = NSMenuItem(title: "不眠盒 · 盒盖不休眠", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())

        let enabled = currentSleepDisabled()
        let isOn = enabled == true

        let toggle = NSMenuItem(
            title: isOn ? "关闭并恢复睡眠" : "开启盒盖不休眠",
            action: #selector(toggleSleep(_:)),
            keyEquivalent: "t"
        )
        toggle.target = self
        toggle.state = isOn ? .on : .off
        toggle.isEnabled = !busy
        menu.addItem(toggle)

        let statusText: String
        if let enabled {
            statusText = "当前 SleepDisabled = \(enabled ? "1" : "0")"
        } else {
            statusText = "无法读取当前睡眠设置"
        }
        let status = NSMenuItem(title: statusText, action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)

        let authText = hasSudoersRule() ? "免密授权：已安装" : "免密授权：首次切换时安装"
        let auth = NSMenuItem(title: authText, action: nil, keyEquivalent: "")
        auth.isEnabled = false
        menu.addItem(auth)

        menu.addItem(.separator())

        let note = NSMenuItem(title: "开启后合盖不睡，会增加耗电和发热", action: nil, keyEquivalent: "")
        note.isEnabled = false
        menu.addItem(note)

        let quit = NSMenuItem(title: "退出应用（自动恢复睡眠）", action: #selector(quitApp(_:)), keyEquivalent: "q")
        quit.target = self
        quit.isEnabled = !busy
        menu.addItem(quit)
    }

    @objc private func toggleSleep(_ sender: Any?) {
        guard !busy else { return }
        guard let currentlyDisabled = currentSleepDisabled() else {
            showError(title: "读取失败", message: "暂时无法读取 pmset 的 SleepDisabled 状态，请稍后重试。")
            return
        }

        let targetDisabled = !currentlyDisabled
        busy = true
        setSleepDisabled(targetDisabled) { [weak self] ok, message in
            guard let self else { return }
            self.busy = false
            if ok {
                if let actual = self.currentSleepDisabled(), actual == targetDisabled {
                    UserDefaults.standard.set(targetDisabled, forKey: "EnabledByApp")
                    self.updateStatusIcon()
                } else {
                    self.showError(
                        title: "设置未生效",
                        message: "pmset 已执行，但读取到的 SleepDisabled 仍不是期望值，请重试。"
                    )
                }
            } else {
                self.showError(
                    title: currentlyDisabled ? "关闭失败" : "开启失败",
                    message: message ?? "pmset 执行失败，请重试。"
                )
            }
        }
    }

    @objc private func quitApp(_ sender: Any?) {
        NSApp.terminate(nil)
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let appEnabled = UserDefaults.standard.bool(forKey: "EnabledByApp")
        guard appEnabled, !terminationInProgress else {
            return .terminateNow
        }

        terminationInProgress = true
        setSleepDisabled(false) { [weak self] ok, message in
            guard let self else { return }
            self.terminationInProgress = false
            if ok {
                UserDefaults.standard.set(false, forKey: "EnabledByApp")
                NSApp.reply(toApplicationShouldTerminate: true)
                return
            }

            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "无法恢复睡眠设置"
            alert.informativeText = (message ?? "pmset 执行失败。") + "\n\n建议先取消退出，检查管理员授权后再退出，否则合盖可能继续不睡。"
            alert.addButton(withTitle: "取消退出")
            alert.addButton(withTitle: "仍然退出")
            NSApp.activate(ignoringOtherApps: true)
            if alert.runModal() == .alertSecondButtonReturn {
                NSApp.reply(toApplicationShouldTerminate: true)
            } else {
                NSApp.reply(toApplicationShouldTerminate: false)
            }
        }
        return .terminateLater
    }

    private func showError(title: String, message: String) {
        let alert = NSAlert()
        alert.alertStyle = .critical
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "好")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    private func runProcess(_ path: String, _ arguments: [String]) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        let out = Pipe()
        let err = Pipe()
        process.standardOutput = out
        process.standardError = err
        do {
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            return String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)
        } catch {
            return nil
        }
    }

    private func runPmsetWithSudo(_ value: String) -> (Bool, String?) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
        process.arguments = ["-n", "/usr/bin/pmset", "-a", "disablesleep", value]
        let out = Pipe()
        let err = Pipe()
        process.standardOutput = out
        process.standardError = err
        do {
            try process.run()
            process.waitUntilExit()
            let outData = out.fileHandleForReading.readDataToEndOfFile()
            let errData = err.fileHandleForReading.readDataToEndOfFile()
            let stdout = String(data: outData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let stderr = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let message = [stderr, stdout].filter { !$0.isEmpty }.joined(separator: "\n")
            return (process.terminationStatus == 0, message.isEmpty ? nil : message)
        } catch {
            return (false, error.localizedDescription)
        }
    }

    private func installSudoers() -> (Bool, String?) {
        guard let helperPath = Bundle.main.path(forResource: "install-sudoers", ofType: "sh") else {
            return (false, "找不到安装脚本 install-sudoers.sh")
        }
        let escapedPath = helperPath
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let escapedUser = NSUserName()
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let script = """
        set helperPath to "\(escapedPath)"
        set accountName to "\(escapedUser)"
        do shell script "/bin/zsh " & quoted form of helperPath & " " & quoted form of accountName with administrator privileges
        """
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]
        let out = Pipe()
        let err = Pipe()
        process.standardOutput = out
        process.standardError = err
        do {
            try process.run()
            process.waitUntilExit()
            let outData = out.fileHandleForReading.readDataToEndOfFile()
            let errData = err.fileHandleForReading.readDataToEndOfFile()
            let stdout = String(data: outData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let stderr = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let message = [stderr, stdout].filter { !$0.isEmpty }.joined(separator: "\n")
            return (process.terminationStatus == 0, message.isEmpty ? nil : message)
        } catch {
            return (false, error.localizedDescription)
        }
    }

    private func hasSudoersRule() -> Bool {
        FileManager.default.fileExists(atPath: "/etc/sudoers.d/bumianhe-pmset")
    }

    private func setSleepDisabled(_ disabled: Bool, completion: @escaping (Bool, String?) -> Void) {
        let value = disabled ? "1" : "0"
        DispatchQueue.global(qos: .userInitiated).async {
            var result = self.runPmsetWithSudo(value)
            if !result.0 {
                // First use: ask for admin once, install a narrow sudoers rule,
                // then every later toggle runs `sudo -n` without a prompt.
                let install = self.installSudoers()
                if install.0 {
                    result = self.runPmsetWithSudo(value)
                } else {
                    result = (false, install.1 ?? result.1)
                }
            }
            DispatchQueue.main.async {
                completion(result.0, result.1)
            }
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
