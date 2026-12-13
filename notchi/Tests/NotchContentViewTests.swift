import XCTest
import SwiftUI
@testable import notchi

private enum VisibleScreenHeight {
    static let macBookAir15: CGFloat = 918
    static let studioDisplay: CGFloat = 1415
    static let lgSDQHD: CGFloat = 2855
}

final class NotchContentViewTests: XCTestCase {
    func testSameNonNothingContentsConflict() {
        XCTAssertTrue(NotchSlotContent.conflict(.ring, .ring))
        XCTAssertTrue(NotchSlotContent.conflict(.latest, .latest))
        XCTAssertTrue(NotchSlotContent.conflict(.claude, .claude))
        XCTAssertTrue(NotchSlotContent.conflict(.codex, .codex))
    }

    func testNothingNeverConflicts() {
        XCTAssertFalse(NotchSlotContent.conflict(.nothing, .nothing))
        XCTAssertFalse(NotchSlotContent.conflict(.nothing, .claude))
        XCTAssertFalse(NotchSlotContent.conflict(.latest, .nothing))
    }

    func testLatestSessionConflictsWithAnySprite() {
        XCTAssertTrue(NotchSlotContent.conflict(.latest, .claude))
        XCTAssertTrue(NotchSlotContent.conflict(.codex, .latest))
    }

    func testTwoDistinctProvidersDoNotConflict() {
        XCTAssertFalse(NotchSlotContent.conflict(.claude, .codex))
    }

    func testUsageRingDoesNotConflictWithASprite() {
        XCTAssertFalse(NotchSlotContent.conflict(.ring, .claude))
        XCTAssertFalse(NotchSlotContent.conflict(.ring, .latest))
    }

    func testUsageLineIsExclusiveButSitsBesideRingAndSprites() {
        XCTAssertTrue(NotchSlotContent.conflict(.line, .line))
        XCTAssertFalse(NotchSlotContent.conflict(.line, .ring))
        XCTAssertFalse(NotchSlotContent.conflict(.line, .latest))
        XCTAssertFalse(NotchSlotContent.conflict(.line, .nothing))
        XCTAssertEqual(NotchSlotContent.line.rawValue, "line")
        XCTAssertFalse(NotchSlotContent.line.isSprite)
        XCTAssertNil(NotchSlotContent.line.spriteProvider)
    }

    func testBandRimNeedsALineThatCanBeDrawn() {
        func rim(
            expanded: Bool = false, island: Bool = false, pill: Bool = false, notch: Bool = true,
            chosen: Bool = true, content: Bool = true, showsIsland: Bool = false
        ) -> Bool {
            NotchContentView.bandRimNeeded(
                isExpanded: expanded, isIsland: island, isPill: pill, hasNotch: notch,
                usageLineChosen: chosen, hasRingContent: content, showsIsland: showsIsland
            )
        }
        XCTAssertTrue(rim())
        XCTAssertFalse(rim(content: false), "line chosen but no ring to draw")
        XCTAssertFalse(rim(chosen: false))
        XCTAssertTrue(rim(chosen: false, content: false, showsIsland: true))
        XCTAssertFalse(rim(pill: true))
        XCTAssertFalse(rim(notch: false))
        XCTAssertFalse(rim(expanded: true))
        XCTAssertFalse(rim(island: true, showsIsland: true))
    }

    func testUsageLineOutlineSkipsTheTopEdgeAndRunsLeftToRight() {
        let rect = CGRect(x: 0, y: 0, width: 200, height: 32)
        let path = UsageLineOutline(shape: AnyShape(NotchShape())).path(in: rect)
        let box = path.boundingRect
        XCTAssertGreaterThanOrEqual(box.minY, rect.minY + 1.5 - 0.001)
        XCTAssertEqual(box.maxY, rect.maxY, accuracy: 0.001)
        XCTAssertLessThan(path.currentPoint?.x ?? 0, rect.maxX + 1)
        XCTAssertGreaterThan(path.currentPoint?.x ?? 0, rect.midX)
    }

    func testRingProviderFollowsDisplayedSpriteSessionOverSelectedSession() {
        let claudeSpriteSession = SessionData(sessionId: "claude-session", provider: .claude, cwd: "/tmp/project")
        let codexSelectedSession = SessionData(sessionId: "codex-session", provider: .codex, cwd: "/tmp/project")

        XCTAssertEqual(
            NotchContentView.collapsedRingProvider(
                spriteSession: claudeSpriteSession,
                effectiveSession: codexSelectedSession,
                lastUsedProvider: .codex
            ),
            .claude
        )
    }

