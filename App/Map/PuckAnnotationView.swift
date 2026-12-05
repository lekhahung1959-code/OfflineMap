import UIKit
import MapLibre
import QuartzCore

final class PuckAnnotationView: MLNAnnotationView {
    private let accuracyLayer = CAShapeLayer()
    private let dotLayer = CALayer()
    private let coneLayer = CAShapeLayer()

    override init(annotation: MLNAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        accuracyLayer.fillColor = UIColor.systemBlue.withAlphaComponent(0.10).cgColor
        accuracyLayer.strokeColor = UIColor.systemBlue.withAlphaComponent(0.28).cgColor
        accuracyLayer.lineWidth = 1
        layer.addSublayer(accuracyLayer)
        dotLayer.frame = CGRect(x: 43, y: 43, width: 14, height: 14)
        dotLayer.cornerRadius = 7
        dotLayer.backgroundColor = UIColor.systemBlue.cgColor
        dotLayer.borderColor = UIColor.white.cgColor
        dotLayer.borderWidth = 2
        layer.addSublayer(dotLayer)
        let path = UIBezierPath()
        path.move(to: CGPoint(x: 50, y: 31))
        path.addLineTo(to: CGPoint(x: 43, y: 48))
        path.addLineTo(to: CGPoint(x: 57, y: 48))
        path.close()
        coneLayer.frame = bounds
        coneLayer.path = path.cgPath
        coneLayer.fillColor = UIColor.systemBlue.cgColor
        layer.addSublayer(coneLayer)
        accessibilityLabel = NSLocalizedString("map.user_location", comment: "")
    }

    func update(heading: Double, accuracy: Double, stale: Bool, dark: Bool) {
        let radius = min(45, max(12, 10 + accuracy / 8))
        accuracyLayer.path = UIBezierPath(ovalIn: CGRect(x: 50 - radius, y: 50 - radius, width: radius * 2, height: radius * 2)).cgPath
        let color: UIColor = dark ? UIColor(red: 0.45, green: 0.75, blue: 1, alpha: 1) : .systemBlue
        dotLayer.backgroundColor = color.cgColor
        coneLayer.fillColor = color.cgColor
        accuracyLayer.fillColor = color.withAlphaComponent(0.10).cgColor
        accuracyLayer.strokeColor = color.withAlphaComponent(0.28).cgColor
        coneLayer.isHidden = heading < 0
        coneLayer.transform = CATransform3DMakeRotation(CGFloat(heading) * CGFloat.pi / 180, 0, 0, 1)
        alpha = stale ? 0.35 : 1
    }
}
