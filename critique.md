# Critique: closed-notch ears, variant A (macOS HIG)

| Dimension | /8 | Note |
|---|---|---|
| Hierarchy | 7 | Amber count is the only coloured text; percentage is Moon Ink, one step quieter. |
| Fidelity to the mock | 6 | Order and colours match. Ears grow by 11pt a side (mock: 9) because the percentage is measured heavy. |
| Robustness | 7 | Every width comes from `EarLayout.labelGrowth`, digits measured as the widest digit. Agenda ear reserves room it may not use. |
| Accessibility | 7 | Labels are hidden from VoiceOver; the mascot says "N agents need you" and the ring says its window and percentage. |
| Motion and parity | 7 | Numeric transitions fall under existing Reduce Motion and Still handling; the mascot shift is not animated separately. |

Score: 34/40.

Findings fixed in polish: room maths used a wrong ear width and left the ring stroke out, so "%" touched the edge.
