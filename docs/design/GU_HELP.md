# GU Help (design, draft)

Status: decided with the user on 2026-12-31 ("Decided" below); the trial on the PC is done, nothing is built.
For after 1.0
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

### The second trial: a network against the index

57 topics written for it (`docs/help/en.txt`), and 69 of the questions above, which were there before the topics
(`tools/dev/helptrial2.py`, `docs/help/questions.txt`). The network has the shape of c64-llm's router: hashed words, one
hidden layer (24), a class for each topic; trained in some 10 seconds from titles, example questions and texts.

| | right topic first | among the first three |
| --- | --- | --- |
| the index | 53 of 69 | 63 |
| the network, trained three times from another start | 57, 58, 55 | 65, 61, 61 |
| both, their answers added | 57 | 66 |

- Topics written for it help most: with the manuals' sections the index had 46 and 56 of 70.
- The network is a little better at the first answer; with so few questions that can be chance. Both together
  miss least.
- **Foreign questions:** the network alone was more than half sure of 6 of 20. The rule "half of the words or more unknown", which
  needs the list of words, caught 19 of 20, and refused 4 of our 69.
- The same limit as before: one author for topics and questions. Questions of users decide.
- Not tried: the network in the 6502's small numbers (4 and 8 bits), which costs c64-llm little.

## The finder: a neural network, with the word index beside it

**The network finds the topic, the index helps it** (the user: a network is far cooler; and it is at least as good). The index knows the
unknown words, and finds what has a name of its own: error numbers, commands, keys. Both are small: some 17 KB for the network with 200 topics, 25 KB
for the index (estimates). One topic file feeds both, so a new topic is a text and a short training on the PC.

**Three answers, not one.** One clear best topic is shown at once, whole, not word by word. Else the three best titles are shown, to click.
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
- **In every program's geos menu**, and **by key in every program**: a line "GU Help" in the task list (C= + RUN/STOP), which
  opens it in a task of its own, so that a program in the middle of something is left alone. A key of its own is not
  proposed: the resident code that would watch for it (KEXT) has 0 to 8 bytes free, and every C= key is some program's.
  With all task slots in use, the line says so.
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
| network | the weights, 4 and 8 bits | 17 KB |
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

1. Done, 2026-12-31: 57 topics, the index and a network on the PC.
2. Questions of others. The network in the 6502's numbers, on the PC first.
3. After 1.0: `FE_SEEK`, the help file, the accessory, the line in the task list.
4. All topics; `ask` in gush; the Companion installs the file.
5. German.
6. Later and optional: **a real language model through the Companion**, for what the help cannot answer: off until
   switched on, with a key of the user's own or a model on the PC, given our topics and manuals to answer from, and marked
   as AI. It can be wrong; the help is complete without it.

## Credit

Emrah Diril's name and MIT licence in the code, the manual, the README and the program's info box: the finder is modelled on
c64-llm's. Our topics and training are our own.

## Decided (the user, 2026-12-31)

- The network finds the topic, the index beside it; the answers are written texts, shown at once.
- A desk accessory on drive E, its texts and weights on the stick.
- In every geos menu, by key in every program, and in gush.
- Not sure: three titles to click.
- It covers GeoUltra, GUlliver and GUru.
- The Companion's language model later, optional.
- The trial now, the rest after 1.0.
