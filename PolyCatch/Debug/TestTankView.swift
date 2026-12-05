import SwiftUI
import PolyCatchCore

/// Debug screen. Runs the pipeline on bundled sample fish.
struct TestTankView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background
                Text(Copy.testTankHint)
                    .font(Theme.body())
                    .multilineTextAlignment(.center)
                    .padding()
            }
            .navigationTitle(Copy.testTank)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.back) { dismiss() }
                }
            }
        }
    }
}
