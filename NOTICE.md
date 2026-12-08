# Where OOBASIC comes from

**OOBASIC is an altered version of Microsoft GW-BASIC. It isn't the original, and Microsoft neither made it nor
supports it.** Microsoft released the 1983 source of GW-BASIC under the MIT licence
(<https://github.com/microsoft/GW-BASIC>). OOBASIC translates that 8086 source, by hand, to the 65C02 and the 65C816.

| What | Whose | Licence |
|---|---|---|
| Every file that says "Derived from Microsoft GW-BASIC" in its first lines, or "Partly derived" for the routines it names | Microsoft Corporation, altered | MIT: [LICENSE](LICENSE), Microsoft's notice |
| `srcnames.txt` and `ledger.txt`, which list the original's routine names | the list ours, the names Microsoft's | MIT: [LICENSE](LICENSE), both notices |
| Everything else here, but for the font | Jefferson J. Hunt | MIT: [LICENSE](LICENSE), the second notice |
| `oodos/`, borrowed unchanged from OODOS | Jefferson J. Hunt | MIT: [oodos/LICENSE](oodos/LICENSE) |
| `font/vga8x16.bin`, also inside `GWBASIC.816` | **IBM VGA 8x16**, from **The Ultimate Oldschool PC Font Pack** v2.2 by **VileR** (<https://int10h.org/oldschool-pc-fonts/>), converted, its glyphs unchanged | [Creative Commons Attribution-ShareAlike 4.0](font/LICENSE-CC-BY-SA-4.0.txt) |

A derived file keeps Microsoft's copyright line. Whoever passes the programs on passes `LICENSE` on with them, and
with `GWBASIC.816` the font's credit and licence too.

The behaviour follows Microsoft's source and, where IBM's BASIC 3.0 manual (1984) speaks, the manual; no text of the
manual is here. PC-BASIC and GW-BASIC 3.22 were run to compare their output, and no code of either is here.

GW-BASIC and Microsoft are Microsoft's names, and IBM is IBM's; they say here only where the work comes from.
