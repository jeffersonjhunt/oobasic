# Where OOBASIC comes from

**OOBASIC is an altered version of Microsoft GW-BASIC. It isn't the original, and Microsoft neither made it nor
supports it.** Microsoft released the 1983 source of GW-BASIC under the MIT licence
(<https://github.com/microsoft/GW-BASIC>). OOBASIC translates that 8086 source, by hand, to the 65C816 (and, at the tag `oobasic-1.0`, the
65C02).

| What | Whose | Licence |
|---|---|---|
| Every file that says "Derived from Microsoft GW-BASIC" in its first lines, or "Partly derived" for the routines it names | Microsoft Corporation, altered | MIT: [LICENSE](LICENSE), Microsoft's notice |
| Everything else here | Jefferson J. Hunt | MIT: [LICENSE](LICENSE), the second notice |
| `tools/oodos/`, borrowed unchanged from OODOS | Jefferson J. Hunt | MIT: [tools/oodos/LICENSE](tools/oodos/LICENSE) |

A derived file keeps Microsoft's copyright line. Whoever passes the program on passes `LICENSE` on with it. The
screen's font is OODOS's console font, taken from OODOS as it runs: OOBASIC carries none.

The behaviour follows Microsoft's source and, where IBM's BASIC 3.0 manual (1984) speaks, the manual; no text of the
manual is here. PC-BASIC and GW-BASIC 3.22 were run to compare their output, and no code of either is here.

GW-BASIC and Microsoft are Microsoft's names, and IBM is IBM's; they say here only where the work comes from.
