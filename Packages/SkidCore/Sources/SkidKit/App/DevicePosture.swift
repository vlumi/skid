import SwiftUI

/// What a folding device changes about the window: whether the device folds at
/// all, and the system column it keeps in most postures.
struct DevicePosture: Equatable {
    /// The device reported a hinge.
    var folds = false
    var systemColumn: SystemColumn?
}

/// The strip a folding device keeps outside the safe area for its clock and
/// camera: ordinary screen the app may draw on, except where the system
/// occludes it.
struct SystemColumn: Equatable {
    enum Side { case left, right }

    var side: Side
    var width: CGFloat
    /// The column's tallest unoccluded span, in window space.
    var free: ClosedRange<CGFloat>

    /// `insets` without this column's side: what the layout may use where
    /// it stays inside `free`.
    func relaxing(_ insets: EdgeInsets) -> EdgeInsets {
        var insets = insets
        switch side {
        case .left: insets.leading = 0
        case .right: insets.trailing = 0
        }
        return insets
    }

    /// Whether `rect` clears everything the system keeps in this column.
    func clears(_ rect: CGRect) -> Bool {
        free.lowerBound <= rect.minY && rect.maxY <= free.upperBound
    }

    /// The tallest stretch of `span` that none of `occluded` covers.
    static func tallestGap(
        in span: ClosedRange<CGFloat>, around occluded: [ClosedRange<CGFloat>]
    ) -> ClosedRange<CGFloat> {
        var best = span.lowerBound...span.lowerBound
        var cursor = span.lowerBound
        let ends =
            occluded.sorted { $0.lowerBound < $1.lowerBound } + [span.upperBound...span.upperBound]
        for range in ends {
            let gapEnd = min(max(range.lowerBound, cursor), span.upperBound)
            if gapEnd - cursor > best.upperBound - best.lowerBound { best = cursor...gapEnd }
            cursor = min(max(cursor, range.upperBound), span.upperBound)
        }
        return best
    }
}

extension EnvironmentValues {
    @Entry var devicePosture = DevicePosture()
}

extension View {
    /// Tracks the window's posture and publishes it to this view's subtree.
    public func tracksDevicePosture() -> some View { modifier(DevicePostureTracker()) }
}

private struct DevicePostureTracker: ViewModifier {
    @State private var posture = DevicePosture()

    func body(content: Content) -> some View {
        content
            .environment(\.devicePosture, posture)
            #if os(iOS)
        .background(DevicePostureReader(posture: $posture).ignoresSafeArea())
            #endif
    }
}

#if os(iOS)
import UIKit

extension SystemColumn {
    /// The column in `window`: a side safe-area inset the system occludes only
    /// in part. Several occlusions can share it (the clock, the camera).
    @available(iOS 27.1, *)
    @MainActor static func current(in window: UIWindow) -> SystemColumn? {
        let bounds = window.bounds
        let insets = window.safeAreaInsets
        let side: Side
        let band: ClosedRange<CGFloat>
        if insets.right > 0 {
            side = .right
            band = (bounds.maxX - insets.right)...bounds.maxX
        } else if insets.left > 0 {
            side = .left
            band = bounds.minX...(bounds.minX + insets.left)
        } else {
            return nil
        }
        let frames = window.reservedRegions(kind: .occlusion)
            .map(\.frame)
            .filter { $0.maxX > band.lowerBound && $0.minX < band.upperBound }
        guard !frames.isEmpty else { return nil }
        return SystemColumn(
            side: side, width: band.upperBound - band.lowerBound,
            free: tallestGap(
                in: bounds.minY...bounds.maxY, around: frames.map { $0.minY...$0.maxY }))
    }
}

/// Reads the posture off the window, again whenever its geometry, safe area
/// or the SwiftUI tree above it changes (rotation, fold, a growing clock pill).
private struct DevicePostureReader: UIViewRepresentable {
    @Binding var posture: DevicePosture

    func makeUIView(context: Context) -> Probe {
        Probe { posture = $0 }
    }

    func updateUIView(_ probe: Probe, context: Context) { probe.report() }

    final class Probe: UIView {
        private let onChange: (DevicePosture) -> Void
        private var reported = DevicePosture()
        /// Sticky: a hinge doesn't go away, though its updates can.
        private var folds = false

        init(onChange: @escaping (DevicePosture) -> Void) {
            self.onChange = onChange
            super.init(frame: .zero)
            isUserInteractionEnabled = false
            guard #available(iOS 27.1, *) else { return }
            addInteraction(
                UIHingeInteraction { [weak self] _, update in
                    guard let self, update.hinge != nil else { return }
                    folds = true
                    report()
                })
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            report()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            report()
        }

        override func safeAreaInsetsDidChange() {
            super.safeAreaInsetsDidChange()
            report()
        }

        func report() {
            guard #available(iOS 27.1, *), folds, let window else { return }
            let posture = DevicePosture(folds: true, systemColumn: .current(in: window))
            guard posture != reported else { return }
            reported = posture
            // Deferred: a layout pass must not write SwiftUI state inline.
            DispatchQueue.main.async { [onChange] in onChange(posture) }
        }
    }
}
#endif