    func testRingProviderFallsBackToEffectiveSessionWithoutDisplayedSprite() {
        let codexSelectedSession = SessionData(sessionId: "codex-session", provider: .codex, cwd: "/tmp/project")

        XCTAssertEqual(
            NotchContentView.collapsedRingProvider(
                spriteSession: nil,
                effectiveSession: codexSelectedSession,
                lastUsedProvider: .claude
            ),
            .codex
        )
    }

    func testRingProviderFollowsDevinSpriteSession() {
        let devinSpriteSession = SessionData(sessionId: "devin-session", provider: .devin, cwd: "/tmp/project")
        let codexSelectedSession = SessionData(sessionId: "codex-session", provider: .codex, cwd: "/tmp/project")

        XCTAssertEqual(
            NotchContentView.collapsedRingProvider(
                spriteSession: devinSpriteSession,
                effectiveSession: codexSelectedSession,
                lastUsedProvider: .claude
            ),
            .devin
        )
    }

    // The ring reads the provider's `ProviderUsage`; these build the services from plain values (no live state).
    private func ringServices(
        claudeUsage: QuotaPeriod?, codexSessionUsage: QuotaPeriod?, codexWeeklyUsage: QuotaPeriod?,
        codexHasUnlimitedCredits: Bool, devinDailyUsage: QuotaPeriod?, devinWeeklyUsage: QuotaPeriod?, devinHasNoQuota: Bool
    ) -> [AgentProvider: any ProviderUsage] {
        let claude = ClaudeUsageService(), codex = CodexUsageService(dependencies: CodexUsageServiceDependencies(
            loadAuth: { .signedOut }, fetchAPIUsage: { _ in nil }, now: { Date() }
        )), devin = DevinUsageService(readUsage: { _ in nil }, isDesktopRunning: { false })
        claude.currentUsage = claudeUsage
        codex.currentUsage = codexSessionUsage; codex.currentWeeklyUsage = codexWeeklyUsage
        codex.hasUnlimitedCredits = codexHasUnlimitedCredits
        devin.currentUsage = devinDailyUsage; devin.currentWeeklyUsage = devinWeeklyUsage; devin.hasNoQuota = devinHasNoQuota
        return ProviderUsages.make(claude: claude, codex: codex, devin: devin)
    }

    private func ringUsage(
        provider: AgentProvider, claudeUsage: QuotaPeriod?, codexSessionUsage: QuotaPeriod?, codexWeeklyUsage: QuotaPeriod?,
        devinDailyUsage: QuotaPeriod? = nil, devinWeeklyUsage: QuotaPeriod? = nil
    ) -> QuotaPeriod? {
        ringServices(
            claudeUsage: claudeUsage, codexSessionUsage: codexSessionUsage, codexWeeklyUsage: codexWeeklyUsage,
            codexHasUnlimitedCredits: false, devinDailyUsage: devinDailyUsage, devinWeeklyUsage: devinWeeklyUsage, devinHasNoQuota: false
        )[provider]?.headline
    }

    private func ringPercentage(
        isUsageEnabled: Bool, provider: AgentProvider, claudeUsage: QuotaPeriod?, codexSessionUsage: QuotaPeriod?,
        codexWeeklyUsage: QuotaPeriod?
    ) -> Int? {
        guard isUsageEnabled else { return nil }
        return ringUsage(
            provider: provider, claudeUsage: claudeUsage, codexSessionUsage: codexSessionUsage, codexWeeklyUsage: codexWeeklyUsage
        )?.usagePercentage
    }

    private func ringContent(
        isUsageEnabled: Bool, provider: AgentProvider, claudeUsage: QuotaPeriod?, codexSessionUsage: QuotaPeriod?,
        codexWeeklyUsage: QuotaPeriod?, codexHasUnlimitedCredits: Bool,
        devinDailyUsage: QuotaPeriod? = nil, devinWeeklyUsage: QuotaPeriod? = nil, devinHasNoQuota: Bool = false
    ) -> NotchContentView.CollapsedRingContent? {
        NotchContentView.collapsedRingContent(
            isUsageEnabled: isUsageEnabled,
            usage: ringServices(
                claudeUsage: claudeUsage, codexSessionUsage: codexSessionUsage, codexWeeklyUsage: codexWeeklyUsage,
                codexHasUnlimitedCredits: codexHasUnlimitedCredits, devinDailyUsage: devinDailyUsage,
                devinWeeklyUsage: devinWeeklyUsage, devinHasNoQuota: devinHasNoQuota
            )[provider]
        )
    }


