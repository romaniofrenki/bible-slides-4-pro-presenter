<img src="assets/app-icon.png" alt="" width="96" height="96" align="right">

# Bible Slides for ProPresenter

A Mac app for the people who prepare the slides before a service. Paste the list of Bible references for the sermon, pick one or two translations, and get a finished ProPresenter presentation: one colored group per reference, with the verses split across slides the way you choose.

## Install

There is no download yet: you build the app from source.

**You need:**

- macOS 14 (Sonoma) or later
- Xcode 16 or later, installed in `/Applications`
- ProPresenter 21.2 to import the slides into. The app writes for this version and warns you when the installed ProPresenter is a different one.

**Steps:**

1. Clone the repo and go into it:

   ```sh
   git clone https://github.com/romaniofrenki/bible-slides-4-pro-presenter.git
   cd bible-slides-4-pro-presenter
   ```

2. Build the app:

   ```sh
   Scripts/make-app.sh
   ```

   The first build downloads one Swift package (SwiftProtobuf). The script writes `Bible Slides.app` into `local/out/app/` in the checkout. To put it somewhere else, give the folder: `OUT=~/Desktop Scripts/make-app.sh`. If you downloaded a ZIP instead of cloning, you must give `OUT`.

3. Drag `Bible Slides.app` into your Applications folder (`open local/out/app` shows it in Finder).

The script signs the app ad hoc, not as a registered Apple developer. If you copy it to another Mac, macOS may block it the first time: open System Settings ▸ Privacy & Security and click `Open Anyway`.

You don't need `protoc`. It is only used to regenerate the ProPresenter file schema (`Scripts/generate-schema.sh`), and the generated code is already in the repo.

## Use

1. **Open Bible Slides.** The first time, macOS asks whether the app may read your Documents folder: allow it. The app reads your ProPresenter theme from there to measure the slides. It only reads it, through a copy.
2. **Paste the list** into the text area, one reference per line, for example `Ин 3:16` or `Пс 22:1-6`. Book names can be Russian, Ukrainian or English, in full or short. You can also drop a text file on the window, or use File ▸ `Open List…`.
3. **Pick the translations** under the text: `Language 1`, and `Language 2` if you want two languages on each slide. Pick how many verses go on a slide (`Verses per slide`: `As Many as Fit`, `Fill Slides` or `One`). Then click `Read the List` (⌘↩).
4. **Check the list and the slides.** The left side shows how each line was read; fix any line marked with a warning. The right side shows the slides as ProPresenter will show them, with slides that overflow marked. The `Inspector` holds more settings, such as where the reference goes and whether verse numbers show.
5. **Export.** Click `Export…` (⌘E), check the name and the folder (`~/Documents/BibleSlides/` by default), and click `Save`. You get one `.pro` file.
6. **Import it into ProPresenter:** `File ▸ Import ▸ File…` and choose the `.pro` file, or drag it into a library.

**Your theme.** The app looks for a theme named `Basic theme` in ProPresenter's themes, with the layouts `BibleVerses Regular` (one language) and `BibleVerses Double Lang` (two languages). If you use another theme, open `Theme…` in the app menu, choose your theme's file, and tell the app which text box holds the verses and which holds the reference. You can save that mapping and reuse it.

The app never writes into ProPresenter's folders and never controls ProPresenter: you always import the file yourself.

## Translations

- **Bundled:** the Russian Synodal Translation and the King James Version. Both are in the public domain.
- **From ProPresenter:** Bibles installed in ProPresenter on your Mac can be read too, under your church's own license for them. They appear in the translation pickers and in `Translations…` (app menu). The app reads ProPresenter's older Bible format (`.rvbible` files with a database inside); the newer format isn't read yet.
- **Your own file:** `Translations…` ▸ `Import…` adds a translation from a file you supply.

No copyrighted Bible text is stored in this repo.

## License

MIT: see [LICENSE](LICENSE). Parts that come from others keep their own terms: see [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).

ProPresenter is a trademark of Renewed Vision. This project is not affiliated with or endorsed by Renewed Vision.

## For developers

The docs start at [docs/README.md](docs/README.md): the product, how each part works, decisions and the work board. Run the tests with:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test
```
