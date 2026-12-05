[Hazel](https://www.noodlesoft.com/) watches folders and executes actions (including your scripts) when conditions are matched. These are a few of the Hazel rules I am currently using. They're binary exports: double-click one to import it into Hazel, then adjust it there. Provisioning doesn't install them. After changing a rule in Hazel, export it back over the file here to keep the repo current.

### Desktop
- Watches `~/Desktop`. Creates `~/Desktop/Workbench` and moves here non-directory files added >7 days ago and not opened in the last 2 days.

### Downloads
- Watches `~/Downloads`.
- Applies blue color to newly added items for 1 day
- Checks PDFs for OCR layer. If it is missing, the PDF is opened in PDF Expert, OCRed, saved, and closed (logged to `~/Documents/hazel_ocr.log`).
- Makes `~/Downloads/DMGs` and moves there DMGs added more than 1 week ago.
- Creates `~/Downloads/Downloads Offload` and moves there non-directory files neither created nor opened in the last 6 months. These could be moved off to an external drive when attached (I use a [Keyboard Maestro](https://www.keyboardmaestro.com/) mounted volume trigger).
- Some file type sorting rules, off by default.

### Setapp
[Setapp](https://setapp.com/) provides lots of high-quality Mac (and iOS) apps under a subscription service. It uses `Setapp.app` to manage apps installed in `/Applications/Setapp/`, so I use this Hazel rule to generate a list of installed Setapp apps whenever a new app is added. The list output is `~/.dotfiles/install_lists/setapp-install.txt`, alongside the repo's other install lists. The rule simply runs an embedded form of `~/.dotfiles/utility/setapp-install.sh`, so you can do this without Hazel as well — but note the embedded copy is exactly that, a copy: `Setapp.hazelrules` is a binary export, so when the script changes, the rule has to be updated inside Hazel by hand and re-exported here.