    func testDevinRingShowsDailyUsageAndFallsBackToWeekly() {
        let daily = QuotaPeriod(utilization: 7, resetDate: nil)
        let weekly = QuotaPeriod(utilization: 40, resetDate: nil)

        XCTAssertEqual(
            ringUsage(
                provider: .devin,
                claudeUsage: nil,
                codexSessionUsage: nil,
                codexWeeklyUsage: nil,
                devinDailyUsage: daily,
                devinWeeklyUsage: weekly
            ),
            daily
        )
        XCTAssertEqual(
            ringUsage(
                provider: .devin,
                claudeUsage: nil,
                codexSessionUsage: nil,
                codexWeeklyUsage: nil,
                devinDailyUsage: nil,
                devinWeeklyUsage: weekly
            ),
            weekly
        )
    }

    func testRingProviderFallsBackToLastUsedProviderWhenIdle() {
        XCTAssertEqual(
            NotchContentView.collapsedRingProvider(
                spriteSession: nil,
                effectiveSession: nil,
                lastUsedProvider: .codex
            ),
            .codex
        )
    }

    func testRingUsageFallsBackToCodexWeeklyQuotaWhenSessionQuotaMissing() {
        let weekly = QuotaPeriod(utilization: 40, resetsAt: nil)

        XCTAssertEqual(
            ringUsage(
                provider: .codex,
                claudeUsage: nil,
                codexSessionUsage: nil,
                codexWeeklyUsage: weekly
            ),
            weekly
        )
    }

    func testRingUsagePrefersCodexSessionQuotaOverWeekly() {
        let session = QuotaPeriod(utilization: 62, resetsAt: nil)
        let weekly = QuotaPeriod(utilization: 40, resetsAt: nil)

        XCTAssertEqual(
            ringUsage(
                provider: .codex,
                claudeUsage: nil,
                codexSessionUsage: session,
                codexWeeklyUsage: weekly
            ),
            session
        )
    }

    func testRingUsageUsesClaudeQuotaForClaudeProviderWithoutWeeklyFallback() {
        let claude = QuotaPeriod(utilization: 55, resetsAt: nil)
        let codexWeekly = QuotaPeriod(utilization: 40, resetsAt: nil)

        XCTAssertEqual(
            ringUsage(
                provider: .claude,
                claudeUsage: claude,
                codexSessionUsage: nil,
                codexWeeklyUsage: codexWeekly
            ),
            claude
        )

        XCTAssertNil(
            ringUsage(
                provider: .claude,
                claudeUsage: nil,
                codexSessionUsage: nil,
                codexWeeklyUsage: codexWeekly
            )
        )
    }

    func testCollapsedRingPercentageReturnsNonzeroUsage() {
        XCTAssertEqual(
            ringPercentage(
                isUsageEnabled: true,
                provider: .claude,
                claudeUsage: QuotaPeriod(utilization: 42, resetsAt: nil),
                codexSessionUsage: nil,
                codexWeeklyUsage: nil
            ),
            42
        )
    }

    func testCollapsedRingPercentageShowsZeroUsage() {
        XCTAssertEqual(
            ringPercentage(
                isUsageEnabled: true,
                provider: .claude,
                claudeUsage: QuotaPeriod(utilization: 0, resetsAt: nil),
                codexSessionUsage: nil,
                codexWeeklyUsage: nil
            ),
            0
        )
    }

    func testCollapsedRingPercentageHidesMissingUsage() {
        XCTAssertNil(
            ringPercentage(
                isUsageEnabled: true,
                provider: .claude,
                claudeUsage: nil,
                codexSessionUsage: nil,
                codexWeeklyUsage: nil
            )
        )
    }

    func testCollapsedRingPercentageHidesUsageWhenDisabled() {
        XCTAssertNil(
            ringPercentage(
                isUsageEnabled: false,
                provider: .claude,
                claudeUsage: QuotaPeriod(utilization: 42, resetsAt: nil),
                codexSessionUsage: nil,
                codexWeeklyUsage: nil
            )
        )
    }

