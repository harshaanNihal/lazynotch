//
//  lazyNotchApp.swift
//  lazynotch
//
//  Created by Ruban on 2026-01-30.
//

import Darwin
import SwiftUI

@main
enum NotchDeckMain {
    static func main() {
        if CommandLine.arguments.contains("--mcp") { MCPBridge.run(); exit(0) }
        // The `lazynotch` command starts this same program.
        if CommandLine.arguments.count > 1, ["theme", "help", "--help"].contains(CommandLine.arguments[1]) {
            let words = CommandLine.arguments[1] == "theme" ? Array(CommandLine.arguments.dropFirst(2)) : ["help"]
            Task { exit(await ThemeCommand.run(words)) }
            // Never returns, so the app itself can't start beside the command.
            dispatchMain()
        }
        lazyNotchApp.main()
    }
}

struct lazyNotchApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
