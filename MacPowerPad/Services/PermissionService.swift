//
//  PermissionService.swift
//  MacPowerPad
//
//  Created by Siddharth on 19/12/26.
//

import Cocoa
import ApplicationServices

enum Permissions {
    private static let onboardedKey = "DidShowPermissionOnboardingV1"

    static var hasAccessibility: Bool { AXIsProcessTrusted() }
    static var hasInputMonitoring: Bool { CGPreflightListenEventAccess() }

    /// Call once from applicationDidFinishLaunching.
    /// First run: explain why, then trigger the system prompts. Later runs: only nudge if something is missing.
    static func requestOnFirstLaunch() {
        let firstRun = !UserDefaults.standard.bool(forKey: onboardedKey)

        if firstRun {
            let a = NSAlert()
            a.alertStyle = .informational
            a.messageText = "TouchPad Power Needs Your Permission"
            a.informativeText = """
            To work, TouchPad Power needs:

            • Input Monitoring – to detect trackpad and mouse gestures
            • Accessibility – to handle gestures without passing them to other apps
            • Automation (Finder) – to read the item selected in Finder

            macOS will ask for each one next.
            """
            a.addButton(withTitle: "Continue")
            NSApp.activate()
            a.runModal()
            UserDefaults.standard.set(true, forKey: onboardedKey)
        }

        requestAll()
    }

    static func requestAll() {
        // Input Monitoring – shows the system prompt (once) and adds the app to the list.
        if !hasInputMonitoring { _ = CGRequestListenEventAccess() }

        // Accessibility – shows the system prompt with an "Open System Settings" button.
        if !hasAccessibility {
            let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(opts)
        }

        // Automation (Finder) – blocking call, so keep it off the main thread.
        DispatchQueue.global(qos: .userInitiated).async {
            let finder = NSAppleEventDescriptor(bundleIdentifier: "com.apple.finder")
            _ = AEDeterminePermissionToAutomateTarget(finder.aeDesc, typeWildCard, typeWildCard, true)
        }
    }

    /// Deep links for a "Fix in System Settings" button.
    static func openSettings(_ pane: Pane) {
        NSWorkspace.shared.open(URL(string: pane.rawValue)!)
    }

    enum Pane: String {
        case accessibility   = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        case inputMonitoring = "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
        case automation      = "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"
    }
}
