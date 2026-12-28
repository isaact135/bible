# Bible

A Bible app for iPhone, including iPhone Duo. It opens on the verse of the day and works without a connection.

- **Today**: a verse for each day of the year
- **Plans**: five reading plans that wait for you if you miss a day
- **Bible**: the whole King James Version, with Psalm headings and italics. Turn its pages like a book's, go
  straight to a verse, or tap verses to save or share them together
- **Search**: words, or references such as "John 3:16"

## Running it

Open `Bible.xcodeproj` in Xcode 27.1 or later and run the Bible scheme. The app needs iOS 26 or later. To run on your own
iPhone, choose your team under Signing & Capabilities.

## Layout

| Folder | Holds |
|---|---|
| `App` | The SwiftUI app, its artwork and the text it ships with |
| `Packages/BibleKit` | Everything that isn't a screen: reading translations, search, plans, saved verses. Runs and tests on Mac or Linux |
| `AppUITests` | Tests that walk the main screens and take screenshots |
| `Tools` | The script that builds `KJV.sqlite` |
| `docs/translations.md` | How translations are stored and how to add one |

Run the BibleKit tests with `swift test --package-path Packages/BibleKit`.
