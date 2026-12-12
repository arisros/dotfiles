---
name: pptx-to-md
description: Convert PowerPoint decks (.pptx) into readable markdown, one .md per deck, with a rendered snapshot of every slide, every embedded picture extracted, and an "Image content" transcription under each image. Use when asked to read, parse, convert, or "make md from" a pptx or a folder of course slides, or when a folder has .pptx files without a matching .md.
---

# pptx-to-md

Turns `<deck>.pptx` into `<deck>.md` next to it, so later sessions read the markdown instead of the binary.

```
<deck>.md
images/<deck-slug>/sNN-slide.png     full render of slide NN
images/<deck-slug>/sNN-<hash>.png    picture embedded on slide NN (cropped as shown)
```

Each slide in the markdown is: `## Slide N`, the snapshot, the extracted text and tables in reading order, and the embedded pictures at their position. Every image is followed by:

```markdown
> **Image content:**
>
> TODO
```

The script does the mechanical part. Replacing every `TODO` is your job, and the conversion is not done until `grep -c TODO *.md` is 0.

## 1. Convert

```bash
python3 ~/.claude/skills/pptx-to-md/scripts/pptx2md.py <deck.pptx | folder> [...]
```

- Needs `python-pptx`, `Pillow`, `PyMuPDF` (`pip install python-pptx pillow pymupdf`).
- Snapshots are rendered through LibreOffice (`soffice`) when installed, otherwise Keynote on macOS. Keynote opens briefly and is closed again if the script started it. `--no-render` skips snapshots.
- An existing `.md` is skipped so transcriptions are not lost. `--force` regenerates it (and resets every `TODO`).
- Pictures reused on more than half of the slides (logos, template art) are dropped. Identical pictures are saved once and referenced from every slide that uses them.
- Text boxes sitting on the same line are joined with ` | `, which keeps hand-drawn grids and bit tables readable. Tables with no text are dropped.

## 2. Look at every image

Read each `sNN-slide.png` and each extracted picture. For many small pictures, a contact sheet (thumbnails with file names) is faster than one Read per file. Compare the snapshot against the extracted text of that slide.

## 3. Write the transcriptions

Put them in a JSON file in the scratchpad, keyed by image file name, then fill them in:

```bash
python3 ~/.claude/skills/pptx-to-md/scripts/describe.py "<deck>.md" descriptions.json
```

`describe.py` can be rerun; it replaces the block under each matching image and reports how many `TODO` remain.

What a transcription must contain:

| Image | Write |
|---|---|
| Slide snapshot, text only | One line saying the text below is complete. Still note anything the text loses: reading order across columns, superscripts, text cut off or hidden on the slide. |
| Slide snapshot with a drawn diagram, grid, waveform, or filled table | The content, not the look. Rebuild tables as markdown tables, list nodes and arrows of a diagram, give the values of a waveform. Shapes without text (dots, arrows, lines) exist only in the snapshot, so this block is their only record. |
| Picture of a table or chart | Transcribe the full table. |
| Picture of a diagram | Elements, labels, and direction of flow. |
| Photo or decoration | One line: `Photo: ...`, `Illustration: ...`, `Decorative: ...`. |

Rules:

- Transcribe what the slide says, including the lecturer's notation. If the slide has a typo or an inconsistency, keep it and add a short note, never silently fix it.
- Cross-check values against the extracted text. Animated or overlapping elements are sometimes missing from the snapshot but present in the text, and the reverse.
- Do not solve exercises in the transcription. An empty answer grid is described as empty.
- Write the transcription in English; quote slide text verbatim in its own language.

## 4. Finish

- `grep -c TODO *.md` is 0 for every converted deck.
- If the folder has a `CLAUDE.md`, add or update its module map (file, topic, exercises found). If it has none and holds a whole course, offer to create one.
