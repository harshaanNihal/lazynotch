import SwiftUI

/// Lab's needs-you flip: the old tile's top half folds down onto the new face, then the new bottom half lands.
struct SplitFlap<Face: View>: View {
    let progress: Double
    let seam: Color
    let newFace: Face
    let oldFace: Face

    var body: some View {
        let angles = CreatureSignature.flapAngles(progress: progress)
        ZStack {
            half(newFace, top: true)
            half(oldFace, top: false)
            if angles.top < 90 {
                flap(oldFace, top: true, angle: angles.top, shade: 0.5 * angles.top / 90)
            }
            if angles.bottom > -90 {
                flap(newFace, top: false, angle: angles.bottom, shade: 0.45 * -angles.bottom / 90)
            }
        }
        .overlay {
            Rectangle().fill(seam).frame(height: 0.5)
        }
    }

    private func half(_ face: Face, top: Bool) -> some View {
        face.mask {
            VStack(spacing: 0) {
                Rectangle().opacity(top ? 1 : 0)
                Rectangle().opacity(top ? 0 : 1)
            }
        }
    }

    private func flap(_ face: Face, top: Bool, angle: Double, shade: Double) -> some View {
        half(face, top: top)
            .colorMultiply(Color(white: 1 - shade))
            .drawingGroup()
            .rotation3DEffect(.degrees(angle), axis: (x: 1, y: 0, z: 0), anchor: .center, perspective: 0.6)
    }
}
