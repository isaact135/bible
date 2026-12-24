import BibleKit
import SwiftUI

struct TranslationPicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(model.translations) { translation in
                        let isCurrent = translation.id == model.translation.id
                        Button {
                            model.translation = translation
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(translation.name).foregroundStyle(Palette.ink)
                                    Text("\(translation.id), \(translation.language)")
                                        .font(.subheadline)
                                        .foregroundStyle(Palette.secondaryInk)
                                }
                                Spacer()
                                if isCurrent { Image(systemName: "checkmark").fontWeight(.semibold) }
                            }
                        }
                        .accessibilityAddTraits(isCurrent ? .isSelected : [])
                    }
                } footer: {
                    Text(model.translation.copyright)
                }
            }
            .navigationTitle("Translation")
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
