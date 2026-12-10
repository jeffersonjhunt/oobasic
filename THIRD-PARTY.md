# Third-party material

Everything not listed here is the project's own, under the second notice in [LICENSE](LICENSE) (MIT).
[NOTICE.md](NOTICE.md) says more about where OOBASIC comes from.

| What | From | Licence | Folder |
|---|---|---|---|
| GW-BASIC, translated from the 8086 to the 65C816: each file that says "Derived from Microsoft GW-BASIC" in its first lines, or "Partly derived" for the routines it names | Microsoft GW-BASIC (1983), <https://github.com/microsoft/GW-BASIC> | MIT, Microsoft's notice in [LICENSE](LICENSE); each derived file keeps Microsoft's copyright line | the top folder (`*.ASM`, `OOBASIC.INC`) and [`test/`](test/) (`mbf.py`, `basic.py`) |
| IBM VGA 8x16, the font `VGA8X16.BIN`, also inside `OOBASIC.816` | The Ultimate Oldschool PC Font Pack v2.2 by VileR (<https://int10h.org/oldschool-pc-fonts/>), its glyphs unchanged | CC BY-SA 4.0 ([docs/VGA8X16-LICENSE-CC-BY-SA-4.0.txt](docs/VGA8X16-LICENSE-CC-BY-SA-4.0.txt)) | the top folder, its licence in [`docs/`](docs/) |
| D-Flat 20, the window library `BASIC.APP` (the IDE, [`ide/`](ide/)) is built on, with its OO-2 port | Al Stevens, Dr. Dobb's Journal (1991-1995); taken at build time from oodos's `oodos2/dflat` at `OODOS_PIN`, nothing of it copied here | public domain, with credit to Dr. Dobb's Journal; the port MIT (oodos). The bundle carries its NOTICE and oodos's LICENSE as `DFLAT.TXT` | none: linked into `BASIC.APP` only |
