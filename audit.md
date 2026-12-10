# Audit: closed-notch ears, variant A

- VoiceOver: count and percentage labels are `accessibilityHidden`; mascot label gives "N agents need you" (N > 1), ring label gives the usage window and percentage.
- Reduce Motion and Still: no new animation; `.numericText` transitions follow the existing animation settings.
- Localisation: no new strings (digits and "%" are verbatim).
- Contrast: Moon Ink and amber on pure black.
- Performance: growth is computed in a computed property and pushed on change; measuring is a short NSString size.
- Known gaps: the agenda ear reserves percentage room even while it shows a focus timer; the "needs you" ask text no longer shows while an agent really waits.
