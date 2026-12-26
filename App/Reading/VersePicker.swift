import BibleKit
import SwiftUI

/// The verse numbers of a chapter, to go straight to one.
struct VersePicker: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let verses: [Int]
    let choose: (Int) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                NumberGrid(numbers: verses, name: "Verse") { number in
                    choose(number)
                    dismiss()
                }
                .padding(16)
            }
            .background { Palette.card.ignoresSafeArea() }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark", role: .cancel) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
