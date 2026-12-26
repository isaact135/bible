import BibleKit
import SwiftUI

/// The verse of the day, the first thing people see.
struct TodayTab: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            Group {
                if let verse = model.verse(model.dailyVerse) {
                    TodayPage(verse: verse)
                } else {
                    ContentUnavailableView(
                        "No Verse Today", systemImage: "book",
                        description: Text("This translation doesn’t have \(model.translation.title(of: model.dailyVerse)).")
                    )
                }
            }
            .navigationTitle("Today")
            .navigationSubtitle(model.date.formatted(.dateTime.weekday(.wide).month(.wide).day()))
            .toolbarTitleDisplayMode(.inlineLarge)
            .navigationDestination(for: Passage.self) { ChapterView(passage: $0) }
        }
    }
}

private struct TodayPage: View {
    @Environment(AppModel.self) private var model
    let verse: Verse
    @State private var textHeight: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let layout = SceneLayout(size: proxy.size, insets: proxy.safeAreaInsets, textHeight: textHeight)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VerseOfTheDay(verse: verse)
                        .frame(maxWidth: layout.textWidth, alignment: .leading)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 18)
                        .onGeometryChange(for: CGFloat.self, of: \.size.height) { textHeight = $0 }
                    Color.clear.frame(height: layout.spaceBelowText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(alignment: .topLeading) {
                    Image(layout.scene.image)
                        .resizable()
                        .frame(width: layout.imageFrame.width, height: layout.imageFrame.height)
                        .offset(x: layout.imageFrame.minX, y: layout.imageFrame.minY)
                        .accessibilityHidden(true)
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollClipDisabled()
            .safeAreaInset(edge: .bottom, alignment: .leading) {
                NavigationLink(value: Passage(verse.reference)) {
                    Text("Read \(model.translation.title(of: verse.reference.chapterReference))")
                        .font(.headline)
                        .foregroundStyle(Palette.todayButtonInk)
                        .frame(maxWidth: layout.buttonWidth, minHeight: 52)
                        .background(Palette.todayButton, in: .capsule)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
        }
        .background { Palette.sky.ignoresSafeArea() }
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                SaveButton(verses: [verse.reference])
                ShareButton(verses: [verse])
            }
        }
    }
}

private struct VerseOfTheDay: View {
    @Environment(AppModel.self) private var model
    let verse: Verse

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ScriptureText(verse.text, size: 30, relativeTo: .title)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.translation.title(of: verse.reference)).font(.headline)
                Text(model.translation.name).font(.subheadline)
            }
        }
        .foregroundStyle(Palette.ink)
        .accessibilityElement(children: .combine)
    }
}

/// Places the sunrise so the words always sit on open sky: long verses and large text push the picture down.
private struct SceneLayout {
    struct Scene {
        let image: String
        let aspectRatio: CGFloat
        /// How far down the picture the sky is empty where the words go.
        let skyFraction: CGFloat
    }

    let scene: Scene
    let imageFrame: CGRect
    let spaceBelowText: CGFloat
    let textWidth: CGFloat
    let buttonWidth: CGFloat

    init(size: CGSize, insets: EdgeInsets, textHeight: CGFloat) {
        let width = size.width + insets.leading + insets.trailing
        let height = size.height + insets.top + insets.bottom
        let isWide = width > height

        scene = if isWide {
            Scene(image: "TodayWide", aspectRatio: 1902 / 1338, skyFraction: 0.56)
        } else if width / height > 0.58 {
            Scene(image: "TodayNearSquare", aspectRatio: 1398 / 2034, skyFraction: 0.41)
        } else {
            Scene(image: "TodayTall", aspectRatio: 1170 / 2532, skyFraction: 0.44)
        }
        // On a wide display the words stay left of the sun.
        textWidth = isWide ? width * 0.45 : .infinity
        buttonWidth = width > 440 ? 338 : .infinity

        let imageHeight = max(height, width / scene.aspectRatio)
        let imageWidth = imageHeight * scene.aspectRatio
        let bottomAligned = height - imageHeight - insets.top
        imageFrame = CGRect(
            x: (width - imageWidth) / 2 - insets.leading,
            y: max(bottomAligned, textHeight - scene.skyFraction * imageHeight),
            width: imageWidth, height: imageHeight
        )
        // Fill the screen, or scroll once less than this much of the sun and sea would show.
        spaceBelowText = max(size.height - textHeight, height * 0.3)
    }
}
