# GU Help (design, draft)

Status: draft of 2026-12-31, nothing is built or decided. For after 1.0
([#168](https://github.com/xahmol/geoultra/issues/168)). The idea comes from
[c64-llm](https://github.com/ediril/c64-llm) by Emrah Diril (MIT licence).

## What it is

A help one can ask in one's own words, without leaving the program one is in: "how do I print to
PDF", "geoWrite asks for a master disk". It shows a short answer and names the manual's section to
read on. It answers about GeoUltra, GUlliver and GUru; not about GEOS programs of others, but
for what GeoUltra does with them.

The answers are written texts, shown as they are. Nothing is made up on the machine.

## What c64-llm does, and what of it fits

It has two parts. The first finds one of 640 topics for a question: the words are hashed, and a small neural
network (6 KB for the chapter, one more for each chapter's topics) picks the topic, in some 25 ms at 1 MHz. The
second, a transformer, then says the topic's fixed answer word by word, in 2 to 4 seconds.

- **The second part does not help here.** It repeats an answer learnt by heart. A text file gives the same
  answer at once, exactly, longer when needed, and can be translated.
- **The first part is the question of this design:** a trained network, or a plain index of words? Its
  README gives 142 right, 9 refused and so 22 wrong of 173 questions it was not trained with.

## What was measured

A plain index over our own manuals, as they are (86 sections of the user, reference, network and C128 manuals),
with 70 questions written before the first run (`tools/dev/helptrial.py`):

| | right section first | among the first three |
| --- | --- | --- |
| words with their endings cut | 40 of 70 | 50 of 70 |
| and near misses for unknown words | 39 | 50 |
| and a list of some 60 synonyms | 46 | 56 |

- With the longest word misspelt (two letters swapped), 43 of 62 were still among the first three.
- The index is small: 1,304 word stems and 7,606 places for 126 KB of text.
- **Most misses are the manuals' doing, not the search's.** "Copy a file to another drive", "run two programs at
  once" or "keyboard shortcuts" have no section that says it in those words, or it is in one of 4,000 letters with
  much else. So short topics of their own are needed, with the words people use. A network needs them as well.
- **The score does not tell a foreign question.** "Fix my car engine" scored higher than several good ones.
  Counting unknown words does better: with "half of them or more unknown", five of six foreign questions were caught (not
  that one), and three of our 70 were refused wrongly ("can I use my sd2iec", "what is error 33", "keyboard shortcuts").
- The limits of this trial: one author for the questions, the synonyms and most of the manuals. It says that the way is
  worth going, not how well it will do for others. The two projects' figures cannot be compared: other questions,
  other topics.

## Proposal: a word index, and topics written for it

**An index first, the network only if it wins.** An index needs no training, tells why it chose, gets better with each
word added to a topic, and works the same in every language. Both would use the same topics and
example questions, so nothing is lost if the network proves better: step 2 compares them.

**Three answers, not one.** One clear best topic is shown at once. Else the three best titles are shown, to click.
When half of the question's words or more are unknown, it says which it does not know and shows the list of chapters.
So a wrong guess costs a click, and most foreign questions are not answered as if they were ours.

### Topics

Some 150 to 250, in a text file for each language, `docs/help/en.txt`, from which the index and the help
file are made:

```
[print-pdf]
title=Print to a PDF
ask=how do I make a pdf; save as pdf; print to a file
see=GeoUltra manual, "PostScript"
like=choose-printer, print-queue
text:
1. Settings > Printing: choose GU PDF.
2. Print in your program as always.
The file is in the folder print of the GEOULTRA folder.
```

- A topic is one question's answer: at most some 12 lines, so that it fits the box. Its text is written anew from
  the manual, not cut from it, and names menus as the screen does.
- `ask=` has three to six ways to put it. They count as much as the title.
- Error numbers, keys and gush commands are topics too, made from the reference manual's tables by the tool.
- c64-llm's own texts come from Commodore's books of 1982 and are not used.
- When the manual's section changes, the topic has to: the documentation check gets the list of `see=` lines.

### The program

- **A desk accessory**, so that it opens over geoWrite and any other program and gives the screen back. It uses the
  whole width, in 40 and in 80 columns: a line for the question, the answer below it, buttons for "back", the
  chapters and like topics. Keys as in GUlliver.
- In gush: `help` and a command stays as it is; `ask WORDS` gives the same answers as text.
- **It keeps no list of questions** and sends nothing anywhere.

### The help file

`GEOULTRA/help/en.guh` on the stick, for each language one; the program itself in the cartridge's drive E.
Texts can so be corrected without a new cartridge, and no language takes room there. Without the file the program says
where to get it. The Companion installs it with GeoUltra. The parts:

| Part | Contents | Size (estimate) |
| --- | --- | --- |
| head | mark, format, language, GeoUltra's version, where the parts are | 256 bytes |
| endings, small words, synonyms | the language's own, as tables: the program knows no language | 2 KB |
| words | 256 lists by the stem's hash: the stem, its topics, a weight for each | 25 KB |
| topics | title, text, manual section, like topics | 150 KB |

- **Finding:** cut the question into words, cut the endings, read each word's list, add the weights for each topic, take the
  best three. The weights are worked out on the PC, so the 6502 only adds. Few reads for each word.
- **Misspelt words:** an unknown word is compared with the words of one list more: the words sorted by length and first letter.
  One letter wrong, missing, too many, or two swapped.
- **Letters:** ä, ø and others are kept as base letters in the index (ä: a; ß: ss), so both spellings are found; the text
  has the language's own.

### What GeoUltra lacks for it

- **Reading in the middle of a file.** The file engine reads from the start only. Without that a desk accessory would
  have to read up to 180 KB for one answer. A call `FE_SEEK` for files on the Ultimate is needed (its firmware can do it). To check:
  the room in the engine's modules, and files on GEOS drives, which could stay without it.
- **A desk accessory has no REU of its own**: its program's banks are in use. So everything stays in the
  file but for the topic shown.
- **Its place in the menus.** GeoUltra's desktop lists at most eight accessories (other programs have limits of their own), and of drive E's only GU Folder is listed today
  (`SYSDRV_DAS`). GU Help would be the second, and takes a place from the user's own.

## Languages

English first. German next, as the manuals are there. Then as the language packs: a draft made with AI, marked as such, until
a native speaker has looked at it. Synonyms and example questions are written for each language, not translated.

## Tests

- **On the PC:** the finder in Python, and the 6502 code in the simulator against it, for all questions.
- **Questions of others.** The questions that count are not written by who writes the topics: asked for on
  #168, in the forum and of the testers, and half of them kept aside until the end.
- **When it is good enough** (proposal): of those kept aside, 7 of 10 right at once and 9 of 10 among the three. Of 20 foreign
  questions at most two answered as if sure.
- In VICE: the accessory over geoWrite, both widths; without the file; with a file cut short.

## Steps

1. The first 40 topics and the finder on the PC. Ask for questions.
2. The same topics with a small network, trained as c64-llm's first part, on the same kept-aside questions. Decide.
3. `FE_SEEK`, the help file, the accessory.
4. All topics; gush; the Companion.
5. German.

Steps 1 and 2 need no GeoUltra and tell whether the rest is worth it.

## Credit

If the network is used: Emrah Diril's MIT licence and name in the code, the manual, the README and the program's info box.
If only the idea: thanks for it in the same places but the code.

## To decide (the user)

1. An index first, with the network as the challenger (proposed), or the network from the start?
2. A desk accessory in every program (proposed), or a program of its own, opened from the desktop only?
3. The program on drive E and the texts on the stick (proposed; [PROGRAMS.md](PROGRAMS.md) keeps other programs off E), or both on the stick?
4. A place in every program's geos menu (proposed), or only in the desktop's?
