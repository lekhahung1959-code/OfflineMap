import SwiftUI
import UIKit

struct OnboardingView: View {
    let onChooseFile: () -> Void
    let onOpenFiles: () -> Void
    let onSelfTest: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: "map.fill")
                .font(.system(size: 38, weight: .bold))
                .foregroundStyle(.red)
            Text(NSLocalizedString("onboarding.title", comment: ""))
                .font(.title2.bold())
            Text(NSLocalizedString("onboarding.step1", comment: ""))
            Text(NSLocalizedString("onboarding.step2", comment: ""))
            Text(NSLocalizedString("onboarding.step3", comment: ""))
            Text(NSLocalizedString("onboarding.note", comment: ""))
                .font(.footnote)
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Button(NSLocalizedString("control.choose_map", comment: ""), action: onChooseFile)
                    .buttonStyle(.borderedProminent)
                Button(NSLocalizedString("control.files", comment: ""), action: onOpenFiles)
                    .buttonStyle(.bordered)
                Button(NSLocalizedString("control.self_test", comment: ""), action: onSelfTest)
                    .buttonStyle(.bordered)
            }
            .font(.subheadline.weight(.semibold))
        }
        .padding(20)
        .frame(maxWidth: 560)
        .background(Color(.systemBackground).opacity(0.97), in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.primary.opacity(0.12), lineWidth: 1))
        .shadow(color: .black.opacity(0.20), radius: 18, x: 0, y: 8)
        .padding(20)
    }
}
