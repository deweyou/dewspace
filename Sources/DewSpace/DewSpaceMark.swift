import SwiftUI

struct DewSpaceMark: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var size: CGFloat = 24
  var active = false
  var presentation = 0

  private struct Pose {
    var drop: CGFloat = 0
    var stretch: CGFloat = 1
    var bar: CGFloat = 0
  }

  private var silhouette: some View {
    KeyframeAnimator(initialValue: Pose(), trigger: presentation) { pose in
      ZStack {
        Image("DewDrop").resizable()
          .scaleEffect(x: 1 / pose.stretch, y: pose.stretch, anchor: UnitPoint(x: 0.5, y: 0.75))
          .offset(y: pose.drop * size / 24)
        Image("SpaceBar").resizable().offset(y: pose.bar * size / 24)
      }
      .frame(width: size, height: size)
    } keyframes: { _ in
      KeyframeTrack(\.drop) {
        MoveKeyframe(-13)
        LinearKeyframe(2, duration: 0.22, timingCurve: .easeIn)
        CubicKeyframe(3.5, duration: 0.06)
        CubicKeyframe(-1.2, duration: 0.12)
        CubicKeyframe(0, duration: 0.12)
      }
      KeyframeTrack(\.stretch) {
        MoveKeyframe(1)
        CubicKeyframe(1.1, duration: 0.22)
        CubicKeyframe(0.84, duration: 0.06)
        CubicKeyframe(1.04, duration: 0.12)
        CubicKeyframe(1, duration: 0.12)
      }
      KeyframeTrack(\.bar) {
        MoveKeyframe(0)
        LinearKeyframe(0, duration: 0.22)
        CubicKeyframe(1.5, duration: 0.06)
        CubicKeyframe(-0.4, duration: 0.12)
        CubicKeyframe(0, duration: 0.12)
      }
    }
  }

  var body: some View {
    Color(nsColor: .secondaryLabelColor)
      .overlay {
        LinearGradient(
          colors: [Color(red: 0.24, green: 0.65, blue: 1), Color(red: 0.62, green: 0.42, blue: 0.94)],
          startPoint: .leading, endPoint: .trailing
        )
        .opacity(active ? 1 : 0)
      }
      .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: active)
      .mask {
        if reduceMotion {
          Image("DewSpaceTemplate").resizable().frame(width: size, height: size)
        } else {
          silhouette
        }
      }
      .accessibilityHidden(true)
      .allowsHitTesting(false)
  }
}
