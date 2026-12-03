//
//  notchiApp.swift
//  notchi
//
//  Created by Ruban on 2026-01-30.
//

import Darwin
import SwiftUI

@main
enum NotchDeckMain {
    static func main() {
        if CommandLine.arguments.contains("--mcp") { MCPBridge.run(); exit(0) }
        notchiApp.main()
    }
}

struct notchiApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
