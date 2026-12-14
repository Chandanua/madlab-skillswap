# SkillSwap documentation source

The PDF `SkillSwap_Technical_Document_and_User_Manual.pdf` in the project root is built from the files in this folder.

| Item | What it is |
| --- | --- |
| `parts/` | The four HTML chapters: three for the Technical Document, one for the User Manual |
| `tools/device.html` | The "Device verification" section, inserted into the Quality assurance chapter |
| `screenshots/` | The PNG screenshots taken from the release APK on an Android 16 emulator. `07b_post_filled.png` and `14b_profile_dark.png` are extra shots that the PDF does not use |
| `fonts/` | The Poppins files that the PDF embeds |
| `style.css` | Page layout and typography (A4, footer with page numbers, tables, diagrams, phone frames) |
| `tools/build.mjs` | Joins the parts, adds the cover, contents and part title pages, and prints the PDF |
| `tools/check.mjs` | Checks the assembled HTML: unique ids, working links, existing images, balanced tags |

## Rebuild the PDF

You need Node.js 20 or newer and Microsoft Edge or Google Chrome. Then run:

```
cd docs/tools
npm install
node build.mjs
node check.mjs
```

`build.mjs` writes the PDF to the project root. It prints the document twice so that the contents page carries real page numbers. If it cannot find a browser, set the `BROWSER` environment variable to the path of `msedge.exe` or `chrome.exe`.

Do not commit `docs/tools/node_modules` or `docs/_build.html`; both are generated.
