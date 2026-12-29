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
        if CommandLine.arguments.dropFirst().first == PluginHost.argument { PluginHost.run(); exit(0) }
        // The `lazynotch` command starts this same program.
        if CommandLine.arguments.count > 1, ["theme", "plugin", "notify", "ask", "help", "--help"].contains(CommandLine.arguments[1]) {
            let words = Array(CommandLine.arguments.dropFirst(2))
            Task {
                switch CommandLine.arguments[1] {
                case "theme": exit(await ThemeCommand.run(words))
                case "plugin": exit(await PluginCommand.run(words))
                case "notify", "ask": exit(Extensions.runScript(CommandLine.arguments[1], words))
                default: print([ThemeCommand.help, PluginCommand.help, Extensions.scriptHelp].joined(separator: "\n\n")); exit(0)
                }
            }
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
