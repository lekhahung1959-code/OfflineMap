import SwiftUI
import MapLibre
import UIKit
import QuartzCore

@MainActor
struct NativeMapView: UIViewRepresentable {
    @ObservedObject var model: AppModel

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

    func makeUIView(context: Context) -> MLNMapView {
        let initialStyle = model.initialStyle()
        let map: MLNMapView
        if let url = initialStyle.url {
            map = MLNMapView(frame: .zero, styleURL: url)
        } else {
            map = MLNMapView(frame: .zero, styleJSON: StyleLoader.placeholderJSON)
        }
        map.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        map.delegate = context.coordinator
        map.backgroundColor = UIColor.systemBackground
        map.showsCompassView = false
        map.showsLogoView = false
        map.showsAttributionButton = false
        context.coordinator.start(map: map)
        model.attachMap(map, initialStyleURL: initialStyle.url, initialStyleIsMap: initialStyle.isMapStyle)
        return map
    }

    func updateUIView(_ uiView: MLNMapView, context: Context) {
        context.coordinator.model = model
        if let fix = model.displayFix ?? model.latestFix {
            context.coordinator.updatePuck(fix: fix)
        } else {
            context.coordinator.clearPuck()
        }
    }

    static func dismantleUIView(_ uiView: MLNMapView, coordinator: Coordinator) {
        coordinator.stop()
        uiView.delegate = nil
        coordinator.model.detachMap()
    }

    @MainActor
    final class Coordinator: NSObject, @preconcurrency MLNMapViewDelegate {
        var model: AppModel
        private var displayLink: CADisplayLink?
        private weak var mapView: MLNMapView?
        private var puckAnnotation: MLNPointAnnotation?
        private var puckView: PuckAnnotationView?

        init(model: AppModel) { self.model = model }

        func start(map: MLNMapView) {
            mapView = map
            let link = CADisplayLink(target: self, selector: #selector(tick))
            link.preferredFramesPerSecond = 60
            link.add(to: .main, forMode: .common)
            displayLink = link
        }

        func stop() {
            displayLink?.invalidate()
            displayLink = nil
        }

        @objc private func tick() {
            if let mapView { model.updateCameraConstraints(size: mapView.bounds.size) }
            model.frameUpdate()
            if let fix = model.displayFix ?? model.latestFix {
                updatePuck(fix: fix)
            } else {
                clearPuck()
            }
        }

        fileprivate func clearPuck() {
            if let annotation = puckAnnotation {
                mapView?.removeAnnotation(annotation)
                puckAnnotation = nil
            }
            puckView = nil
        }

        fileprivate func updatePuck(fix: GPSFix) {
            guard let mapView else { return }
            if puckAnnotation == nil {
                let annotation = MLNPointAnnotation()
                annotation.coordinate = fix.coordinate
                puckAnnotation = annotation
                mapView.addAnnotation(annotation)
            } else {
                puckAnnotation?.coordinate = fix.coordinate
            }
            if let view = mapView.view(for: puckAnnotation!) as? PuckAnnotationView {
                puckView = view
            } else if let view = puckView {
                view.isHidden = false
            }
            puckView?.update(
                heading: fix.hasValidCourse ? fix.course : -1,
                accuracy: fix.accuracy,
                stale: fix.age > 10,
                dark: model.effectiveTheme == .dark
            )
        }

        func mapView(_ mapView: MLNMapView, didFinishLoading style: MLNStyle) {
            model.styleDidLoad(style)
            if puckAnnotation == nil, let fix = model.displayFix ?? model.latestFix {
                let annotation = MLNPointAnnotation()
                annotation.coordinate = fix.coordinate
                puckAnnotation = annotation
                mapView.addAnnotation(annotation)
            }
        }

        func mapViewDidFinishLoadingMap(_ mapView: MLNMapView) {
            RotatingLog.shared.log("Map finished loading")
        }

        func mapViewDidFinishRenderingMap(_ mapView: MLNMapView, fullyRendered: Bool) {
            if fullyRendered { model.mapDidRender() }
        }

        func mapView(_ mapView: MLNMapView, didFailLoadingMapWithError error: Error) {
            model.mapDidFail(error.localizedDescription)
        }

        func mapView(_ mapView: MLNMapView, shouldChangeFrom oldCamera: MLNMapCamera, to newCamera: MLNMapCamera) -> Bool {
            model.userDidPan()
            return true
        }

        func mapView(_ mapView: MLNMapView, viewFor annotation: MLNAnnotation) -> MLNAnnotationView? {
            guard annotation === puckAnnotation else { return nil }
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: "Puck") as? PuckAnnotationView
                ?? PuckAnnotationView(annotation: annotation, reuseIdentifier: "Puck")
            puckView = view
            return view
        }

        func mapView(_ mapView: MLNMapView, glyphsDidError fontStack: [String], range: NSRange) {
            model.glyphDidError(fontStack: fontStack, range: range)
        }

        func mapView(_ mapView: MLNMapView, spriteDidError id: String, url: String) {
            model.spriteDidError("\(id) \(url)")
        }

        func mapView(_ mapView: MLNMapView, didFailToLoadImage imageName: String) -> UIImage? {
            let size = CGSize(width: 2, height: 2)
            return UIGraphicsImageRenderer(size: size).image { context in
                UIColor.clear.setFill()
                context.fill(CGRect(origin: .zero, size: size))
            }
        }
    }
}
