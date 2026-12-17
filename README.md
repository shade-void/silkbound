# Silkbound

A PDF reading app for Android, built with Flutter. It remembers where you stopped, keeps your notes and bookmarks per page, and lets you export everything you wrote as Markdown.

> Screenshots: add 3–4 images here (library, reader, notes, contents).

## Features

- Import PDFs from your phone's storage
- Automatic cover (first page), title, author and page count
- Library grid with search and sort
- Long-press actions on each book
- Reader with page-tint themes and brightness control
- Bookmarks and per-page notes
- In-book search and a contents (outline) view
- Go to page
- Export your notes as Markdown
- Reading progress saved automatically, so the book reopens on the page you left

## How it works

When you tap "Add books," the app opens the phone's file picker. Any file can be selected, but the app checks each one and skips anything that isn't a PDF. For each PDF, the app copies it into its own storage, so the book still opens if the original file is moved or deleted. Each book gets its own unique id, and the app reads its title, author, and page count and renders the first page as a cover image, saved as a file path. Finally, the list of books is saved as JSON in `SharedPreferences`, and it is loaded again every time the app starts, so your library survives closing the app.

## Project structure

```
lib/
  main.dart            App start: loads the library, then runs the app
  theme.dart           Colors and fonts
  models/              Book, Note, ReaderTheme (data only)
  services/library.dart  Import, storage and saving
  screens/             Splash, Library, Reader
  widgets/             Floating motes, loading animation
```

## Tech stack

- Flutter / Dart
- [pdfrx](https://pub.dev/packages/pdfrx) for rendering PDFs
- [file_picker](https://pub.dev/packages/file_picker) for choosing files
- [path_provider](https://pub.dev/packages/path_provider) and [path](https://pub.dev/packages/path) for file locations
- [shared_preferences](https://pub.dev/packages/shared_preferences) for saving the library and settings

## Run it

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install) and an Android device or emulator.

```bash
git clone https://github.com/<your-username>/silkbound.git
cd silkbound
flutter pub get
flutter run
```

To build an APK: `flutter build apk --release`

## Known limits and next steps

- The whole library is stored as one JSON string in `SharedPreferences`. That is fine for dozens or hundreds of books. For thousands, the next step would be SQLite, so each book is a row and only changed rows are saved.
- Android only so far.

## About this project

I built Silkbound with help from an AI assistant (Claude), and I am learning the code by reading it and explaining each part myself. Questions about how any part works are welcome.

## Fonts

Uses Cinzel and EB Garamond (open-licensed fonts; see each font's license before redistributing).

## License

Add a license here (for example MIT) or remove this section.