    func testCollapsedRingContentShowsUnlimitedForCodexWithoutQuota() {
        XCTAssertEqual(
            ringContent(
                isUsageEnabled: true,
                provider: .codex,
                claudeUsage: nil,
                codexSessionUsage: nil,
                codexWeeklyUsage: nil,
                codexHasUnlimitedCredits: true
            ),
            .unlimited
        )
    }

    func testCollapsedRingContentShowsUnlimitedForDevinPlanWithoutQuota() {
        XCTAssertEqual(
            ringContent(
                isUsageEnabled: true,
                provider: .devin,
                claudeUsage: nil,
                codexSessionUsage: nil,
                codexWeeklyUsage: nil,
                codexHasUnlimitedCredits: false,
                devinHasNoQuota: true
            ),
            .unlimited
        )
    }

    func testCollapsedRingContentShowsDevinQuotaWhenPlanHasOne() {
        XCTAssertEqual(
            ringContent(
                isUsageEnabled: true,
                provider: .devin,
                claudeUsage: nil,
                codexSessionUsage: nil,
                codexWeeklyUsage: nil,
                codexHasUnlimitedCredits: false,
                devinDailyUsage: QuotaPeriod(utilization: 12, resetsAt: nil)
            ),
            .percentage(12)
        )
    }

    func testCollapsedRingContentPrefersQuotaOverUnlimitedCredits() {
        XCTAssertEqual(
            ringContent(
                isUsageEnabled: true,
                provider: .codex,
                claudeUsage: nil,
                codexSessionUsage: QuotaPeriod(utilization: 37, resetsAt: nil),
                codexWeeklyUsage: nil,
                codexHasUnlimitedCredits: true
            ),
            .percentage(37)
        )
    }

    func testCollapsedRingContentShowsZeroClaudeUsage() {
        XCTAssertEqual(
            ringContent(
                isUsageEnabled: true,
                provider: .claude,
                claudeUsage: QuotaPeriod(utilization: 0, resetsAt: nil),
                codexSessionUsage: nil,
                codexWeeklyUsage: nil,
                codexHasUnlimitedCredits: false
            ),
            .percentage(0)
        )
    }

    func testCollapsedRingContentIgnoresCodexUnlimitedCreditsForClaudeProvider() {
        XCTAssertNil(
            ringContent(
                isUsageEnabled: true,
                provider: .claude,
                claudeUsage: nil,
                codexSessionUsage: nil,
                codexWeeklyUsage: nil,
                codexHasUnlimitedCredits: true
            )
        )
    }

    func testCollapsedRingContentHidesUnlimitedWhenUsageDisabled() {
        XCTAssertNil(
            ringContent(
                isUsageEnabled: false,
                provider: .codex,
                claudeUsage: nil,
                codexSessionUsage: nil,
                codexWeeklyUsage: nil,
                codexHasUnlimitedCredits: true
            )
        )
    }

    func testExpandedPanelHeightMatchesContentHeight() {
        let notchHeight: CGFloat = 38
        let fullHeight = NotchConstants.expandedPanelSize.height - notchHeight - 24
        XCTAssertEqual(
            NotchContentView.expandedPanelHeight(notchHeight: notchHeight),
            fullHeight
        )
    }

    func testTextIsUnscaledWhenPanelIsNotEnlarged() {
        XCTAssertEqual(PanelTypography.fontScale(panelScale: 1), 1)
    }

    func testTextGrowsMoreGentlyThanThePanelSoLargeFitsMoreContent() {
        let panelScale: CGFloat = 1.25
        let fontScale = PanelTypography.fontScale(panelScale: panelScale)

        XCTAssertLessThan(fontScale, panelScale)
        XCTAssertEqual(13 * fontScale, 14.625, accuracy: 0.001)
    }

    func testFeedGrowsWithPanelSoTheGapAboveTheSpinnerStaysProportional() {
        let standard = ExpandedPanelView.feedMaxHeight(panelScale: 1)
        let large = ExpandedPanelView.feedMaxHeight(panelScale: 1.25)

        XCTAssertEqual(standard, ExpandedPanelView.compactFeedMaxHeight)
        XCTAssertEqual(large, 400)
    }

    func testAutomaticPicksStandardOnBuiltInLaptopHeights() {
        XCTAssertEqual(
            ExpandedPanelScale.automatic.resolved(visibleScreenHeight: VisibleScreenHeight.macBookAir15),
            .standard
        )
    }

