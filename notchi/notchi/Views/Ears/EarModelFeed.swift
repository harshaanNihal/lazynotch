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
        isExpanded: Bool
    ) -> EarModel {
        make(
            sessions: sessions,
            selection: store.selectedSessionKey.map { Selection(key: $0, at: store.selectedAt) },
            label: { store.shortLabel(for: $0) },
            readout: readout,
            settings: .current(left: left, right: right),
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
    var isExpanded: Bool
    var onChange: (EarModel) -> Void

    var body: some View {
        // A T3 Code delegate belongs to its chat, so the ears leave it out unless it needs the user.
        let grouped = sessionStore.groupedT3DelegateIds
        let sessions = sessionStore.sortedSessions.filter { !grouped.contains($0.id) }
        let model = EarModel.current(
            sessions: sessions, store: sessionStore, readout: earReadouts.current,
            left: left, right: right, isExpanded: isExpanded
        )
        Color.clear
            .onChange(of: model, initial: true) { _, model in onChange(model) }
    }
}
