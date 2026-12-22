import SwiftUI

extension EarModel {
    /// The ears' model from the live store and settings; the one place the collapsed side reads the session list.
    @MainActor
    static func current(
        sessions: [SessionData],
        store: SessionStore,
        readout: EarReadout?,
        left: NotchSlotContent,
        right: NotchSlotContent,
        chosenRingProvider: AgentProvider?,
        isExpanded: Bool
    ) -> EarModel {
        make(
            sessions: sessions,
            selection: store.selectedSessionKey.map { Selection(key: $0, at: store.selectedAt) },
            label: { store.shortLabel(for: $0) },
            readout: readout,
            settings: .current(left: left, right: right, chosenRingProvider: chosenRingProvider),
            isExpanded: isExpanded,
            isSetupShowing: SetupState.shared.isSetupShowing
        )
    }
}

/// Invisible. Reads the session list so the root view does not: any hook event re-runs this body only,
/// and the root hears about it through `onChange`, which fires only when an ear value really changed.
struct EarModelFeed: View {
    var sessionStore: SessionStore
    var earReadouts: EarReadoutController
    var left: NotchSlotContent
    var right: NotchSlotContent
    var chosenRingProvider: AgentProvider?
    var isExpanded: Bool
    var onChange: (EarModel) -> Void

    var body: some View {
        // A T3 Code delegate belongs to its chat, so the ears leave it out unless it needs the user.
        let sessions = sessionStore.fleetSessions
        let model = EarModel.current(
            sessions: sessions, store: sessionStore, readout: earReadouts.current,
            left: left, right: right, chosenRingProvider: chosenRingProvider, isExpanded: isExpanded
        )
        Color.clear
            .onChange(of: model, initial: true) { _, model in onChange(model) }
    }
}