    func testAutomaticPicksLargeOnTallExternalDisplays() {
        XCTAssertEqual(
            ExpandedPanelScale.automatic.resolved(visibleScreenHeight: VisibleScreenHeight.studioDisplay),
            .large
        )
    }

    func testAutomaticTurnsLargeExactlyAtTheThreshold() {
        let threshold = ExpandedPanelScale.automaticLargeMinimumHeight

        XCTAssertEqual(ExpandedPanelScale.automatic.resolved(visibleScreenHeight: threshold), .large)
        XCTAssertEqual(ExpandedPanelScale.automatic.resolved(visibleScreenHeight: threshold - 1), .standard)
    }

    func testExplicitChoiceOverridesScreenHeightInBothDirections() {
        XCTAssertEqual(
            ExpandedPanelScale.standard.resolved(visibleScreenHeight: VisibleScreenHeight.lgSDQHD),
            .standard
        )
        XCTAssertEqual(
            ExpandedPanelScale.large.resolved(visibleScreenHeight: VisibleScreenHeight.macBookAir15),
            .large
        )
    }

    func testAutomaticMultiplierFollowsTheResolvedChoice() {
        XCTAssertEqual(
            ExpandedPanelScale.automatic.resolved(visibleScreenHeight: VisibleScreenHeight.macBookAir15).multiplier,
            1
        )
        XCTAssertEqual(
            ExpandedPanelScale.automatic.resolved(visibleScreenHeight: VisibleScreenHeight.lgSDQHD).multiplier,
            1.25
        )
    }

    func testHeaderRowIsTallEnoughForTheButtonItContains() {
        XCTAssertEqual(
            NotchContentView.expandedHeaderRowHeight,
            PanelHeaderButton.baseSize + NotchContentView.expandedHeaderTopPadding
        )
        XCTAssertGreaterThanOrEqual(NotchContentView.expandedHeaderRowHeight, PanelHeaderButton.baseSize)
    }

    func testPanelSizeAtStandardScaleMatchesLegacyFixedSize() {
        let size = NotchConstants.panelSize(scale: 1)

        XCTAssertEqual(size.height, NotchConstants.expandedPanelSize.height)
        XCTAssertEqual(
            size.width,
            NotchConstants.expandedPanelSize.width + NotchConstants.expandedPanelHorizontalPadding
        )
    }

    func testPanelSizeScalesEverythingExceptTheOuterChrome() {
        let scale = ExpandedPanelScale.large.multiplier

        let size = NotchConstants.panelSize(scale: scale)

        XCTAssertEqual(size.height, (450 - 24) * scale + 24, accuracy: 0.001)
        XCTAssertEqual(
            size.width,
            (450 - NotchConstants.expandedPanelContentInset) * scale
                + NotchConstants.expandedPanelHorizontalPadding
                + NotchConstants.expandedPanelHitTestSlack,
            accuracy: 0.001
        )
    }

    func testShortPickerIsUnconstrainedSoItDoesNotReserveEmptySpace() {
        XCTAssertNil(
            SettingsLayout.pickerViewportHeight(rowCount: NotchSlotContent.allCases.count, scale: 1)
        )
        XCTAssertNil(
            SettingsLayout.pickerViewportHeight(rowCount: SettingsLayout.pickerMaxVisibleRows, scale: 1)
        )
    }

    func testOverlongPickerIsCappedToTheVisibleRowLimit() throws {
        let capped = try XCTUnwrap(SettingsLayout.pickerViewportHeight(rowCount: 20, scale: 1))
        let firstOverflowing = try XCTUnwrap(SettingsLayout.pickerViewportHeight(rowCount: 9, scale: 1))

        XCTAssertEqual(capped, 8 * SettingsLayout.basePickerRowHeight + 7 * SettingsLayout.basePickerRowSpacing)
        XCTAssertEqual(capped, firstOverflowing)
    }

    func testCappedPickerViewportGrowsWithThePanel() throws {
        let largeScale = ExpandedPanelScale.large.multiplier
        let standard = try XCTUnwrap(SettingsLayout.pickerViewportHeight(rowCount: 20, scale: 1))
        let large = try XCTUnwrap(SettingsLayout.pickerViewportHeight(rowCount: 20, scale: largeScale))

        XCTAssertEqual(large, standard * largeScale, accuracy: 0.001)
    }



}
