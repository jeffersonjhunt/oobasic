/**
 * @file test_ide.cpp
 * @brief The BASIC IDE, BASIC.APP (docs/basic-ide.md, milestones 2 to 4): typed at the shell, a program typed in its
 * edit box on the USB keyboard, run by F5 through OOBASIC's hook, and the screen's cells checked: the IDE's, OOBASIC's
 * while it runs, and the IDE's again, the cursor on the line and statement where the run stopped. The line checks on
 * Run and Save, and a program saved, opened again, and its file read back from the card by oofs. Then the line
 * tools: Check lines (F7), Renumber against OOBASIC's own RENUM, Auto numbers; the Edit menu's clipboard, the
 * Search menu's Find, Replace and Go to line, and the status bar's line and column. Then the help: F1 on a word,
 * the index against OOBASIC's own word table, a link, the Help menu; and the cursor and pointer after a run. Then
 * D-Flat's Undo and Redo in the IDE (oodos hw/future/undo.md): typing a word at a time on all four keys, the sort and
 * Renumber each one step, and the Edit menu's Undo and Redo dim or enabled. Then Find wrapping around, its word on
 * the status bar until the next key. Then the edit box's bottom scroll bar, as EDIT's, and a run that sorts nothing
 * leaving the program unchanged. Then EDIT's window frame: the system menu, moved, sized, maximized and closed. Then
 * Save and F5 writing a long program in one FS_WRITE, and F5 leaving RUN.BAS as it is when it holds the program. Then
 * a long typed line staying one line, and Ins's overtype. Then a key pressed as "Press any key" shows. Then F5 and Save
 * asking before they tidy the program, No leaving it as it is, an edit asking again, Esc running nothing, and the demo
 * FIB.BAS run unchanged. Then several programs at once (docs/basic-ide-2.8.md, milestone 1): F5 and F8 each window's
 * own, Undo, the changed mark and Insert, Close and Exit asking for the changed ones, the Window menu and More
 * windows, the run in the program's folder, and the command line's files. Then Options (milestone 2): Display's three
 * colour schemes, Tabs, Save options and OPTIONS.TXT read at the start, with names it doesn't know and with none,
 * and (OODOS 2.15) the bundle Basic was run from found by argv[0], wherever the current folder is.
 * Then File, OODOS shell (milestone 3): EXIT back to the windows as they were, the shell's exit code and Pause, files
 * changed in the shell asked about, and the shell run again and again. Then the Utilities menu's ASCII table, its
 * grid, its ways of choosing and Enter's CHR$(n), and the Edit menu's Upcase and Statistics (milestone 4). Then the
 * Window menu's Tile and Cascade and Compare (milestone D, D-Flat's): two programs compared by number, stepped
 * through and copied each way, a renumbered copy by text, and one, two and three windows tiled and cascaded. Then
 * (OODOS 2.9, its font manager) Display's Font list: a font chosen, saved as FONT= and shown from the next start, and
 * a saved font that can't be had giving way to the console's. Then (OODOS 2.12) Basic at the terminal's size, 80 x 30
 * and a smaller font's 106 x 43, following a change of font.
 * @copyright Copyright (c) 2026 Jefferson J. Hunt (MIT)
 *
 * The card is idecard.img (tests.cmake): the shell, OOBASIC.816 and BASIC.APP in SYSTEM:/System/Commands, the demo
 * FIB.BAS in SYSTEM:/Demos, and GWV.IMG, an empty OOFS volume, in the FAT root. The screen is read as the card shows it
 * (the text layer the card's registers name now), so the same calls read the IDE's screen and OOBASIC's. (OODOS 2.12,
 * oodos#94) The IDE's screen is terminal 0's second screen, read at the terminal's size from layer 0's registers
 * (OOBASIC's, by the test API's screen_text); its text cursor is sprite 1, the terminal's, its place in pixels giving
 * its cell by the font's cell size; and the IDE's COM1 lines come inside ESC _ and ESC \, which the screen drops.
 *
 * OB_IDE_FRAMES=<a folder> writes a few frames there as PPM files (the editor, OOBASIC's output, an error landed on,
 * the line tools' dialogs and results), for a person to look at; nothing checks them.
 */

#include "kernel_rig.h"
#include "main_screen.h"

#include "dp_video.h"
#include "fs_rig.h"
#include "usb_card.h"

#include <algorithm>
#include <cctype>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <iterator>
#include <map>
#include <regex>
#include <set>
#include <string>
#include <vector>

using namespace oodos_rig;
using ooe::emu::DpVideo;

namespace
{
    const std::string IDECARD = OOBASIC_IDECARD, OOFS = OODOS_OOFS, SCRATCH = OODOS_SCRATCH, IBMRES = OOBASIC_IBMRES,
                      FIB = OOBASIC_FIB;
    // Basic's title, as its window's top border shows it: "Basic " and IDE_VERSION, read from ide/basic.c (tests.cmake)
    const std::string BASIC_TITLE = std::string("Basic ") + OOBASIC_IDE_VERSION;
    constexpr unsigned ROWS = 30, W = 640, H = 480;
    constexpr uint16_t K_H_ALT = 0x49, K_H_ALT2 = 0x4A; // (OODOS 2.12) the terminal's second screen, by its two layouts
    // USB HID usages
    constexpr uint8_t U_A = 0x04, U_B = 0x05, U_C = 0x06, U_E = 0x08, U_F = 0x09, U_G = 0x0A, U_H = 0x0B,
                      U_I = 0x0C, U_K = 0x0E, U_N = 0x11, U_O = 0x12, U_R = 0x15, U_S = 0x16, U_U = 0x18, U_V = 0x19,
                      U_W = 0x1A, U_X = 0x1B, U_Y = 0x1C, U_Z = 0x1D, U_ENTER = 0x28, U_ESC = 0x29, U_BS = 0x2A, U_F1 = 0x3A, U_RIGHT = 0x4F,
                      U_TAB = 0x2B, U_F3 = 0x3C, U_F4 = 0x3D, U_F5 = 0x3E, U_F6 = 0x3F, U_F7 = 0x40, U_F8 = 0x41, U_PAUSE = 0x48, U_INS = 0x49,
                      U_HOME = 0x4A, U_DEL = 0x4C, U_END = 0x4D, U_DOWN = 0x51, U_UP = 0x52, U_LCTRL = 0xE0,
                      U_LSHIFT = 0xE1, U_LALT = 0xE2;
    constexpr unsigned EDIT_X = 2, EDIT_Y = 3; // the edit box's first cell: inside the application's border, the
                                               // menu bar and its own border

    std::string upper(std::string s)
    {
        for (char &c : s)
            c = static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
        return s;
    }

    /// A row that is OOBASIC's prompt: "Ok", and nothing or the cursor's cell after it.
    bool is_ok(const std::string &row)
    {
        return row.compare(0, 2, "OK") == 0 && row.find_first_not_of(' ', 3) == std::string::npos &&
               !std::isalnum(static_cast<unsigned char>(row[2]));
    }

    struct Ide : Boot
    {
        std::shared_ptr<ooe::emu::MemoryMedia> media; // the card, its bytes the test's to read

        Ide() : Ide(card_media(IDECARD)) {}
        explicit Ide(std::shared_ptr<ooe::emu::MemoryMedia> m) : Boot(m), media(std::move(m))
        {
            REQUIRE(prompt(*this));
        }

        const DpVideo &card() { return *rig.session().dp_video(); }

        /// The machine's milliseconds since power-on.
        unsigned long now() const { return static_cast<unsigned long>(rig.cycles() * 1000 / rig.cpu_hz()); }

        /// The surface layer 0 shows (its MAP register).
        uint16_t map()
        {
            const DpVideo &c = card();
            return static_cast<uint16_t>(c.peek(DpVideo::LAYER0 + DpVideo::MAP) |
                                         c.peek(DpVideo::LAYER0 + DpVideo::MAP + 1) << 8);
        }
        /// (OODOS 2.12, oodos#94) The IDE's screen shown: D-Flat's screen is terminal 0's second screen (ESC [ ? 1049 h),
        /// the kernel's surface K_H_ALT or K_H_ALT2 by its two layouts. OOBASIC's own screen, while it runs, is its own.
        bool ide_shown()
        {
            const uint16_t h = map();
            return h == K_H_ALT || h == K_H_ALT2;
        }
        /// The screen's columns and rows: the IDE's, the terminal's size (layer 0's COLS and ROWS registers); OOBASIC's,
        /// 80 by 30 as screen_text() reads it.
        unsigned cols()
        {
            const DpVideo &c = card();
            return ide_shown() ? c.peek(DpVideo::LAYER0 + DpVideo::COLS) | c.peek(DpVideo::LAYER0 + DpVideo::COLSHI) << 8
                               : 80;
        }
        unsigned nrows()
        {
            const DpVideo &c = card();
            return ide_shown() ? c.peek(DpVideo::LAYER0 + DpVideo::ROWS) | c.peek(DpVideo::LAYER0 + DpVideo::ROWSHI) << 8
                               : ROWS;
        }

        /// The screen's rows as the card shows them, upper case, each padded to 80 columns: the IDE's read from its
        /// surface at the terminal's size, OOBASIC's by screen_text().
        std::vector<std::string> rows()
        {
            std::vector<std::string> r;
            if (ide_shown())
            {
                const unsigned w = cols(), n = nrows();
                const std::vector<uint8_t> b = card().handle_read(map(), 0, size_t{w} * n * 2);
                if (b.size() == size_t{w} * n * 2)
                {
                    for (unsigned y = 0; y < n; ++y)
                    {
                        std::string line;
                        for (unsigned x = 0; x < w; ++x)
                        {
                            const uint8_t c = b[(y * w + x) * 2];
                            line += c >= 0x20 && c < 0x7F ? static_cast<char>(std::toupper(c)) : '.';
                        }
                        if (line.size() < 80)
                            line.resize(80, ' ');
                        r.push_back(line);
                    }
                    return r;
                }
            }
            const std::string t = rig.screen_text();
            size_t at = 0;
            while (at < t.size() && r.size() < ROWS)
            {
                const size_t e = t.find('\n', at);
                std::string line = upper(t.substr(at, e == std::string::npos ? std::string::npos : e - at));
                line.resize(80, ' ');
                r.push_back(line);
                if (e == std::string::npos)
                    break;
                at = e + 1;
            }
            r.resize(ROWS, std::string(80, ' '));
            return r;
        }
        std::string row(unsigned y)
        {
            const auto r = rows();
            return y < r.size() ? r[y] : std::string(80, ' ');
        }
        /// The edit box's row y empty within a moment; the screen said if not.
        bool row_blank(unsigned y)
        {
            const bool got =
                wait([&] { return row(y).substr(EDIT_X, 70).find_first_not_of(' ') == std::string::npos; }, 3000);
            if (!got)
            {
                std::printf("  row %u never emptied:\n", y);
                dump();
            }
            return got;
        }
        void dump()
        {
            const auto r = rows();
            for (unsigned y = 0; y < r.size(); ++y)
                std::printf("  %2u |%s|\n", y, r[y].c_str());
        }

        /// Run until `ok()` holds, within `limit_ms`, COM1 taken in meanwhile.
        template <typename F> bool wait(F ok, unsigned limit_ms = 5000)
        {
            for (unsigned t = 0; t <= limit_ms; t += 10)
            {
                if (ok())
                    return true;
                rig.run_for(ms(10));
                out += rig.take_output();
            }
            return false;
        }
        /// (oobasic#38) What the keys asked for done and on the screen: the machine quiet (kernel_rig.h's settle: Basic,
        /// or OOBASIC, asleep on its next key or event, no file read or console call under way, nothing else to run)
        /// and the video card done with every command it was sent (video_card_idle), so its cells read as drawn:
        /// main_screen.h's basic_done, REQUIREd within `limit_ms` of the machine's time. In place of a fixed time after
        /// each key; a check made while D-Flat is still drawing would see the screen before.
        void calm(unsigned limit_ms = 15000) { REQUIRE(main_screen::basic_done(*this, limit_ms)); }
        /// calm(), and how long it took, in the machine's milliseconds (a help page is drawn as it is read, a line at
        /// a time: a measurement, said by some tests, never checked).
        unsigned long settle(unsigned limit_ms = 30000)
        {
            const unsigned long t = now();
            calm(limit_ms);
            return now() - t;
        }
        /// (oobasic#38) Nothing more to come until a key: calm(), with no program waiting out a deadline either
        /// (kernel_rig.h's settle with `deadlines`: every program asleep on a key or an event, none on a time-out),
        /// REQUIREd within `limit_ms`. What a check that something did not happen waits for, in place of a span of
        /// time: from here nothing changes until the test sends something.
        void idle(unsigned limit_ms = 15000)
        {
            REQUIRE(oodos_rig::settle(*this, limit_ms, true));
            calm(limit_ms);
        }
        /// The edit box's row y, its blanks at the end dropped.
        std::string erow(unsigned y)
        {
            std::string l = row(y).substr(EDIT_X, 70);
            l.erase(l.find_last_not_of(' ') + 1);
            return l;
        }
        /// The edit box's row y is `s` (without case) within a moment, nothing more; the screen said if not.
        bool erow_is(unsigned y, const std::string &s)
        {
            const bool got = wait([&] { return erow(y) == upper(s); }, 3000);
            if (!got)
            {
                std::printf("  row %u is \"%s\", not \"%s\":\n", y, erow(y).c_str(), s.c_str());
                dump();
            }
            return got;
        }
        /// The edit box's first n rows, as erow() gives them.
        std::vector<std::string> erows(unsigned n)
        {
            std::vector<std::string> r;
            for (unsigned y = EDIT_Y; y < EDIT_Y + n; ++y)
                r.push_back(erow(y));
            return r;
        }
        /// The edit box's first rows are `want` (as erow() gives them) within a moment; the screen said if not.
        bool erows_are(const std::vector<std::string> &want)
        {
            std::vector<std::string> u;
            for (const std::string &w : want)
                u.push_back(upper(w));
            const bool got = wait([&] { return erows(static_cast<unsigned>(u.size())) == u; }, 3000);
            if (!got)
                dump();
            return got;
        }
        /// The cell at (x, y), its character and attribute, from the text surface the card shows (its layer 0's map),
        /// a row cols() cells.
        std::vector<uint8_t> cell(unsigned x, unsigned y)
        {
            const std::vector<uint8_t> b = card().handle_read(map(), (y * cols() + x) * 2, 2);
            REQUIRE(b.size() == 2);
            return b;
        }
        /// The attribute of the cell at (x, y).
        uint8_t attr(unsigned x, unsigned y) { return cell(x, y)[1]; }
        /// The character of the cell at (x, y).
        uint8_t ch(unsigned x, unsigned y) { return cell(x, y)[0]; }
        /// The first row from `from` holding `s` (without case), within `limit_ms`: REQUIREd, the screen said if none.
        unsigned find(const std::string &s, unsigned from = 0, unsigned limit_ms = 5000)
        {
            unsigned y = 0;
            const std::string u = upper(s);
            const bool got = wait([&] {
                const auto r = rows();
                for (y = from; y < r.size(); ++y)
                    if (r[y].find(u) != std::string::npos)
                        return true;
                return false;
            }, limit_ms);
            if (!got)
            {
                std::printf("  no row held \"%s\":\n", s.c_str());
                dump();
            }
            REQUIRE(got);
            return y;
        }
        /// Row y holds `s` (without case) within `limit_ms`; the screen said if it never does.
        bool row_has(unsigned y, const std::string &s, unsigned limit_ms = 5000)
        {
            const std::string u = upper(s);
            const bool got = wait([&] { return row(y).find(u) != std::string::npos; }, limit_ms);
            if (!got)
            {
                std::printf("  row %u never held \"%s\":\n", y, s.c_str());
                dump();
            }
            return got;
        }
        /// The column of `s` in row y (REQUIREd there).
        unsigned col(unsigned y, const std::string &s)
        {
            const size_t at = row(y).find(upper(s));
            if (at == std::string::npos)
                dump();
            REQUIRE(at != std::string::npos);
            return static_cast<unsigned>(at);
        }

        /// A key on the USB keyboard, pressed and let go, each change read by the kernel (main_screen.h's usb_tap),
        /// `mod` (0 none) held round it: what it asks for may still be under way. For a key sent while a program
        /// runs on (^C, a key to a running program); the rest use key(), with(), with2() and type().
        void tap(uint8_t usage, uint8_t mod = 0) { main_screen::usb_tap(*this, usage, mod); }
        /// A key, `mod` (0 none) held round it, given to the USB card whole (the card reports each change a poll apart),
        /// and the machine not run: for a test that watches what the key does from its first moment (writes_until).
        void send(uint8_t usage, uint8_t mod = 0)
        {
            if (mod)
                REQUIRE(rig.usb_key(mod, true));
            REQUIRE(rig.usb_key(usage, true));
            REQUIRE(rig.usb_key(usage, false));
            if (mod)
                REQUIRE(rig.usb_key(mod, false));
        }
        /// A key on the USB keyboard, pressed and let go, and what it asked for done (calm()).
        void key(uint8_t usage)
        {
            tap(usage);
            calm();
        }
        /// A modifier held with a key, and what they asked for done.
        void with(uint8_t mod, uint8_t usage)
        {
            tap(usage, mod);
            calm();
        }
        /// Two modifiers held with a key (Shift+Alt+Backspace), and what they asked for done: each change read by the
        /// kernel before the next.
        void with2(uint8_t mod1, uint8_t mod2, uint8_t usage)
        {
            REQUIRE(rig.usb_key(mod1, true));
            REQUIRE(keys_sent(*this));
            tap(usage, mod2);
            REQUIRE(rig.usb_key(mod1, false));
            REQUIRE(keys_sent(*this));
            calm();
        }
        /// Text typed on the USB keyboard, as written, and what it asked for done.
        void type(const std::string &t)
        {
            main_screen::usb_text(*this, t);
            calm();
        }
        /// A dialog's name field emptied and `name` typed in it, then Enter.
        void name(const std::string &n)
        {
            key(U_END);
            for (int i = 0; i < 24; ++i)
                key(U_BS);
            type(n + "\r");
        }

        /// A dialog's box emptied (up to 8 characters) and `v` typed in it.
        void field(const std::string &v)
        {
            key(U_END);
            for (int i = 0; i < 8; ++i)
                key(U_BS);
            type(v);
        }
        /// File, Save as...: `path` (".BAS" added), and the IDE's COM1 line that it was saved.
        void save_as(const std::string &path)
        {
            with(U_LALT, U_F);
            key(U_A);
            find("Save as", 0, 5000);
            name(path);
            REQUIRE(until("basic: saved " + path + ".BAS (", 10000));
        }
        /// File, Open...: `path`, and the IDE's COM1 line that it was opened.
        void open_path(const std::string &path)
        {
            with(U_LCTRL, U_O);
            find("Open", 0, 5000);
            name(path);
            REQUIRE(until("basic: opened " + path + " (", 10000));
        }
        /// Run, Renumber...: the dialog's new start, from line and step, OK, and the IDE's COM1 line that it was
        /// done. The references to lines not there, as the IDE said them on COM1 ("999 in 130"), in order.
        std::vector<std::string> renumber(const std::string &nw, const std::string &from, const std::string &step,
                                          const char *frame_name = nullptr)
        {
            command_clear();
            with(U_LALT, U_R);
            key(U_N);
            find("Renumber", 0, 5000);
            field(nw);
            key(U_TAB);
            field(from);
            key(U_TAB);
            field(step);
            if (frame_name)
                frame(frame_name);
            type("\r");
            REQUIRE(until("basic: renumbered ", 10000));
            std::vector<std::string> und;
            const std::string u = "basic: undefined line ";
            for (size_t at = out.find(u); at != std::string::npos; at = out.find(u, at + 1))
                und.push_back(out.substr(at + u.size(), out.find("\r\n", at) - at - u.size()));
            return und;
        }
        /// A line typed at OOBASIC's prompt and run: the rows it printed, from its own row (the last that starts
        /// with it) to the next "Ok", REQUIREd within `limit_ms`.
        std::vector<std::string> basic(const std::string &line, unsigned limit_ms = 20000)
        {
            type(line + "\r");
            const std::string u = upper(line);
            std::vector<std::string> said;
            const bool got = wait([&] {
                const auto r = rows();
                int at = -1;
                for (unsigned y = 0; y < ROWS; ++y)
                    if (r[y].compare(0, u.size(), u) == 0)
                        at = static_cast<int>(y);
                if (at < 0)
                    return false;
                for (unsigned y = static_cast<unsigned>(at) + 1; y < ROWS; ++y)
                    if (is_ok(r[y]))
                    {
                        said.assign(r.begin() + at + 1, r.begin() + y);
                        return true;
                    }
                return false;
            }, limit_ms);
            if (!got)
            {
                std::printf("  OOBASIC never said Ok after %s:\n", line.c_str());
                dump();
            }
            REQUIRE(got);
            return said;
        }

        /// BASIC typed at the prompt, and its screen up: the title, the menu bar, an empty program.
        void start()
        {
            const unsigned long t = now();
            main_screen::shell_command(*this, "BASIC");
            REQUIRE(until("basic: at text="));
            REQUIRE(row_has(0, BASIC_TITLE, 10000));
            std::printf("  BASIC typed to its screen up: %lu ms of the machine's\n", now() - t);
        }
        /// The program typed into the edit box from its top, a line at a time (Enter after each but the last), each
        /// seen on its row before the next is typed: the edit box takes keys more slowly than the USB keyboard can
        /// send them, and its queue would overflow over a long program.
        void program(const std::vector<std::string> &lines)
        {
            const unsigned long t = now();
            size_t n = 0;
            for (size_t i = 0; i < lines.size(); ++i)
            {
                type(lines[i] + (i + 1 < lines.size() ? "\r" : ""));
                n += lines[i].size() + 1;
                if (!lines[i].empty() && i < 25)
                    REQUIRE(row_has(EDIT_Y + static_cast<unsigned>(i), lines[i], 30000));
            }
            if (n > 200)
                std::printf("  %zu characters typed in %lu ms of the machine's\n", n, now() - t);
        }

        /// A cell's width and height in pixels: the IDE's, the terminal's font's (layer 0's CELLW and CELLH); 8 by 16
        /// otherwise.
        std::pair<unsigned, unsigned> cell_size()
        {
            const DpVideo &c = card();
            const unsigned w = ide_shown() ? c.peek(DpVideo::LAYER0 + DpVideo::CELLW) : 0,
                           h = ide_shown() ? c.peek(DpVideo::LAYER0 + DpVideo::CELLH) : 0;
            return {w ? w : 8, h ? h : 16};
        }
        /// (OODOS 2.13, oodos#125 and #140) Whether OODOS has the card draw the text cursor and the mouse pointer (the
        /// card has the feature bits, and TERM.BIN took them: its h_cur and h_ptr, bit 7), or draws them as sprites 1
        /// and 0, as oodos's own tests read them (test_oo2_dflat.cpp's Demo::cursor and Demo::pointer).
        bool card_draws(const char *flag)
        {
            uint32_t &at = flags[flag];
            if (!at)
            {
                const auto l = rig.label_long(flag);
                REQUIRE(l.has_value());
                at = *l;
            }
            return (rig.peek_physical(at) & 0x80) != 0;
        }
        std::map<std::string, uint32_t> flags; // (their addresses, looked up once)
        /// The text cursor: its cell (x, y), from wherever it is drawn: the card's cursor registers (2.13), or sprite 1
        /// in the card's sprite table (SPRTAB; OODOS 2.12: the terminal's, which draws the cursor for D-Flat's port),
        /// its place in pixels by the cell's size; (~0, ~0) before it is first drawn.
        std::pair<unsigned, unsigned> cursor()
        {
            if (card_draws("h_cur"))
            {
                const Sprite s = sprite(1);
                const auto cs = cell_size();
                return {s.x / cs.first, s.y / cs.second};
            }
            const DpVideo &c = card();
            const unsigned tab = c.peek(DpVideo::SPRTAB) | c.peek(DpVideo::SPRTAB + 1) << 8;
            const std::vector<uint8_t> e = c.handle_read(static_cast<uint16_t>(tab), 8, 8);
            if (e.size() != 8) // (2.12: the terminal's table has no cursor's entry until it is first drawn)
                return {~0u, ~0u};
            const unsigned x = e[2] | (e[3] & 3) << 8, y = e[4] | (e[5] & 3) << 8;
            const auto cs = cell_size();
            return {x / cs.first, y / cs.second};
        }
        /// Sprite n's place in pixels and its depth (0 off, 3 shown): 0 the pointer, 1 the text cursor. From the card's
        /// sprite table, or (2.13) from the card's pointer registers (its hotspot's place, shown or not) and cursor
        /// registers (its cell's top left, shown or not), when the card draws them.
        struct Sprite
        {
            unsigned x = 0, y = 0, depth = 0;
        };
        Sprite sprite(unsigned n)
        {
            const DpVideo &c = card();
            if (n == 0 && card_draws("h_ptr"))
                return {c.peek(0x32) | c.peek(0x33) << 8u, c.peek(0x34) | c.peek(0x35) << 8u,
                        (c.peek(0x30) & 1) ? 3u : 0u};
            if (n == 1 && card_draws("h_cur"))
            {
                const unsigned cw = c.peek(0x1A), ch = c.peek(0x1B), nrow = c.peek(0x1D);
                const unsigned top = ch ? ((c.peek(0x17) | c.peek(0x18) << 8) / ch) : 0; // layer 0's top row (VSCROLL)
                const unsigned cx = c.peek(0x74) | c.peek(0x75) << 8, cy = c.peek(0x76) | c.peek(0x77) << 8;
                return {cx * cw, nrow ? (cy + nrow - top % nrow) % nrow * ch : cy * ch, (c.peek(0x70) & 1) ? 3u : 0u};
            }
            const unsigned tab = c.peek(DpVideo::SPRTAB) | c.peek(DpVideo::SPRTAB + 1) << 8;
            const std::vector<uint8_t> e = c.handle_read(static_cast<uint16_t>(tab), static_cast<uint16_t>(n * 8), 8);
            if (e.size() != 8) // (2.12: not drawn yet, so not in the terminal's table)
                return {};
            return {e[2] | (e[3] & 3u) << 8, e[4] | (e[5] & 3u) << 8, (e[6] >> 2) & 3u};
        }
        int px = 320, py = 240; // where mouse_to() left the pointer: the screen's middle at first
        /// The USB mouse moved, as the host's pointer moves it, to pixel (x, y) from where it was.
        void mouse_to(int x, int y)
        {
            ooe::emu::UsbCard *u = rig.session().usb();
            REQUIRE(u != nullptr);
            while (px != x || py != y)
            {
                px += x - px > 40 ? 40 : x - px < -40 ? -40 : x - px;
                py += y - py > 40 ? 40 : y - py < -40 ? -40 : y - py;
                u->mouse_to(px, py);
                REQUIRE(keys_sent(*this)); // (each step read before the next, as a hand's pace gives)
            }
            calm();
        }
        /// The left button clicked on cell (x, y).
        void click_at(unsigned x, unsigned y)
        {
            mouse_to(static_cast<int>(x * 8 + 4), static_cast<int>(y * 16 + 8));
            click();
        }
        /// The first column of row y whose character is `c`, from column `from`; -1 if none.
        int col_of(uint8_t c, unsigned y, unsigned from = 0)
        {
            for (unsigned x = from, w = cols(); x < w; ++x)
                if (ch(x, y) == c)
                    return static_cast<int>(x);
            return -1;
        }
        /// The USB mouse's left button clicked where the pointer is.
        void click()
        {
            ooe::emu::UsbCard *u = rig.session().usb();
            REQUIRE(u != nullptr);
            u->mouse_buttons(1);
            REQUIRE(keys_sent(*this)); // (the press read before the release)
            u->mouse_buttons(0);
            REQUIRE(keys_sent(*this));
            calm();
        }
        /// The cursor at cell (x, y) within a moment; said if not.
        bool cursor_at(unsigned x, unsigned y)
        {
            const bool got = wait([&] { return cursor() == std::make_pair(x, y); }, 2000);
            if (!got)
            {
                const auto c = cursor();
                std::printf("  the cursor is at (%u, %u), not (%u, %u)\n", c.first, c.second, x, y);
                dump();
            }
            return got;
        }

        /// F5, and OOBASIC's screen up with its "Press any key" row (its row), the IDE's COM1 line "basic: run" seen.
        int run_to_key(unsigned limit_ms = 30000)
        {
            command_clear();
            tap(U_F5); // (the run goes on: waited for below)
            REQUIRE(until("basic: run\r\n", 10000));
            const unsigned long t = now();
            unsigned y = 0;
            const bool got = wait([&] {
                const auto r = rows();
                for (y = 0; y < ROWS; ++y)
                    if (r[y].find("PRESS ANY KEY TO RETURN TO THE IDE") != std::string::npos)
                        return true;
                return false;
            }, limit_ms);
            if (!got)
                dump();
            REQUIRE(got);
            std::printf("  F5 to OOBASIC's \"Press any key\": %lu ms of the machine's\n", now() - t);
            return static_cast<int>(y);
        }
        /// The question whether to tidy the program, up (its last line on the screen), and `answer` pressed in it (Y,
        /// N or Esc): the IDE's COM1 line for the answer, "basic: tidy? yes", "no" or "cancel", REQUIREd.
        void answer_tidy(uint8_t answer, const char *frame_name = nullptr)
        {
            find("Tidy the program in the editor too?", 0, 5000);
            if (frame_name)
                frame(frame_name);
            key(answer);
            REQUIRE(until(answer == U_Y ? "basic: tidy? yes\r\n" : answer == U_N ? "basic: tidy? no\r\n"
                                                                                 : "basic: tidy? cancel\r\n",
                          5000));
        }
        /// A key at OOBASIC's "Press any key", and the IDE back: its title, and its COM1 lines (the result, and the
        /// times it says: printed). The result line, from "basic: ran".
        std::string back()
        {
            const unsigned long t = now();
            key(U_X);
            REQUIRE(until("basic: screen given up in ", 10000));
            REQUIRE(until("\r\n"));
            REQUIRE(row_has(0, BASIC_TITLE, 10000));
            std::printf("  the key to the IDE's screen back: %lu ms of the machine's\n", now() - t);
            return result();
        }
        /// The IDE's lines after a run: its times said, the result line returned.
        std::string result()
        {
            REQUIRE(until("basic: ran ", 10000));
            REQUIRE(until("\r\n"));
            const size_t g = out.rfind("basic: screen given up in ");
            if (g != std::string::npos)
                std::printf("  %s\n", out.substr(g, out.find("\r\n", g) - g).c_str());
            const size_t at = out.rfind("basic: ran ");
            return out.substr(at, out.find("\r\n", at) - at);
        }
        /// The FS_WRITE calls (OODOS's $0307) the machine makes until COM1 says `text`, within `limit_ms` of the
        /// machine's (REQUIREd): each call taken at the calls' entry, $00F800, the machine run an instruction at a time
        /// meanwhile.
        unsigned writes_until(const std::string &text, unsigned limit_ms = 30000)
        {
            unsigned n = 0;
            const unsigned long end = now() + limit_ms;
            if (seen > out.size())
                seen = 0;
            out += rig.take_output();
            while (out.find(text, seen) == std::string::npos)
            {
                if (now() > end)
                    std::printf("  no \"%s\" in:\n%s\n", text.c_str(), out.c_str());
                REQUIRE(now() <= end);
                if (rig.break_at_long(0x00F800, ms(5), [](const Rig &r) { return r.regs816().x == 0x0307; }))
                {
                    ++n;
                    rig.run(1); // (past the entry)
                }
                out += rig.take_output();
            }
            return n;
        }
        /// COM1's text so far forgotten, so until() looks only at what comes next.
        void command_clear()
        {
            out += rig.take_output();
            out.clear();
            seen = 0;
        }

        /// The status bar, the application's last row.
        std::string status() { return row(nrows() - 1); }
        bool status_has(const std::string &s, unsigned limit_ms = 3000) { return row_has(nrows() - 1, s, limit_ms); }

        /// A file's bytes on a volume the card's FAT root holds, by oofs, as the OO-2 left the card.
        std::vector<uint8_t> volume_file(const std::string &volume, const std::string &path) const
        {
            const std::vector<uint8_t> oof = fat_file(media->bytes(), volume);
            std::system(("mkdir -p '" + SCRATCH + "'").c_str());
            const std::string img = SCRATCH + "/" + volume, got = SCRATCH + "/got";
            {
                std::ofstream f(img, std::ios::binary);
                f.write(reinterpret_cast<const char *>(oof.data()), static_cast<std::streamsize>(oof.size()));
            }
            std::remove(got.c_str());
            const std::string cmd = "'" + OOFS + "' '" + img + "' cp ':" + path + "' '" + got + "'";
            const int rc = std::system(cmd.c_str());
            if (rc != 0)
                std::printf("  %s: %d\n", cmd.c_str(), rc);
            std::ifstream f(got, std::ios::binary);
            return {std::istreambuf_iterator<char>(f), std::istreambuf_iterator<char>()};
        }

        /// The next frame, written as NAME.ppm in OB_IDE_FRAMES's folder if it names one.
        void frame(const char *name)
        {
            const char *dir = std::getenv("OB_IDE_FRAMES");
            if (!dir || !*dir)
                return;
            const uint64_t f = rig.session().video_frames();
            while (rig.session().video_frames() < f + 2)
                rig.run_for(ms(5));
            const uint32_t *p = rig.session().video_frame();
            if (!p)
                return;
            std::ofstream o(std::string(dir) + "/" + name + ".ppm", std::ios::binary);
            o << "P6\n" << W << " " << H << "\n255\n";
            for (unsigned i = 0; i < W * H; ++i)
            {
                const char rgb[3] = {static_cast<char>(p[i] & 0xFF), static_cast<char>((p[i] >> 8) & 0xFF),
                                     static_cast<char>((p[i] >> 16) & 0xFF)};
                o.write(rgb, 3);
            }
        }
    };

    /// The edit box's row of the program's line that starts `start` (searched from the edit box's first row).
    unsigned line_row(Ide &m, const std::string &start) { return m.find(start, EDIT_Y); }
} // namespace

// 1. BASIC starts: Basic and its version in the top border, the menu bar's File and Run, an empty
// untitled program in the edit box, the cursor at its first cell. Alt+R pulls the Run menu down, its two items there.
// Alt+X ends it with no question, and the shell's prompt is back, nothing of Basic's left on the console's screen and
// no "basic: done" (oobasic#15: it was said on the console after the screen was given back; COM1's other lines, which
// the tests read and the user doesn't see, stay). Guards the bundle being found and run by its name, the menus
// the milestone gives, and Basic ending quietly, as EDIT does.
TEST(basic_starts_with_its_title_menus_and_an_empty_program)
{
    Ide m;
    m.start();
    CHECK(m.row_has(1, "File"));
    CHECK(m.row_has(1, "Run"));
    CHECK(m.row_has(2, "Untitled"));
    CHECK(m.row(EDIT_Y).substr(EDIT_X, 70).find_first_not_of(' ') == std::string::npos);
    CHECK(m.cursor_at(EDIT_X, EDIT_Y));
    m.frame("editor-empty");

    m.with(U_LALT, 0x15); // Alt+R
    const unsigned last = m.find("Last error", 3); // (the pull-down drawn whole)
    CHECK(m.row(last).find("[F8]") != std::string::npos);
    CHECK(m.row(last - 1).find("RUN") != std::string::npos && m.row(last - 1).find("[F5]") != std::string::npos);
    m.frame("run-menu");
    m.key(U_ESC);

    m.command_clear();
    m.with(U_LALT, U_X);
    CHECK(main_screen::shell_prompt(m, 10000));
    CHECK(!m.said("basic: done"));
    bool quiet = true;
    for (const std::string &r : m.rows())
        quiet = quiet && r.find("BASIC:") == std::string::npos;
    if (!quiet)
        m.dump();
    CHECK(quiet);
}

// 2. A program typed and F5: the IDE gives up the screen, OOBASIC's own screen shows the program's output and, below
// it, "Press any key to return to the IDE", until a key; then the IDE is back with the text as it was, the status
// bar saying "Ended", and the cursor where it was. Its COM1 line says how the run ended (exit code 0, the block's
// end 0). Then a second run, to show the IDE comes back more than once. The IDE's own share of the round trip (the
// screen given up, and taken back and repainted) is said, by tm_ms, not checked.
TEST(f5_runs_the_program_and_the_ide_comes_back_with_its_text)
{
    Ide m;
    m.start();
    m.program({"10 PRINT \"HELLO\"+\"IDE\"", "20 FOR I=1 TO 3: PRINT I*I;: NEXT", "30 PRINT", "40 END"});
    CHECK(m.row_has(EDIT_Y + 3, "40 END"));
    const auto before = m.cursor();
    m.frame("editor-program");

    const int press = m.run_to_key();
    const auto r = m.rows();
    int hello = -1, squares = -1;
    for (int y = 0; y < press; ++y)
    {
        if (r[static_cast<unsigned>(y)].find("HELLOIDE") != std::string::npos)
            hello = y;
        if (r[static_cast<unsigned>(y)].find(" 1  4  9") != std::string::npos)
            squares = y;
    }
    CHECK(hello >= 0);
    CHECK(squares > hello);
    if (squares <= hello)
        m.dump();
    m.frame("oobasic-output");
    // The output stays until a key: OOBASIC and the IDE wait on it, nothing else to come.
    m.idle();
    CHECK(m.find("PRESS ANY KEY TO RETURN TO THE IDE") == static_cast<unsigned>(press));

    const std::string res = m.back();
    CHECK(res.find("basic: ran code 0 how 0 end 0 ") != std::string::npos);
    if (res.find("end 0 ") == std::string::npos)
        std::printf("  %s\n", res.c_str());
    CHECK(m.status_has("Ended"));
    CHECK(m.row_has(EDIT_Y, "10 PRINT \"HELLO\"+\"IDE\""));
    CHECK(m.row_has(EDIT_Y + 3, "40 END"));
    CHECK(m.cursor_at(before.first, before.second));
    m.frame("editor-back");

    // Again: the IDE runs it a second time and comes back.
    m.run_to_key();
    CHECK(m.back().find("end 0 ") != std::string::npos);
    CHECK(m.row_has(EDIT_Y + 1, "20 FOR I=1 TO 3"));
}

// 3. A run-time error lands on its line: "20 A = "X"" is a type mismatch, the status bar says "Type mismatch in 20",
// and the cursor is at the start of line 20's statement. A multi-statement line: the error in its third statement,
// after a string holding a ":" and an ELSE (whose branch runs to the line's end), and the cursor at that statement. F8 after the cursor has moved: the
// message again, and the cursor back. Guards the block read and the statement counted as OOBASIC counts it.
TEST(a_runtime_error_lands_on_its_line_and_statement)
{
    Ide m;
    m.start();
    m.program({"10 PRINT 1", "20 A = \"X\"", "30 END"});
    m.run_to_key();
    m.find("Type mismatch in 20");
    const std::string res = m.back();
    CHECK(res.find("end 1 err 13 line 20 stmt 1") != std::string::npos);
    if (res.find("line 20") == std::string::npos)
        std::printf("  %s\n", res.c_str());
    CHECK(m.status_has("Type mismatch in 20"));
    unsigned y = line_row(m, "20 A");
    CHECK(m.cursor_at(m.col(y, "A ="), y));
    m.frame("error-landed");

    // A multi-statement line: line 20 replaced (Ctrl+Home, Down, End, the line deleted back to its start).
    m.with(U_LCTRL, 0x4A); // Ctrl+Home
    m.key(U_DOWN);
    m.key(U_END);
    for (int i = 0; i < 10; ++i)
        m.key(U_BS);
    m.type("20 B$=\"P:Q\": IF 0 THEN C=1 ELSE C=2: D = -B$");
    CHECK(m.row_has(EDIT_Y + 1, "20 B$=\"P:Q\": IF 0 THEN C=1 ELSE C=2: D = -B$"));
    m.run_to_key();
    const std::string res2 = m.back();
    CHECK(res2.find("end 1 err 13 line 20 stmt 4") != std::string::npos);
    if (res2.find("stmt 4") == std::string::npos)
        std::printf("  %s\n", res2.c_str());
    CHECK(m.status_has("Type mismatch in 20"));
    y = line_row(m, "20 B$");
    CHECK(m.cursor_at(m.col(y, "D = -B$"), y));
    m.frame("error-statement");

    // F8: moved away first, then back to the statement.
    m.with(U_LCTRL, 0x4A);
    CHECK(m.cursor_at(EDIT_X, EDIT_Y));
    m.key(U_F8);
    CHECK(m.status_has("Type mismatch in 20"));
    CHECK(m.cursor_at(m.col(y, "D = -B$"), y));
}

// 4. A syntax error lands on its line too: OOBASIC would open the line for editing, and with the hook it ends the run
// there instead.
TEST(a_syntax_error_lands_on_its_line)
{
    Ide m;
    m.start();
    m.program({"10 PRINT \"A\"", "20 PRINT \"B\"", "30 X = = 1", "40 PRINT \"NOT HERE\""});
    m.run_to_key();
    const std::string res = m.back();
    CHECK(res.find("end 1 err 2 line 30 stmt 1") != std::string::npos);
    if (res.find("line 30") == std::string::npos)
        std::printf("  %s\n", res.c_str());
    CHECK(m.status_has("Syntax error in 30"));
    const unsigned y = line_row(m, "30 X");
    CHECK(m.cursor_at(m.col(y, "X = ="), y));
}

// 5. ^C stops a loop and lands on its line ("Break in 20"), STOP likewise on its own; Pause ends OOBASIC with no
// block, and the IDE says "Stopped by Break" with the cursor left where it was and the text intact.
TEST(ctrl_c_and_stop_land_on_their_line_and_pause_stops_by_break)
{
    Ide m;
    m.start();
    m.program({"10 PRINT \"LOOP\"", "20 GOTO 20"});
    m.command_clear();
    m.tap(U_F5); // (the loop runs on)
    REQUIRE(m.until("basic: run\r\n", 10000));
    m.find("LOOP", 0, 30000); // (the program running: ^C at once)
    m.tap(U_C, U_LCTRL);
    m.find("Break in 20", 0, 5000);
    m.find("PRESS ANY KEY TO RETURN TO THE IDE", 0, 5000);
    const std::string res = m.back();
    CHECK(res.find("end 2 err 0 line 20 stmt 1") != std::string::npos);
    if (res.find("line 20") == std::string::npos)
        std::printf("  %s\n", res.c_str());
    CHECK(m.status_has("Break in 20"));
    unsigned y = line_row(m, "20 GOTO");
    CHECK(m.cursor_at(m.col(y, "GOTO"), y));

    // STOP, the line's second statement: line 20 typed again.
    m.key(U_END);
    for (int i = 0; i < 10; ++i)
        m.key(U_BS);
    m.type("20 PRINT 2: STOP");
    CHECK(m.row_has(EDIT_Y + 1, "20 PRINT 2: STOP"));
    m.run_to_key();
    const std::string st = m.back();
    CHECK(st.find("end 3 err 0 line 20 stmt 2") != std::string::npos);
    if (st.find("end 3") == std::string::npos)
        std::printf("  %s\n", st.c_str());
    CHECK(m.status_has("Break in 20"));
    y = line_row(m, "20 PRINT 2");
    CHECK(m.cursor_at(m.col(y, "STOP"), y));

    // Pause: OOBASIC ended outright.
    m.key(U_END);
    for (int i = 0; i < 4; ++i)
        m.key(U_BS);
    m.type("GOTO 20");
    CHECK(m.row_has(EDIT_Y + 1, "20 PRINT 2: GOTO 20"));
    const auto before = m.cursor();
    m.command_clear();
    m.tap(U_F5); // (the loop runs on)
    REQUIRE(m.until("basic: run\r\n", 10000));
    m.find("LOOP", 0, 30000); // (the program running: Pause at once)
    m.tap(U_PAUSE);
    const std::string pr = m.result();
    CHECK(pr.find("how 1 end none") != std::string::npos);
    if (pr.find("end none") == std::string::npos)
        std::printf("  %s\n", pr.c_str());
    CHECK(m.row_has(0, BASIC_TITLE, 10000));
    CHECK(m.status_has("Stopped by Break"));
    CHECK(m.row_has(EDIT_Y + 1, "20 PRINT 2: GOTO 20"));
    CHECK(m.cursor_at(before.first, before.second));
}

// 6. The line checks on Run: a line with no number refuses the run ("Line number missing") and the cursor goes to
// it; one number twice refuses ("Line 10 appears twice") and lands on the second. Nothing is run (no "basic: run").
TEST(run_refuses_a_line_without_a_number_or_a_number_twice)
{
    Ide m;
    m.start();
    m.program({"10 PRINT 1", "PRINT 2", "30 END"});
    m.command_clear();
    m.key(U_F5);
    CHECK(m.status_has("Line number missing"));
    CHECK(m.cursor_at(EDIT_X, line_row(m, "PRINT 2")));
    m.idle(); // (all F5 does done, nothing to come)
    m.out += m.rig.take_output();
    CHECK(!m.said("basic: run"));

    // The line numbered 10 too, then F5 again.
    m.key(0x4A); // Home
    m.type("10 ");
    CHECK(m.row_has(EDIT_Y + 1, "10 PRINT 2"));
    m.with(U_LCTRL, 0x4A);
    m.key(U_F5);
    CHECK(m.status_has("Line 10 appears twice"));
    CHECK(m.cursor_at(EDIT_X, EDIT_Y + 1));
    m.idle(); // (all F5 does done, nothing to come)
    m.out += m.rig.take_output();
    CHECK(!m.said("basic: run"));
}

// 7. Save, asked whether to tidy, Yes: sorts and saves. Lines typed out of order, with a blank line and a line that is
// only a number; Save asks whether to tidy, naming both; Yes, then Save as on the second volume (GW:, mounted first) as
// SORTED (".BAS" added): the text shown in number order without the blank and the bare number, the title the file's
// name. New, then Open: the text back. Then BASIC ends, and the file's bytes, read from the card's GWV.IMG by oofs, are
// the lines in order, each ended by CR LF.
TEST(save_tidied_on_yes_sorts_the_lines_and_the_file_reads_back)
{
    Ide m;
    command(m, "MOUNT GW: GWV.IMG");
    REQUIRE(prompt(m, 10000));
    m.start();
    m.program({"30 PRINT \"C\"", "10 PRINT \"A\"", "", "25", "20 PRINT \"B\""});
    m.with(U_LCTRL, U_S);
    const unsigned q = m.find("This program has blank lines and lines out of order.", 0, 5000);
    CHECK(m.row_has(q + 1, "OOBASIC runs it sorted, without them."));
    m.answer_tidy(U_Y); // then, untitled: Save as
    m.find("Save as", 0, 5000);
    m.name("GW:/SORTED");
    REQUIRE(m.until("basic: saved GW:/SORTED.BAS (", 10000));
    CHECK(m.row_has(EDIT_Y, "10 PRINT \"A\""));
    CHECK(m.row_has(EDIT_Y + 1, "20 PRINT \"B\""));
    CHECK(m.row_has(EDIT_Y + 2, "30 PRINT \"C\""));
    CHECK(m.row(EDIT_Y + 3).substr(EDIT_X, 70).find_first_not_of(' ') == std::string::npos);
    CHECK(m.row_has(2, "SORTED.BAS"));

    m.with(U_LCTRL, U_F4); // (saved: closed, nothing asked; the last window, so an untitled one in its place)
    CHECK(m.row_has(2, "Untitled"));
    CHECK(m.row(EDIT_Y).substr(EDIT_X, 70).find_first_not_of(' ') == std::string::npos);
    m.with(U_LCTRL, U_O);
    m.find("Open", 0, 5000);
    m.name("GW:/SORTED.BAS");
    REQUIRE(m.until("basic: opened GW:/SORTED.BAS (42 bytes)", 10000));
    CHECK(m.row_has(EDIT_Y, "10 PRINT \"A\""));
    CHECK(m.row_has(EDIT_Y + 2, "30 PRINT \"C\""));

    m.command_clear();
    m.with(U_LALT, U_X);
    REQUIRE(main_screen::shell_prompt(m, 10000));
    const std::vector<uint8_t> got = m.volume_file("GWV.IMG", "SORTED.BAS");
    const std::string want = "10 PRINT \"A\"\r\n20 PRINT \"B\"\r\n30 PRINT \"C\"\r\n";
    CHECK(std::string(got.begin(), got.end()) == want);
    if (std::string(got.begin(), got.end()) != want)
        std::printf("  the file: \"%s\"\n", std::string(got.begin(), got.end()).c_str());
}

// 8. Check lines (F7): Save's and Run's checks alone. A line with no number: F7 says so and lands on it, and nothing
// is sorted, saved or run. Numbered, F7 again: "No faults in 5 lines", and the lines still in the order typed.
// Guards F7 sharing the checks without their sorting.
TEST(check_lines_lands_on_a_fault_and_changes_nothing)
{
    Ide m;
    m.start();
    m.program({"20 PRINT 2", "10 PRINT 1", "30 GOTO 10", "PRINT 4", "50 END"});
    m.command_clear();
    m.key(U_F7);
    CHECK(m.status_has("Line number missing"));
    const unsigned y = line_row(m, "PRINT 4");
    CHECK(y == EDIT_Y + 3);
    CHECK(m.cursor_at(EDIT_X, y));
    CHECK(m.row_has(EDIT_Y, "20 PRINT 2"));
    m.frame("check-fault");

    m.type("40 ");
    CHECK(m.row_has(EDIT_Y + 3, "40 PRINT 4"));
    m.key(U_F7);
    CHECK(m.status_has("No faults in 5 lines"));
    CHECK(m.row_has(EDIT_Y, "20 PRINT 2"));
    CHECK(m.row_has(EDIT_Y + 1, "10 PRINT 1"));
    m.idle(); // (all F7 does done, nothing to come)
    m.out += m.rig.take_output();
    CHECK(!m.said("basic: run"));
    CHECK(!m.said("basic: saved"));
}

namespace
{
    // Renumber's programs: every kind of reference OOBASIC takes a line number after (GOTO, GOSUB, THEN, ELSE, ON ...
    // GOTO and GOSUB lists, RESTORE, RESUME, ERL comparisons, RUN, RETURN, LIST, DELETE, LLIST and EDIT ranges),
    // with ON ERROR GOTO 0, words inside names (FNGOTO, GOTO20), GO SUB with two blanks and GO TO before a digit (no
    // words: OOBASIC reads them as names, as the source does), references in strings, REM, ' and DATA, and
    // references to lines that aren't there (999; RESUME 0; the 5 of 20.5; 65529). Written as OOBASIC lists them, so
    // the IDE's text and OOBASIC's SAVE ,A can be compared byte for byte.
    const std::vector<std::string> R1 = {
        "10 REM A program with every kind of reference",
        "20 ON ERROR GOTO 900",
        "30 GOSUB 500: GOTO 60",
        "40 PRINT \"GOTO 40 and GOSUB 500\": REM GOTO 10",
        "50 DATA 10, 20, \"30:GOTO 40\": GOTO 70",
        "60 IF X THEN 70 ELSE 80",
        "70 ON X GOTO 10,20,30: ON X GOSUB 500,510",
        "80 IF ERL = 30 THEN RESUME 60 ELSE RESUME 70",
        "90 RESTORE 50: RUN 10",
        "100 LIST 10-50: DELETE 60-: LLIST -40: EDIT 20",
        "110 IF X THEN PRINT 1 ELSE 60",
        "120 GOTO 999 ' GOTO 999",
        "130 IF ERL<>40 OR ERL=50 THEN 10",
        "140 RETURN 30",
        "150 X=FNGOTO 20",
        "160 GOTO 20.5",
        "500 PRINT \"SUB\": RETURN",
        "510 ON ERROR GOTO 0: RESUME NEXT",
        "900 RESUME 0"};
    const std::vector<std::string> R2 = {
        "5 X=1",
        "15 GOTO 25:GOSUB 35",
        "25 IF X=1 THEN 35:REM THEN 5",
        "35 PRINT X:GOTO 45",
        "45 IF X THEN 15 ELSE IF Y THEN 25 ELSE 35",
        "55 GOTO20: X$=\"ELSE 15\"",
        "65 DATA 5, 15: RESTORE 55",
        "75 GOTO 65529",
        "85 GO  SUB 35: GO TO45"};
    // GO SUB and GO TO written with blanks, as OOBASIC reads them: references after GO SUB50, GO  TO45 and the like,
    // and none after GO TO45 or GO  SUB 30. OOBASIC lists them as GOSUB and GOTO, so this one is compared after
    // OOBASIC has read the IDE's file in and saved it with ,A.
    const std::vector<std::string> R4 = {
        "5 GO SUB50",
        "6 GO  TO45",
        "7 GO SUB 50: GO  TO 45: GO   TO30",
        "8 GO TO 45: GO TO45",
        "9 GO SUBX: GO  SUB 30",
        "20 GO XUB 50: go sub20",
        "30 ON ERROR GO  TO0",
        "45 ON X GO SUB 5,6: ON X GO  TO7,8",
        "50 RETURN"};
    const std::vector<std::string> R3 = {
        "100 FOR I=1 TO 10", "110 GOSUB 1000", "120 NEXT I", "130 END",
        "1000 PRINT I;", "1010 IF I MOD 2 THEN 1030", "1020 PRINT \"EVEN\";", "1030 RETURN"};

    /// A file's text on GWV.IMG, a ^Z at its end dropped.
    std::string text_of(Ide &m, const std::string &path)
    {
        const std::vector<uint8_t> b = m.volume_file("GWV.IMG", path);
        std::string t(b.begin(), b.end());
        while (!t.empty() && t.back() == '\x1a')
            t.pop_back();
        return t;
    }

    /// The numbers in OOBASIC's "Undefined line number R in L" rows: the R of each.
    std::vector<std::string> undefined_refs(const std::vector<std::string> &said)
    {
        std::vector<std::string> r;
        const std::string u = "UNDEFINED LINE NUMBER ";
        for (const std::string &row : said)
            if (row.compare(0, u.size(), u) == 0)
                r.push_back(row.substr(u.size(), row.find(' ', u.size()) - u.size()));
        return r;
    }
    std::vector<std::string> refs_of(const std::vector<std::string> &ide)
    {
        std::vector<std::string> r;
        for (const std::string &s : ide)
            r.push_back(s.substr(0, s.find(' ')));
        return r;
    }
} // namespace

// 9. Renumber gives the program OOBASIC's own RENUM gives. Three programs typed in the IDE and saved on GW:, each
// renumbered by Renumber... and saved again: R1 with the dialog's first values (RENUM's 10, all, 10) and with
// 1000, all, 5; R3 with 500, from 1000, 20 (the lines before 1000 kept); R2 with 25, from 25, 1. Then OOBASIC,
// at its own prompt, LOADs each first file, RENUMs it the same way and SAVEs it with ,A: each pair of files the
// same, byte for byte, read from the card by oofs, and the references to missing lines the same, in the same order
// (OOBASIC names the line by its number before, the IDE by its number after). In the IDE, too: strings, REM and
// DATA as they were, the status bar naming the first missing line, the cursor on it. Guards RENUM's rules: which
// numbers are references, and the new numbers. R4, GO SUB and GO TO with blanks, renumbered by Renumber... with
// 100, all, 10, and by RENUM 100,,10: the IDE's file and OOBASIC's, each read in and saved with ,A by OOBASIC, the
// same.
TEST(renumber_gives_what_oobasics_renum_gives)
{
    Ide m;
    command(m, "MOUNT GW: GWV.IMG");
    REQUIRE(prompt(m, 10000));
    m.start();

    m.program(R1);
    m.with(U_LCTRL, U_S);
    m.find("Save as", 0, 5000);
    m.name("GW:/R1");
    REQUIRE(m.until("basic: saved GW:/R1.BAS (", 10000));
    const auto i1 = m.renumber("10", "0", "10", "renumber-dialog");
    CHECK(m.status_has("Undefined line number 999 in 120, 2 more"));
    unsigned y = line_row(m, "120 GOTO 999");
    CHECK(m.cursor_at(EDIT_X, y));
    CHECK(m.row_has(EDIT_Y + 16, "170 PRINT \"SUB\": RETURN"));
    CHECK(m.row_has(EDIT_Y + 2, "30 GOSUB 170: GOTO 60"));
    m.frame("renumbered");
    m.save_as("GW:/R1I");
    m.open_path("GW:/R1.BAS");
    const auto i1p = m.renumber("1000", "", "5");
    CHECK(m.status_has("Undefined line number 999 in 1055, 2 more"));
    CHECK(m.row_has(EDIT_Y + 3, "1015 PRINT \"GOTO 40 and GOSUB 500\": REM GOTO 10"));
    CHECK(m.row_has(EDIT_Y + 4, "1020 DATA 10, 20, \"30:GOTO 40\": GOTO 1030"));
    CHECK(m.row_has(EDIT_Y + 11, "1055 GOTO 999 ' GOTO 999"));
    CHECK(m.row_has(EDIT_Y + 17, "1085 ON ERROR GOTO 0: RESUME NEXT"));
    m.save_as("GW:/R1P");

    m.with(U_LCTRL, U_N);
    m.program(R3);
    m.save_as("GW:/R3");
    const auto i3 = m.renumber("500", "1000", "20");
    CHECK(m.status_has("Renumbered"));
    CHECK(m.row_has(EDIT_Y + 1, "110 GOSUB 500"));
    CHECK(m.row_has(EDIT_Y + 5, "520 IF I MOD 2 THEN 560"));
    m.save_as("GW:/R3I");

    m.with(U_LCTRL, U_N);
    m.program(R2);
    m.save_as("GW:/R2");
    const auto i2 = m.renumber("25", "25", "1");
    CHECK(m.row_has(EDIT_Y + 5, "28 GOTO20: X$=\"ELSE 15\""));
    m.save_as("GW:/R2I");

    m.with(U_LCTRL, U_N);
    m.program(R4);
    m.save_as("GW:/R4");
    const auto i4 = m.renumber("100", "", "10");
    m.save_as("GW:/R4I");
    CHECK(i4.empty());
    CHECK(i3.empty());
    CHECK(refs_of(i1) == std::vector<std::string>({"999", "5", "0"}));
    CHECK(refs_of(i2) == std::vector<std::string>({"65529"}));

    m.command_clear();
    m.with(U_LALT, U_X);
    REQUIRE(main_screen::shell_prompt(m, 10000));

    // OOBASIC's own RENUM, on the same files, each after a CLS (so nothing scrolls, and nothing is left of the last).
    main_screen::shell_command(m, "OOBASIC");
    m.find("Ok", 0, 60000);
    m.calm(); // (OOBASIC asleep on its first key: what is typed next is its)
    const auto cleared = [&] { // the first row with anything on it OOBASIC's Ok, the next empty
        const auto r = m.rows();
        unsigned y = 0;
        while (y + 1 < ROWS && r[y].find_first_not_of(' ') == std::string::npos)
            ++y;
        return is_ok(r[y]) && r[y + 1].find_first_not_of(' ') == std::string::npos;
    };
    struct Case
    {
        const char *file, *renum, *ours, *theirs;
        const std::vector<std::string> *ide;
    };
    const Case cases[] = {{"R1", "RENUM", "R1I.BAS", "R1O.BAS", &i1},
                          {"R1", "RENUM 1000,,5", "R1P.BAS", "R1PO.BAS", &i1p},
                          {"R3", "RENUM 500,1000,20", "R3I.BAS", "R3O.BAS", &i3},
                          {"R2", "RENUM 25,25,1", "R2I.BAS", "R2O.BAS", &i2}};
    std::vector<std::vector<std::string>> said;
    for (const Case &c : cases)
    {
        m.type("CLS\r");
        const bool cls = m.wait(cleared);
        if (!cls)
            m.dump();
        REQUIRE(cls);
        m.basic(std::string("LOAD \"GW:/") + c.file + ".BAS\"");
        said.push_back(m.basic(c.renum));
        m.basic(std::string("SAVE \"GW:/") + c.theirs + "\",A");
    }
    // R4: OOBASIC's RENUM of R4.BAS, and the IDE's R4I.BAS read in by OOBASIC, each saved with ,A.
    m.type("CLS\r");
    REQUIRE(m.wait(cleared));
    m.basic("LOAD \"GW:/R4.BAS\"");
    const auto said4 = m.basic("RENUM 100,,10");
    m.basic("SAVE \"GW:/R4O.BAS\",A");
    m.basic("LOAD \"GW:/R4I.BAS\"");
    m.basic("SAVE \"GW:/R4IO.BAS\",A");
    m.type("SYSTEM\r");
    REQUIRE(main_screen::shell_prompt(m, 10000));
    {
        const std::string ours = text_of(m, "R4IO.BAS"), theirs = text_of(m, "R4O.BAS");
        std::printf("  R4, RENUM 100,,10: the IDE's %zu bytes, OOBASIC's %zu\n", ours.size(), theirs.size());
        CHECK(!ours.empty());
        CHECK(ours == theirs);
        if (ours != theirs)
            std::printf("  the IDE's:\n%s\n  OOBASIC's:\n%s\n", ours.c_str(), theirs.c_str());
        CHECK(theirs.find("100 GOSUB 180\r\n110 GOTO 170\r\n") != std::string::npos);
        CHECK(undefined_refs(said4).empty());
    }

    for (size_t i = 0; i < 4; ++i)
    {
        const Case &c = cases[i];
        const std::string ours = text_of(m, c.ours), theirs = text_of(m, c.theirs);
        std::printf("  %s: the IDE's %zu bytes, OOBASIC's %zu; missing lines %zu\n", c.renum, ours.size(),
                    theirs.size(), c.ide->size());
        CHECK(!ours.empty());
        CHECK(ours == theirs);
        if (ours != theirs)
            std::printf("  the IDE's:\n%s\n  OOBASIC's:\n%s\n", ours.c_str(), theirs.c_str());
        CHECK(undefined_refs(said[i]) == refs_of(*c.ide));
        for (const std::string &row : said[i])
            std::printf("  OOBASIC: %s\n", row.substr(0, row.find_last_not_of(' ') + 1).c_str());
    }
}

// 10. Auto numbers: on from the Run menu (the menu's line tools there: Check lines with F7, Renumber..., Auto
// numbers; its status said), Enter at the end of line 10 starts the next with "20 "; back at the end of line 10,
// Enter gives 15, half way to 20; at the end of 19 there is no number between, and the new line is empty. After a
// Renumber with step 100 the step is 100. Off again, Enter numbers nothing. Guards the step, the gap and the toggle.
TEST(auto_numbers_start_the_next_line)
{
    Ide m;
    m.start();
    m.with(U_LALT, U_R);
    const unsigned item = m.find("Auto numbers", 3); // (the pull-down drawn whole)
    CHECK(m.row(item - 1).find("RENUMBER...") != std::string::npos);
    CHECK(m.row(item - 3).find("CHECK LINES") != std::string::npos);
    CHECK(m.row(item - 3).find("[F7]") != std::string::npos);
    m.frame("run-menu-lines");
    m.key(U_A);
    CHECK(m.status_has("Auto numbers on"));
    m.type("10 PRINT 1\r");
    CHECK(m.row_has(EDIT_Y + 1, "20 "));
    CHECK(m.cursor_at(EDIT_X + 3, EDIT_Y + 1));
    m.type("PRINT 2");
    CHECK(m.row_has(EDIT_Y + 1, "20 PRINT 2"));
    m.frame("auto-numbers");

    m.key(U_UP);
    m.key(U_END);
    m.type("\r");
    CHECK(m.row_has(EDIT_Y + 1, "15 "));
    m.type("PRINT 1.5");
    CHECK(m.row_has(EDIT_Y + 2, "20 PRINT 2"));
    for (int i = 0; i < 12; ++i)
        m.key(U_BS);
    m.type("19 X=1");
    CHECK(m.row_has(EDIT_Y + 1, "19 X=1"));
    m.type("\r");
    CHECK(m.row_blank(EDIT_Y + 2));
    CHECK(m.cursor_at(EDIT_X, EDIT_Y + 2));
    m.key(U_BS);
    CHECK(m.row_has(EDIT_Y + 2, "20 PRINT 2"));

    m.renumber("100", "0", "100");
    CHECK(m.row_has(EDIT_Y + 2, "300 PRINT 2"));
    m.with(U_LCTRL, 0x4D); // Ctrl+End
    m.type("\r");
    CHECK(m.row_has(EDIT_Y + 3, "400 "));
    m.type("END");

    m.with(U_LALT, U_R);
    m.key(U_A);
    CHECK(m.status_has("Auto numbers off"));
    m.type("\r");
    CHECK(m.row_blank(EDIT_Y + 4));
}

// 11. Find, Replace and Go to line: Ctrl+F finds GOSUB on line 10 and F3 the next on line 20, the cursor on each;
// Replace changes "X" to "Y" on line 100 when asked; Ctrl+G 110 puts the cursor at line 110's start, and 50, which
// isn't there, says so. Guards D-Flat's search on the IDE's menus and keys, and the BASIC line search.
TEST(find_replace_and_go_to_line)
{
    Ide m;
    m.start();
    m.program({"10 GOSUB 100", "20 GOSUB 100", "30 END", "100 PRINT \"X\"", "110 RETURN"});
    m.with(U_LCTRL, 0x4A); // Ctrl+Home
    m.with(U_LCTRL, U_F);
    m.find("Search for", 0, 5000);
    m.type("GOSUB");
    m.frame("find");
    m.type("\r");
    CHECK(m.cursor_at(m.col(EDIT_Y, "GOSUB"), EDIT_Y));
    m.key(U_F3);
    CHECK(m.cursor_at(m.col(EDIT_Y + 1, "GOSUB"), EDIT_Y + 1));
    CHECK(m.status_has("Line 20"));

    m.with(U_LALT, U_S);
    m.key(U_R);
    m.find("Replace with", 0, 5000);
    m.field("\"X\"");
    m.key(U_TAB);
    m.field("\"Y\"");
    m.type("\r");
    m.find("Replace the text", 0, 5000);
    m.type("\r"); // Yes
    CHECK(m.row_has(EDIT_Y + 3, "100 PRINT \"Y\""));

    m.with(U_LCTRL, U_G);
    m.find("BASIC line number", 0, 5000);
    m.frame("go-to-line");
    m.type("110\r");
    CHECK(m.cursor_at(EDIT_X, EDIT_Y + 4));
    CHECK(m.status_has("Line 110"));
    m.with(U_LCTRL, U_G);
    m.find("BASIC line number", 0, 5000);
    m.type("50\r");
    CHECK(m.status_has("Line 50 isn't in the program"));
    CHECK(m.cursor_at(EDIT_X, EDIT_Y + 4));
}

// 12. Cut, copy and paste: line 10 marked whole (Shift+Down) and cut with Ctrl+X, pasted before line 30 with Ctrl+V;
// line 30 marked, copied with Ctrl+C and pasted at the end with Shift+Ins; that copy marked and cut with Shift+Del,
// then Alt+Backspace (Undo) puts it back. The Edit menu names the keys. Guards D-Flat's clipboard on the IDE's keys
// and the Edit menu's.
TEST(cut_copy_and_paste)
{
    Ide m;
    m.start();
    m.program({"10 PRINT \"A\"", "20 PRINT \"B\"", "30 END", ""});
    m.with(U_LCTRL, 0x4A); // Ctrl+Home
    m.with(U_LSHIFT, U_DOWN);
    m.with(U_LCTRL, U_X);
    CHECK(m.row_has(EDIT_Y, "20 PRINT \"B\""));
    CHECK(m.row_has(EDIT_Y + 1, "30 END"));
    m.key(U_DOWN);
    m.with(U_LCTRL, U_V);
    CHECK(m.row_has(EDIT_Y + 1, "10 PRINT \"A\""));
    CHECK(m.row_has(EDIT_Y + 2, "30 END"));

    m.key(U_DOWN);
    m.with(U_LSHIFT, U_DOWN);
    m.with(U_LCTRL, U_C);
    m.with(U_LCTRL, 0x4D); // Ctrl+End
    m.with(U_LSHIFT, U_INS);
    CHECK(m.row_has(EDIT_Y + 3, "30 END"));
    CHECK(m.row_has(EDIT_Y + 2, "30 END"));
    m.frame("pasted");

    m.with(U_LALT, U_E);
    m.find("Shift+Del", 0, 5000);
    m.frame("edit-menu");
    m.key(U_ESC);
    m.key(U_HOME);
    m.with(U_LSHIFT, U_DOWN);
    m.with(U_LSHIFT, U_DEL);
    CHECK(m.row_blank(EDIT_Y + 3));
    m.with(U_LALT, U_BS);
    CHECK(m.row_has(EDIT_Y + 3, "30 END"));
}

// 13. The status bar's line and column: "Line -  Col 1" in an empty program; typed to the end of "20 PRINT 2",
// "Line 20  Col 11"; Home, "Col 1"; Up, "Line 10"; End, "Col 11"; a new line with no number, "Line -". Beside a
// message: after F7's "No faults", both. Guards the cursor's place kept on the status bar.
TEST(the_status_bar_shows_the_line_and_column)
{
    Ide m;
    m.start();
    CHECK(m.status_has("Line -  Col 1"));
    m.program({"10 PRINT 1", "20 PRINT 2"});
    CHECK(m.status_has("Line 20  Col 11"));
    m.key(U_HOME);
    CHECK(m.status_has("Line 20  Col 1"));
    m.key(U_UP);
    CHECK(m.status_has("Line 10  Col 1"));
    m.key(U_END);
    CHECK(m.status_has("Line 10  Col 11"));
    m.frame("status-line-col");
    m.with(U_LCTRL, 0x4D); // Ctrl+End
    m.type("\rREM");
    CHECK(m.status_has("Line -  Col 4"));
    m.key(U_BS);
    m.key(U_BS);
    m.key(U_BS);
    m.key(U_BS);
    m.key(U_F7);
    CHECK(m.status_has("No faults in 2 lines"));
    CHECK(m.status_has("Line 20  Col 11"));
}

// 14. F1 on a word opens its page: on PRINT, "PRINT statement"; Escape closes it, the program as it was. On GOTO20,
// which OOBASIC reads as GOTO 20, GOTO's page (the longest start of the word with a page). On a line number and on a
// variable, X, the contents; on "=", the comparisons' page. Guards the word found at the cursor and its page looked up.
TEST(f1_on_a_word_opens_its_page_and_elsewhere_the_contents)
{
    Ide m;
    m.start();
    m.program({"10 PRINT \"HI\"", "20 GOTO20", "30 X = 1"});
    m.with(U_LCTRL, 0x4A); // Ctrl+Home: on the 1 of 10
    m.key(U_F1);
    const unsigned long t = m.now();
    m.find("OOBASIC IDE help: contents");
    m.find("Tab picks a link", 0, 20000);
    std::printf("  F1 to the contents' text: %lu ms of the machine's\n", m.now() - t);
    m.settle();
    m.frame("help-contents");
    m.key(U_ESC);
    CHECK(m.row_has(0, BASIC_TITLE));
    m.key(U_RIGHT);
    m.key(U_RIGHT);
    m.key(U_RIGHT); // on the P of PRINT
    m.key(U_F1);
    const unsigned y = m.find("PRINT statement");
    m.find("Shows numbers and strings", y);
    std::printf("  PRINT's page drawn whole in %lu ms of the machine's\n", m.settle());
    m.frame("help-print");
    m.key(U_ESC);
    CHECK(m.wait([&] { return m.row(y).find("PRINT STATEMENT") == std::string::npos; }, 3000));
    CHECK(m.row_has(EDIT_Y, "10 PRINT \"HI\""));
    CHECK(m.cursor_at(EDIT_X + 3, EDIT_Y));

    m.key(U_DOWN);
    m.key(U_HOME);
    for (int i = 0; i < 5; ++i)
        m.key(U_RIGHT); // in GOTO20
    m.key(U_F1);
    m.find("GOTO statement");
    m.key(U_ESC);
    m.key(U_DOWN);
    m.key(U_HOME);
    m.key(U_RIGHT);
    m.key(U_RIGHT);
    m.key(U_RIGHT); // on X
    m.key(U_F1);
    m.find("OOBASIC IDE help: contents");
    m.key(U_ESC);
    m.key(U_RIGHT);
    m.key(U_RIGHT); // on =
    m.key(U_F1);
    m.find("Comparisons");
    m.key(U_ESC);
    CHECK(m.row_has(EDIT_Y + 2, "30 X = 1"));
}

namespace
{
    /// OOBASIC's own words (IBMRES.ASM's RESLST and RESLSX), each as its page is named.
    std::vector<std::string> oobasic_words()
    {
        std::ifstream f(IBMRES);
        const std::string src{std::istreambuf_iterator<char>(f), std::istreambuf_iterator<char>()};
        const std::regex q(R"(\n\s+QF?\s+"([^"]+)\")");
        std::vector<std::string> w;
        for (std::sregex_iterator i(src.begin(), src.end(), q), e; i != e; ++i)
        {
            std::string n = (*i)[1];
            if (n == "GO TO")
                n = "GOTO";
            if (!n.empty() && n.back() == '(')
                n.pop_back();
            w.push_back(n);
        }
        return w;
    }
} // namespace

// 15. Shift+F1 opens the index; Next goes through its parts, and together they list every word of OOBASIC's own table
// (IBMRES.ASM, read by the test), each a link to its page; Help, Index opens the same. Then two links followed: the
// index's first, to part 1, and part 1's first, to ABS's page; and Alt+B, Back, to part 1 again. Guards the index
// reaching every keyword page, and D-Flat's links and Back in our help file.
TEST(the_index_lists_every_keyword)
{
    Ide m;
    m.start();
    m.with(U_LSHIFT, U_F1);
    m.find("Every page of this help");
    m.settle();
    m.frame("help-index");
    std::set<std::string> listed;
    unsigned parts = 0;
    for (; parts < 12; ++parts)
    {
        m.with(U_LALT, U_N);
        const std::string title = "Index, part " + std::to_string(parts + 1) + " of";
        const bool got = m.wait([&] {
            for (const std::string &r : m.rows())
                if (r.find(upper(title)) != std::string::npos)
                    return true;
            return false;
        }, 3000);
        if (!got)
            break;
        // its text, drawn once it is all read: the part's first line, then the screen still
        REQUIRE(m.wait([&] {
            for (const std::string &r : m.rows())
                if (r.find("STATEMENTS, FUNCTIONS") != std::string::npos ||
                    r.find("THE IDE AND TOPICS:") != std::string::npos || r.find(" ERRORS: ") != std::string::npos)
                    return true;
            return false;
        }, 20000));
        m.settle();
        if (parts == 0)
            m.frame("help-index-1");
        for (const std::string &r : m.rows())
        {
            // the cells: letters, digits, "$" and single blanks (DEF FN), anything else between them (two blanks, the
            // box's border)
            std::string cell;
            const std::string row = r + "  ";
            for (size_t i = 0; i < row.size(); ++i)
            {
                const char c = row[i];
                const bool part = std::isalnum(static_cast<unsigned char>(c)) || c == '$' ||
                                  (c == ' ' && !cell.empty() && row[i + 1] != ' ');
                if (part)
                    cell += c;
                else
                {
                    while (!cell.empty() && cell.back() == ' ')
                        cell.pop_back();
                    if (!cell.empty())
                        listed.insert(cell);
                    cell.clear();
                }
            }
        }
    }
    std::printf("  the index: %u parts\n", parts);
    const auto words = oobasic_words();
    CHECK(words.size() > 150);
    for (const std::string &w : words)
        if (!listed.count(w))
        {
            std::printf("  %s isn't in the index\n", w.c_str());
            CHECK(listed.count(w));
        }
    m.key(U_ESC);

    // Help, Index; Tab to its first link, part 1, and Enter; Tab to that part's first link, ABS, and Enter.
    m.with(U_LALT, U_H);
    m.find("Word at the cursor", 2);
    m.key(U_I);
    m.find("Every page of this help");
    m.settle();
    m.key(U_TAB);
    m.type("\r");
    m.find("Index, part 1 of");
    m.settle();
    m.key(U_TAB);
    m.type("\r");
    m.find("ABS function");
    m.settle();
    m.frame("help-followed");
    const std::vector<std::string> page = m.rows();
    CHECK(std::none_of(page.begin(), page.end(), [](const std::string &r) {
        return r.find(upper("Index, part 1 of")) != std::string::npos;
    }));
    m.with(U_LALT, U_B);
    m.find("Index, part 1 of");
    m.key(U_ESC);
    CHECK(m.row_has(0, BASIC_TITLE));
}

// 17. The Help menu: its items, F1 beside the first; Keys, Errors, Using help, The IDE, All help and About. Keys lists the keys,
// Errors the errors from 1, Using help says how to use help, The IDE is the page about the IDE, About names the IDE's
// version, its copyright, the trademarks and the credits (OOBASIC's, D-Flat's). Guards each item's page or box.
TEST(the_help_menu)
{
    Ide m;
    m.start();
    m.with(U_LALT, U_H);
    const unsigned first = m.find("Word at the cursor", 2);
    CHECK(m.row(first).find("[F1]") != std::string::npos);
    CHECK(m.row_has(first + 1, "Contents"));
    CHECK(m.row_has(first + 2, "Index"));
    CHECK(m.row_has(first + 3, "Keys"));
    CHECK(m.row_has(first + 4, "Errors"));
    CHECK(m.row_has(first + 5, "Using help"));
    CHECK(m.row_has(first + 6, "The IDE"));
    CHECK(m.row_has(first + 7, "All help..."));
    CHECK(m.row_has(first + 9, "About..."));
    m.frame("help-menu");
    m.key(U_K);
    m.find("Ctrl+N new, Ctrl+O open");
    m.key(U_ESC);
    m.with(U_LALT, U_H);
    m.find("Word at the cursor", 2);
    m.key(U_E);
    m.find("OOBASIC's errors, 1 to 30");
    m.find("Syntax error");
    m.key(U_ESC);
    m.with(U_LALT, U_H);
    m.find("Word at the cursor", 2);
    m.key(U_U);
    m.find("Help opens in a window of its own over the program.");
    m.key(U_ESC);
    m.with(U_LALT, U_H);
    m.find("Word at the cursor", 2);
    m.key(0x07); // D: The IDE
    m.find("is where a program in");
    m.key(U_ESC);
    m.with(U_LALT, U_H);
    m.find("Word at the cursor", 2);
    m.key(U_A);
    m.find(BASIC_TITLE + " for OODOS");
    m.find("Copyright (c) 2024-2026 Jefferson J. Hunt.");
    m.find("Released under the MIT License.");
    m.find("OOBASIC, OODOS and OO-2 are trademarks of");
    m.find("One Off Endeavors, LLC.");
    m.find("GW-BASIC");
    m.find("Dr. Dobb's Journal");
    m.frame("help-about");
    m.type("\r");
    CHECK(m.row_has(0, BASIC_TITLE));
    CHECK(m.cursor_at(EDIT_X, EDIT_Y));
}

// 17a. (oobasic#1) Help, All help...: HELP runs at its index of every book on the card, Basic's among them; Esc, and
// the IDE is back, its program as it was and taking keys. Guards HELP not run, or the IDE not back.
TEST(all_help_runs_help_at_its_index_and_comes_back)
{
    constexpr uint8_t U_L = 0x0F;
    Ide m;
    m.start();
    m.program({"10 PRINT \"HI\""});
    m.with(U_LALT, U_H);
    m.find("Word at the cursor", 2);
    const unsigned long t = m.now();
    m.key(U_L);
    m.find("OODOS  the system", 0, 15000);
    m.find("BASIC  the IDE");
    std::printf("  All help... to HELP's index: %lu ms of the machine's\n", m.now() - t);
    m.key(U_ESC);
    CHECK(m.row_has(0, BASIC_TITLE, 15000));
    CHECK(m.row_has(EDIT_Y, "10 PRINT \"HI\""));
    m.with(U_LCTRL, U_END);
    m.type("\r20 END");
    CHECK(m.row_has(EDIT_Y + 1, "20 END"));
}

// 18. After F5's return the pointer and the cursor show at once, where they were, with nothing moved: D-Flat's port
// draws them on its new display by itself (oodos 1581ed3), so the IDE no longer hides and shows them. Guards the IDE
// coming back with both on the screen. (OODOS 2.12) Both are the terminal's sprites; the cursor blinks again, so it is
// looked for within one blink, not the 200 ms the port's cursor took before: by the time Basic's title is back it may
// be in its off half.
TEST(the_cursor_and_pointer_show_after_a_run)
{
    Ide m;
    m.start();
    m.program({"10 PRINT 1"});
    const int px = 40 * 8 + 4, py = 15 * 16 + 8;
    m.mouse_to(px, py);
    REQUIRE(m.wait([&] { const auto p = m.sprite(0); return p.x == px && p.y == py && p.depth == 3; }, 2000));
    const Ide::Sprite c0 = m.sprite(1);
    m.run_to_key();
    m.back();
    const unsigned long t = m.now();
    const bool both = m.wait([&] {
        const Ide::Sprite p = m.sprite(0), c = m.sprite(1);
        return p.x == px && p.y == py && p.depth == 3 && c.x == c0.x && c.y == c0.y && c.depth == 3;
    }, 600); // (2.12: the cursor blinks, 270 ms on and 270 off, and may be in its off half here: within one blink)
    const Ide::Sprite p = m.sprite(0), c = m.sprite(1);
    if (!both)
        std::printf("  after %lu ms the pointer is at (%u, %u) depth %u, the cursor at (%u, %u) depth %u\n",
                    m.now() - t, p.x, p.y, p.depth, c.x, c.y, c.depth);
    CHECK(both);
}

// 19. Undo and Redo of typing, a word at a time (oodos hw/future/undo.md): "10 PRINT ONE TWO" typed; Ctrl+Z takes
// back "TWO", Alt+Backspace "ONE ", the cursor where each word began; Ctrl+Y makes "ONE " again and Shift+Alt+Backspace
// "TWO", the cursor after each. A word typed after an Undo ends the redo: Ctrl+Y then changes nothing. Guards D-Flat's
// undo reaching the IDE's edit box on all four keys, with nothing of the IDE's own taking them first.
TEST(typing_is_undone_and_redone_a_word_at_a_time)
{
    Ide m;
    m.start();
    m.type("10 PRINT ONE TWO");
    REQUIRE(m.erow_is(EDIT_Y, "10 PRINT ONE TWO"));
    m.with(U_LCTRL, U_Z);
    CHECK(m.erow_is(EDIT_Y, "10 PRINT ONE"));
    CHECK(m.cursor_at(EDIT_X + 13, EDIT_Y));
    m.with(U_LALT, U_BS);
    CHECK(m.erow_is(EDIT_Y, "10 PRINT"));
    CHECK(m.cursor_at(EDIT_X + 9, EDIT_Y));
    m.frame("undone");
    m.with(U_LCTRL, U_Y);
    CHECK(m.erow_is(EDIT_Y, "10 PRINT ONE"));
    CHECK(m.cursor_at(EDIT_X + 13, EDIT_Y));
    m.with2(U_LSHIFT, U_LALT, U_BS);
    CHECK(m.erow_is(EDIT_Y, "10 PRINT ONE TWO"));
    CHECK(m.cursor_at(EDIT_X + 16, EDIT_Y));
    CHECK(m.status_has("Line 10  Col 17"));

    m.with(U_LCTRL, U_Z);
    REQUIRE(m.erow_is(EDIT_Y, "10 PRINT ONE"));
    m.type("THREE");
    REQUIRE(m.erow_is(EDIT_Y, "10 PRINT ONE THREE"));
    m.with(U_LCTRL, U_Y);
    m.idle(); // (all Ctrl+Y does done, nothing to come)
    CHECK(m.erow_is(EDIT_Y, "10 PRINT ONE THREE"));
}

// 20. The sort on Save, the tidy on Run and Renumber are each one step: lines typed out of order and saved (Yes, sorted,
// as test 7), one Ctrl+Z gives back the order typed, blank line and all, and one more the last word typed; Ctrl+Y
// twice, sorted again. Then a program renumbered, one Ctrl+Z gives its lines back, saved and read back by oofs byte for
// byte as typed; Ctrl+Y renumbers it again. Then a file with its lines out of order (written by a program run in the
// IDE), opened; F5 asks whether to tidy it, naming the order alone; Yes sorts it and runs it; Ctrl+Z puts the order
// back, Ctrl+Y sorts it again; and Alt+X asks to save it. Guards the IDE setting the new text by UndoSetText, not
// SETTEXT, which would start a new history, and Yes's tidy on Run counting as a change, and as one undoable step, when
// it moves a line.
TEST(the_sort_and_renumber_are_each_one_undoable_step)
{
    Ide m;
    command(m, "MOUNT GW: GWV.IMG");
    REQUIRE(prompt(m, 10000));
    m.start();
    const std::vector<std::string> typed = {"30 PRINT \"C\"", "10 PRINT \"A\"", "", "20 PRINT \"B\""},
                                   sorted = {"10 PRINT \"A\"", "20 PRINT \"B\"", "30 PRINT \"C\"", ""};
    m.program(typed);
    m.with(U_LCTRL, U_S);
    m.answer_tidy(U_Y); // then, untitled: Save as
    m.find("Save as", 0, 5000);
    m.name("GW:/UNSORT");
    REQUIRE(m.until("basic: saved GW:/UNSORT.BAS (", 10000));
    REQUIRE(m.erow_is(EDIT_Y, sorted[0]));
    CHECK(m.erows_are(sorted));
    m.with(U_LCTRL, U_Z);
    CHECK(m.erow_is(EDIT_Y, typed[0]));
    CHECK(m.erows_are(typed));
    m.frame("sort-undone");
    m.with(U_LCTRL, U_Z);
    CHECK(m.erow_is(EDIT_Y + 3, "20 PRINT"));
    CHECK(m.erows_are(std::vector<std::string>(typed.begin(), typed.begin() + 3)));
    m.with(U_LCTRL, U_Y);
    CHECK(m.erow_is(EDIT_Y + 3, typed[3]));
    m.with(U_LCTRL, U_Y);
    CHECK(m.erow_is(EDIT_Y, sorted[0]));
    CHECK(m.erows_are(sorted));

    m.with(U_LCTRL, U_F4); // (redone to the text saved, it counts as unchanged: closed, nothing asked)
    REQUIRE(m.row_has(2, "Untitled"));
    REQUIRE(m.row_blank(EDIT_Y));
    m.program(R3);
    std::vector<std::string> before = R3, after = {"10 FOR I=1 TO 10", "20 GOSUB 50", "30 NEXT I", "40 END",
                                                    "50 PRINT I;", "60 IF I MOD 2 THEN 80", "70 PRINT \"EVEN\";",
                                                    "80 RETURN", ""};
    before.push_back("");
    REQUIRE(m.erows_are(before));
    m.renumber("10", "0", "10");
    REQUIRE(m.erows_are(after));
    m.with(U_LCTRL, U_Z);
    CHECK(m.erows_are(before));
    m.save_as("GW:/R3UNDO");
    m.with(U_LCTRL, U_Y);
    CHECK(m.erows_are(after));
    m.with(U_LCTRL, U_F4); // (renumbered again since its save: asked, and not saved)
    m.find("The program has changed", 0, 5000);
    m.key(U_N);
    REQUIRE(m.row_has(2, "Untitled"));

    // The tidy on Run: a file out of order, written by a program run here, opened.
    m.program({"10 OPEN \"O\",#1,\"GW:UNSORTED.BAS\"", "20 PRINT #1,\"20 PRINT 2\"", "30 PRINT #1,\"10 PRINT 1\"",
               "40 CLOSE"});
    m.run_to_key();
    CHECK(m.back().find("end 0 ") != std::string::npos);
    m.with(U_LCTRL, U_F4); // (typed, unsaved: asked, and not saved)
    m.find("The program has changed", 0, 5000);
    m.key(U_N);
    REQUIRE(m.row_has(2, "Untitled"));
    m.open_path("GW:/UNSORTED.BAS");
    REQUIRE(m.erows_are({"20 PRINT 2", "10 PRINT 1"}));
    m.command_clear();
    m.key(U_F5);
    const unsigned q = m.find("This program has lines out of order.", 0, 5000);
    CHECK(m.row_has(q + 1, "OOBASIC runs it sorted."));
    m.answer_tidy(U_Y);
    REQUIRE(m.until("basic: run\r\n", 10000));
    m.find("PRESS ANY KEY TO RETURN TO THE IDE", 0, 10000);
    m.back();
    CHECK(m.erows_are({"10 PRINT 1", "20 PRINT 2"}));
    m.with(U_LCTRL, U_Z);
    CHECK(m.erows_are({"20 PRINT 2", "10 PRINT 1"}));
    m.with(U_LCTRL, U_Y);
    CHECK(m.erows_are({"10 PRINT 1", "20 PRINT 2"}));

    m.command_clear();
    m.with(U_LALT, U_X); // (the tidy a change: asked)
    m.find("The program has changed", 0, 5000);
    m.key(U_N); // No
    REQUIRE(main_screen::shell_prompt(m, 10000));
    const std::vector<uint8_t> got = m.volume_file("GWV.IMG", "R3UNDO.BAS");
    std::string want;
    for (const std::string &l : R3)
        want += l + "\r\n";
    CHECK(std::string(got.begin(), got.end()) == want);
    if (std::string(got.begin(), got.end()) != want)
        std::printf("  the file: \"%s\"\n", std::string(got.begin(), got.end()).c_str());
}

// 21. The Edit menu's Undo and Redo, dim or enabled as there is something to undo or redo: both dim in a new program;
// Undo enabled once a word is typed; both after an Undo; Redo alone once everything is undone. The menu shows Ctrl+Z
// and Ctrl+Y beside them. Edit, Redo chosen from the menu by its letter, and Edit, Undo likewise. Guards the menu's
// prepare function asking D-Flat's CanUndo and CanRedo, and the menu's commands reaching the edit box.
TEST(the_edit_menu_shows_undo_and_redo_dim_or_enabled)
{
    Ide m;
    m.start();
    uint8_t on = 0, off = 0;
    // The colours read with the selection bar on Delete, the last item (End), so it is on none of these.
    auto look = [&](bool undo_on, bool redo_on, bool first) {
        m.with(U_LALT, U_E);
        const unsigned u = m.find("Undo", 2), r = m.find("Redo", 2), c = m.find("Cut", 2), p = m.find("Paste", 2);
        m.key(U_END); // (and the menu drawn with the bar on Delete: key()'s calm())
        CHECK(m.row_has(u, "Ctrl+Z"));
        CHECK(m.row_has(r, "Ctrl+Y"));
        // (Each read at a letter that isn't the item's highlighted one: Undo's "n", "R", "C", "a".)
        const uint8_t ua = m.attr(m.col(u, "Undo") + 1, u), ra = m.attr(m.col(r, "Redo"), r);
        const uint8_t ca = m.attr(m.col(c, "Cut"), c), pa = m.attr(m.col(p, "Paste") + 1, p);
        CHECK(ca == pa); // (Cut and Paste are always enabled)
        if (first)
        {
            on = ca;
            off = ua;
            CHECK(ra == ua);
            CHECK(on != off);
        }
        if (ua != (undo_on ? on : off) || ra != (redo_on ? on : off))
            std::printf("  Undo's colour %02X, Redo's %02X; enabled %02X, dim %02X\n", ua, ra, on, off);
        CHECK(ua == (undo_on ? on : off));
        CHECK(ra == (redo_on ? on : off));
    };
    auto close = [&] {
        m.key(U_ESC);
        CHECK(m.wait([&] {
            for (unsigned y = 2; y < 12; ++y)
                if (m.row(y).find("SHIFT+DEL") != std::string::npos)
                    return false;
            return true;
        }, 2000));
    };
    look(false, false, true);
    m.frame("edit-menu-dim");
    close();
    m.type("10 PRINT");
    REQUIRE(m.erow_is(EDIT_Y, "10 PRINT"));
    look(true, false, false);
    close();
    m.with(U_LCTRL, U_Z);
    REQUIRE(m.erow_is(EDIT_Y, "10"));
    look(true, true, false);
    m.frame("edit-menu-undo-redo");
    close();
    m.with(U_LCTRL, U_Z);
    REQUIRE(m.row_blank(EDIT_Y));
    look(false, true, false);
    // Edit, Redo from the menu, by its letter, and then Edit, Undo.
    m.key(U_O);
    CHECK(m.erow_is(EDIT_Y, "10"));
    m.with(U_LALT, U_E);
    m.find("Redo", 2);
    m.key(U_U);
    CHECK(m.row_blank(EDIT_Y));
}

// 22. Find wraps around, and D-Flat's word for it stays on the status bar (oodos hw/future/dflat.md, OODOS 2.7): the
// Find dialog has the Wrap around box, on; GOSUB found from the end of the program, on line 10, above the cursor,
// and the status bar says "Search wrapped to the top" beside "Line 10", and still says it half a second on, after
// the IDE's own repaint (STATUS_MS) would have painted over it; the next key clears it, the line and column kept.
// Guards the IDE taking D-Flat's status words into its message, until the next key.
TEST(find_wraps_to_the_top_and_the_status_bar_says_so_until_the_next_key)
{
    Ide m;
    m.start();
    m.program({"10 GOSUB 100", "20 PRINT 1", "30 END"});
    m.with(U_LCTRL, U_F);
    const unsigned dlg = m.find("Search for", 0, 5000), wrap = m.find("Wrap around", dlg);
    CHECK(m.row_has(wrap, "[X]"));
    m.frame("find-wrap");
    m.type("GOSUB\r");
    CHECK(m.cursor_at(m.col(EDIT_Y, "GOSUB"), EDIT_Y));
    CHECK(m.status_has("Search wrapped to the top"));
    CHECK(m.status_has("Line 10  Col 4"));
    m.idle(); // (no time-out to take the message away)
    CHECK(m.status().find("SEARCH WRAPPED TO THE TOP") != std::string::npos);
    CHECK(m.status().find("LINE 10  COL 4") != std::string::npos);
    m.key(U_RIGHT);
    CHECK(m.status_has("Line 10  Col 5"));
    CHECK(m.wait([&] { return m.status().find("SEARCH WRAPPED") == std::string::npos; }, 3000));
}

// 23. The edit box's bottom scroll bar, as EDIT's (the owner, trying the OODOS 2.7 candidate, 2026-12-11): in the
// edit box's bottom border, above the status bar, the left arrow, the bar with its thumb at its left, the right arrow,
// the border's corners at each end; 25 lines of text fill the edit box's 25 rows above it. A line longer than the edit
// box: Right from its start, past the box's right edge, scrolls the text sideways and moves the thumb right; Home
// scrolls it back, and a click on the right arrow scrolls it one column right. Guards the bar being there, kept by
// D-Flat as the text scrolls, and taking the mouse.
TEST(the_edit_box_has_a_bottom_scroll_bar_that_scrolls_long_lines)
{
    Ide m;
    m.start();
    constexpr unsigned BAR_Y = EDIT_Y + 25, LEFT = EDIT_X, RIGHT = EDIT_X + 75; // the arrows' cells
    constexpr uint8_t LEFTARROW = 0x11, RIGHTARROW = 0x10, BARCHAR = 0xB0, THUMB = 0xB2;
    auto thumb = [&] {
        for (unsigned x = LEFT + 1; x < RIGHT; ++x)
            if (m.ch(x, BAR_Y) == THUMB)
                return x;
        return 0u;
    };
    auto bar_is = [&](unsigned at) {
        if (m.ch(LEFT, BAR_Y) != LEFTARROW || m.ch(RIGHT, BAR_Y) != RIGHTARROW || thumb() != at)
            return false;
        for (unsigned x = LEFT + 1; x < RIGHT; ++x)
            if (x != at && m.ch(x, BAR_Y) != BARCHAR)
                return false;
        return true;
    };
    const bool drawn = m.wait([&] { return bar_is(LEFT + 1); }, 3000);
    if (!drawn)
        m.dump();
    CHECK(drawn);
    // The border's corners beside the arrows: the bar is in the border's row, not a row of its own.
    for (const unsigned x : {LEFT - 1, RIGHT + 1})
    {
        const uint8_t c = m.ch(x, BAR_Y);
        CHECK(c != ' ' && c != BARCHAR && c != LEFTARROW && c != RIGHTARROW);
        CHECK(c != m.ch(x, EDIT_Y)); // a corner, not the side's line
    }
    CHECK(m.status_has("Line -  Col 1"));

    // 25 lines fill the rows above the bar; the bar and the status bar are where they were.
    std::vector<std::string> lines;
    for (unsigned i = 1; i <= 25; ++i)
        lines.push_back(std::to_string(i * 10) + " REM " + std::to_string(i));
    m.program(lines);
    CHECK(m.erow_is(BAR_Y - 1, "250 REM 25"));
    CHECK(m.erow_is(EDIT_Y, "10 REM 1"));
    CHECK(bar_is(LEFT + 1));
    CHECK(m.status_has("Line 250"));
    m.frame("hscroll-full");

    // A line of 150 characters, wider than the edit box's 76 columns.
    m.with(U_LCTRL, 0x4D); // Ctrl+End
    std::string longline = "260REM";
    for (unsigned i = 0; longline.size() < 150; ++i)
        longline += static_cast<char>('A' + i % 26);
    m.type("\r");
    for (size_t at = 0; at < longline.size(); at += 20) // a piece at a time, as fast as the edit box takes keys
    {
        const std::string piece = longline.substr(at, 20);
        m.type(piece);
        REQUIRE(m.status_has("Col " + std::to_string(at + piece.size() + 1), 10000));
    }
    // Enter, and back up to it: D-Flat's edit box finds a line's width as it is typed only when another line follows
    // it, and Enter has it found again.
    m.type("\r");
    m.key(U_UP);
    m.key(U_HOME);
    const unsigned y = BAR_Y - 2; // the edit box scrolled up two rows, the long line and an empty one its last
    REQUIRE(m.erow_is(y, longline.substr(0, 70)));
    REQUIRE(m.wait([&] { return bar_is(LEFT + 1); }, 2000));
    for (unsigned i = 0; i < 80; ++i)
        m.key(U_RIGHT);
    const bool scrolled = m.wait([&] { return m.erow(y).compare(0, 6, "260REM") != 0; }, 3000);
    if (!scrolled)
        m.dump();
    CHECK(scrolled);
    CHECK(m.status_has("Line 260  Col 81"));
    const unsigned moved = thumb();
    std::printf("  at column 81 the text starts at \"%s\", the thumb in column %u\n", m.erow(y).substr(0, 10).c_str(),
                moved);
    CHECK(moved > LEFT + 1);
    CHECK(bar_is(moved));
    m.frame("hscroll-right");

    // Home: the line's start again, the thumb at the bar's left. Then the right arrow clicked: one column right.
    m.key(U_HOME);
    CHECK(m.erow_is(y, longline.substr(0, 70)));
    CHECK(m.wait([&] { return bar_is(LEFT + 1); }, 2000));
    m.mouse_to(static_cast<int>(RIGHT * 8 + 4), static_cast<int>(BAR_Y * 16 + 8));
    m.click();
    CHECK(m.erow_is(y, longline.substr(1, 70)));
    CHECK(m.wait([&] { return thumb() > LEFT + 1; }, 2000));
    m.frame("hscroll-click");
}

// 24. A run that sorts nothing changes nothing (the owner, trying the OODOS 2.7 candidate, 2026-12-11: Exit asked to
// save a program only run): a program typed in order, F5 and back, and one Ctrl+Z takes back the last word typed, not
// a step of the run's. Saved and opened again, F7 and F5 and back: the title the file's name alone, and Alt+X ends
// Basic with no question. Guards Run's and Check lines' sort leaving the text, its changed flag and its undo alone
// when the order is already BASIC's, and RUN.BAS's writing not counting as a change.
TEST(a_run_that_sorts_nothing_leaves_the_program_unchanged)
{
    Ide m;
    command(m, "MOUNT GW: GWV.IMG");
    REQUIRE(prompt(m, 10000));
    m.start();
    m.program({"10 PRINT 1", "20 PRINT 2"});
    m.run_to_key();
    CHECK(!m.said("basic: tidy?")); // (in order, nothing left out: nothing asked)
    m.back();
    m.with(U_LCTRL, U_Z);
    CHECK(m.erows_are({"10 PRINT 1", "20 PRINT"}));
    m.with(U_LCTRL, U_Y);
    CHECK(m.erows_are({"10 PRINT 1", "20 PRINT 2"}));

    m.save_as("GW:/INORDER");
    m.with(U_LCTRL, U_F4); // (closed: the file opened again below, not the window brought to the front)
    REQUIRE(m.row_has(2, "Untitled"));
    m.open_path("GW:/INORDER.BAS");
    REQUIRE(m.erows_are({"10 PRINT 1", "20 PRINT 2"}));
    m.key(U_F7);
    CHECK(m.status_has("No faults in 2 lines"));
    m.run_to_key();
    m.back();
    CHECK(m.erows_are({"10 PRINT 1", "20 PRINT 2"}));
    std::string title = m.row(2).substr(4, 72); // (between the control box and the buttons)
    title.erase(0, title.find_first_not_of(' '));
    title.erase(title.find_last_not_of(' ') + 1);
    CHECK(title == "INORDER.BAS");
    if (title != "INORDER.BAS")
        std::printf("  the title is \"%s\"\n", title.c_str());

    m.command_clear();
    m.with(U_LALT, U_X);
    const bool ended = main_screen::shell_prompt(m, 10000);
    if (!ended)
        m.dump();
    CHECK(ended);
}

// 26. EDIT's window frame (the owner's word, 2026-12-11): the edit box has a control box at the left of its title bar
// and minimize and maximize buttons at the right, and Basic's own window the two buttons; a click on the control box
// opens the system menu, Restore, Move, Size, Minimize, Maximize and Close. Sized from it by the keyboard 20 columns
// narrower and 10 rows shorter, and moved 5 right and 3 down: a line typed shows in the moved box, F5 runs it and
// Basic comes back with the box where it was, the cursor after the line; Find and Undo work there. Maximize fills
// Basic's window and shows the restore button, which puts it back. Close, the program changed, asks to save; No: the
// window closes, and, as it was the last, a new untitled one fills Basic's window. Guards the frame's attributes, and
// the IDE keeping nothing of its own of where the box is.
TEST(the_edit_box_has_edits_frame_and_keeps_working_moved_sized_and_maximized)
{
    Ide m;
    m.start();
    constexpr uint8_t CTRLBOX = 0xF0, MAXB = 24, MINB = 25, RESTB = 18, RIGHTARROW = 0x10;
    constexpr uint8_t U_LEFT = 0x50, U_M = 0x10;
    // The frame as made: the box at (1, 2) to (78, 28).
    const int cb = m.col_of(CTRLBOX, 2);
    CHECK(cb >= 1 && cb <= 3);
    CHECK(m.ch(76, 2) == MINB);
    CHECK(m.ch(77, 2) == MAXB);
    CHECK(m.col_of(MINB, 0, 60) >= 0);
    CHECK(m.col_of(MAXB, 0, 60) > m.col_of(MINB, 0, 60));
    m.frame("frame");

    // The system menu.
    auto sysmenu = [&](unsigned y) {
        const int c = m.col_of(CTRLBOX, y);
        REQUIRE(c >= 0);
        m.rig.run_for(ms(700)); // (a click where the last one was, sooner, is a double click: Close)
        m.click_at(static_cast<unsigned>(c), y);
        const unsigned r = m.find("Restore", y);
        for (const char *item : {"Move", "Size", "Minimize", "Maximize", "Close"})
            m.find(item, r);
    };
    sysmenu(2);
    m.frame("frame-system-menu");
    m.key(U_ESC);

    // An arrow key `n` times, typed at the test's rate: every one counts (oodos#126).
    auto steps = [&](uint8_t usage, int n) {
        for (int i = 0; i < n; ++i)
            m.key(usage);
    };
    // Sized 20 columns narrower and 10 rows shorter, then moved 5 right and 3 down: (6, 5) to (63, 21).
    sysmenu(2);
    m.key(U_S);
    // (the menu closed, and the border taken up: key()'s calm())
    steps(U_LEFT, 20);
    steps(U_UP, 10);
    m.key(U_ENTER);
    CHECK(m.wait([&] { return m.ch(57, 2) == MAXB && m.ch(57, 18) == RIGHTARROW; }, 3000));
    sysmenu(2);
    m.key(U_M);
    // (the menu closed, and the border taken up: key()'s calm())
    steps(U_RIGHT, 5);
    steps(U_DOWN, 3);
    m.key(U_ENTER);
    const bool moved = m.wait([&] { return m.ch(62, 5) == MAXB && m.ch(62, 21) == RIGHTARROW; }, 3000);
    if (!moved)
        m.dump();
    CHECK(moved);
    CHECK(m.row_has(5, "Untitled"));

    m.type("10 PRINT 1");
    CHECK(m.row_has(6, "10 PRINT 1"));
    CHECK(m.col(6, "10 PRINT 1") == 7);
    CHECK(m.cursor_at(17, 6));
    m.frame("frame-moved");
    m.run_to_key();
    CHECK(m.back().find("end 0 ") != std::string::npos);
    CHECK(m.status_has("Ended"));
    CHECK(m.row_has(5, "Untitled"));
    CHECK(m.ch(62, 5) == MAXB);
    CHECK(m.col(6, "10 PRINT 1") == 7);
    CHECK(m.cursor_at(17, 6));
    CHECK(m.status_has("Line 10  Col 11"));
    m.with(U_LCTRL, U_F);
    m.find("Search for", 0, 5000);
    m.type("PRINT\r");
    CHECK(m.cursor_at(10, 6));
    m.with(U_LCTRL, U_Z);
    CHECK(m.wait([&] { return m.row(6).substr(7, 12) == "10 PRINT    "; }, 3000));
    m.with(U_LCTRL, U_Y);
    CHECK(m.row_has(6, "10 PRINT 1"));

    // Maximized: Basic's window filled, the restore button; restored: where it was.
    m.click_at(62, 5);
    const bool max = m.wait([&] { return m.ch(77, 2) == RESTB && m.col(3, "10 PRINT 1") == 2; }, 3000);
    if (!max)
        m.dump();
    CHECK(max);
    m.frame("frame-maximized");
    m.click_at(77, 2);
    CHECK(m.wait([&] { return m.ch(62, 5) == MAXB && m.col(6, "10 PRINT 1") == 7; }, 3000));

    // Close: asked to save; No, and the window closed: the last, so a new untitled one, filling Basic's window.
    sysmenu(5);
    m.key(U_C);
    m.find("The program has changed", 0, 5000);
    m.key(U_N);
    CHECK(m.wait([&] { return m.row(6).substr(7, 50).find_first_not_of(' ') == std::string::npos; }, 3000));
    CHECK(m.row_has(2, "Untitled"));
    CHECK(m.wait([&] { return m.ch(77, 2) == MAXB; }, 3000));
    CHECK(m.cursor_at(EDIT_X, EDIT_Y));

    m.command_clear();
    m.with(U_LALT, U_X);
    CHECK(main_screen::shell_prompt(m, 10000));
}

// 27. Saving is one write (the owner, 2026-12-11: F5 on a program of 200 lines kept the screen still for 25 s on the
// OODOS 2.7 card). C's streams wrote the file a line at a time, and OOFS takes about a tenth of a second for each
// FS_WRITE. A program of 200 lines, made by a program run in the IDE and opened: F5 writes RUN.BAS in at most a few
// FS_WRITEs, and its output is on the screen (the time said, not checked); Save writes the file in at most a few too,
// and the file read back is the program, each line ended by CR LF. Guards the writing staying a buffer at a time.
TEST(saving_a_long_program_and_f5_are_each_one_write)
{
    Ide m;
    command(m, "MOUNT GW: GWV.IMG");
    REQUIRE(prompt(m, 10000));
    m.start();
    m.program({"10 OPEN \"O\",#1,\"GW:LONG.BAS\"", "15 L$=\" REM a line of a long program, to be saved\"",
               "20 FOR I=1 TO 199: PRINT #1,MID$(STR$(I*10),2);L$: NEXT",
               "30 PRINT #1,\"2000 PRINT \";CHR$(34);\"DONE\";CHR$(34)", "40 CLOSE"});
    m.run_to_key();
    CHECK(m.back().find("end 0 ") != std::string::npos);
    m.with(U_LCTRL, U_F4);
    m.find("The program has changed", 0, 5000);
    m.key(U_N);
    REQUIRE(m.row_has(2, "Untitled"));
    m.open_path("GW:/LONG.BAS");
    REQUIRE(m.row_has(EDIT_Y, "10 REM a line of a long program"));

    // F5: RUN.BAS written, and the output.
    m.command_clear();
    const unsigned long t = m.now();
    m.send(U_F5); // (its writes counted from the key on)
    const unsigned writes = m.writes_until("basic: run\r\n");
    const unsigned y = m.find("DONE", 0, 30000);
    const unsigned long took = m.now() - t;
    std::printf("  F5 to the output of 200 lines: %lu ms of the machine's, RUN.BAS in %u FS_WRITE\n", took, writes);
    CHECK(writes >= 1 && writes <= 3);
    CHECK(m.find("PRESS ANY KEY TO RETURN TO THE IDE", y, 5000) > y);
    CHECK(m.back().find("end 0 ") != std::string::npos);

    // Save.
    m.command_clear();
    const unsigned long t2 = m.now();
    m.send(U_S, U_LCTRL); // (its writes counted from the key on)
    const unsigned swrites = m.writes_until("basic: saved GW:/LONG.BAS (");
    REQUIRE(m.until(" bytes)\r\n"));
    std::printf("  Save of 200 lines: %lu ms of the machine's, in %u FS_WRITE\n", m.now() - t2, swrites);
    CHECK(swrites >= 1 && swrites <= 3);
    CHECK(m.status_has("Saved LONG.BAS"));

    m.command_clear();
    m.with(U_LALT, U_X);
    REQUIRE(main_screen::shell_prompt(m, 10000));
    const std::vector<uint8_t> got = m.volume_file("GWV.IMG", "LONG.BAS");
    std::string want;
    for (unsigned i = 1; i <= 199; ++i)
        want += std::to_string(i * 10) + " REM a line of a long program, to be saved\r\n";
    want += "2000 PRINT \"DONE\"\r\n";
    CHECK(std::string(got.begin(), got.end()) == want);
    if (std::string(got.begin(), got.end()) != want)
        std::printf("  the file: %zu bytes, not %zu\n", got.size(), want.size());
}

// 28. F5 with no change since the last run doesn't write RUN.BAS again: the IDE reads it back and compares, so only
// a file that holds the program byte for byte is left. A program run, then F5 again: no FS_WRITE, and the IDE says so
// on COM1; a change, then F5: RUN.BAS written, and the change runs. Then a program that writes RUN.BAS itself as it
// runs: the next F5, with no change in the IDE, writes RUN.BAS again, and the IDE's program is the one that runs.
// Guards the skip never running a RUN.BAS that isn't the program.
TEST(f5_with_no_change_leaves_run_bas_and_a_change_writes_it)
{
    Ide m;
    m.start();
    m.program({"10 PRINT 1"});
    auto f5 = [&] {
        m.command_clear();
        m.send(U_F5); // (its writes counted from the key on)
        return m.writes_until("basic: run\r\n");
    };
    // OOBASIC printed `n` (" 12 ") above its "Press any key".
    auto printed = [&](const std::string &n) {
        const unsigned press = m.find("PRESS ANY KEY TO RETURN TO THE IDE", 0, 10000);
        for (unsigned r = 0; r < press; ++r)
            if (m.row(r).compare(0, n.size(), n) == 0)
                return true;
        return false;
    };
    CHECK(f5() >= 1);
    CHECK(m.find("PRESS ANY KEY TO RETURN TO THE IDE", 0, 10000) > 0);
    CHECK(m.back().find("end 0 ") != std::string::npos);

    CHECK(f5() == 0);
    CHECK(m.said("basic: RUN.BAS as it was\r\n"));
    CHECK(m.find("PRESS ANY KEY TO RETURN TO THE IDE", 0, 10000) > 0);
    CHECK(m.back().find("end 0 ") != std::string::npos);

    m.type("2"); // 10 PRINT 12
    CHECK(m.erows_are({"10 PRINT 12"}));
    CHECK(f5() >= 1);
    CHECK(!m.said("as it was"));
    CHECK(printed(" 12 "));
    CHECK(m.back().find("end 0 ") != std::string::npos);

    // A program that writes RUN.BAS as it runs.
    m.with(U_LCTRL, 0x4D); // Ctrl+End
    m.type("\r20 OPEN \"O\",#1,\"/System/Commands/BASIC.APP/RUN.BAS\"\r30 PRINT #1,\"10 PRINT 99\": CLOSE");
    CHECK(m.row_has(EDIT_Y + 2, "30 PRINT #1"));
    CHECK(f5() >= 1);
    CHECK(printed(" 12 "));
    CHECK(m.back().find("end 0 ") != std::string::npos);
    CHECK(f5() >= 1);
    CHECK(!m.said("as it was"));
    CHECK(printed(" 12 "));
    CHECK(!printed(" 99 "));
    CHECK(m.back().find("end 0 ") != std::string::npos);
}

// 29. A long line stays one line (the owner, 2026-12-11): D-Flat's edit box wrapped a line typed past its right edge at
// the last blank, so the rest became a line with no number and Run said "Line number missing". A PRINT of 91
// characters with blanks typed: the row below stays empty, the status bar is on line 10 at column 92, and F5 runs it.
// Guards word wrap staying off in the IDE's edit box.
TEST(a_long_typed_line_stays_one_line_and_runs)
{
    Ide m;
    m.start();
    const std::string words = "ONE TWO THREE FOUR FIVE SIX SEVEN EIGHT NINE TEN ELEVEN TWELVE THIRTEEN FOURTEEN";
    const std::string line = "10 PRINT \"" + words + "\"";
    for (size_t at = 0; at < line.size(); at += 20) // a piece at a time, as fast as the edit box takes keys
    {
        const std::string piece = line.substr(at, 20);
        m.type(piece);
        REQUIRE(m.status_has("Col " + std::to_string(at + piece.size() + 1), 10000));
    }
    CHECK(m.status_has("Line 10  Col " + std::to_string(line.size() + 1)));
    CHECK(m.row_blank(EDIT_Y + 1));
    m.key(U_HOME);
    CHECK(m.erow_is(EDIT_Y, line.substr(0, 70)));

    m.run_to_key();
    CHECK(m.find(words.substr(0, 40), 0, 5000) < ROWS);
    const std::string res = m.back();
    CHECK(res.find("end 0 ") != std::string::npos);
    if (res.find("end 0 ") == std::string::npos)
        std::printf("  %s\n", res.c_str());
    CHECK(m.status_has("Ended"));
}

// 30. Ins toggles insert and overtype, as in EDIT (the owner, 2026-12-11: Ins did nothing). "10 PRINT 123", the cursor
// on the 1, Ins: the status bar says "OVER"; "45" typed replaces "12"; Ctrl+Z takes the two back in one step; Ins
// again: "OVER" gone, and a key typed at the end is put in. Guards the key reaching the edit box's mode, the status
// bar showing it, and D-Flat's Undo of overtyped keys in the IDE.
TEST(ins_toggles_overtype_shown_on_the_status_bar_and_undone)
{
    Ide m;
    m.start();
    m.program({"10 PRINT 123"});
    m.key(U_HOME);
    for (int i = 0; i < 9; ++i)
        m.key(U_RIGHT);
    CHECK(m.status_has("Line 10  Col 10"));
    CHECK(m.status().find("OVER") == std::string::npos);
    m.key(U_INS);
    CHECK(m.status_has("OVER  Line 10  Col 10"));
    m.type("45");
    CHECK(m.erows_are({"10 PRINT 453"}));
    CHECK(m.status_has("OVER  Line 10  Col 12"));
    m.with(U_LCTRL, U_Z);
    CHECK(m.erows_are({"10 PRINT 123"}));
    m.key(U_INS);
    CHECK(m.wait([&] { return m.status().find("OVER") == std::string::npos; }, 3000));
    m.key(U_END);
    m.type("6");
    CHECK(m.erows_are({"10 PRINT 1236"}));
    CHECK(m.status_has("Line 10  Col 14"));
}

// 31. A key pressed the moment "Press any key" shows always returns to the IDE. OOBASIC put the prompt on the screen
// and only then dropped the keys typed before it, so a key pressed as the prompt appeared could be dropped too, and
// the IDE never came back (found by the ob_ide gate of fix/ide-run-speed, an intermittent failure of cases 18 and 24).
// Five times: F5, the screen watched every 50 us of the machine's, and the key pressed as soon as the row is there;
// the IDE back each time. Guards the drop coming before the prompt.
TEST(a_key_pressed_as_press_any_key_appears_returns_to_the_ide)
{
    Ide m;
    m.start();
    m.program({"10 PRINT 1"});
    for (int i = 0; i < 5; ++i)
    {
        m.command_clear();
        m.tap(U_F5); // (not waited on: the screen watched from here)
        REQUIRE(m.until("basic: run\r\n", 10000));
        bool shown = false;
        for (unsigned t = 0; t < 10'000'000 && !shown; t += 50) // (10 s of the machine's at most)
        {
            m.rig.run_for(ooe::test_api::us(50));
            shown = upper(m.rig.screen_text()).find("PRESS ANY KEY TO RETURN TO THE IDE") != std::string::npos;
        }
        REQUIRE(shown);
        m.tap(U_X);
        const bool back = m.until("basic: screen given up in ", 10000);
        if (!back)
            std::printf("  round %d: the key was dropped\n", i + 1);
        REQUIRE(back);
        REQUIRE(m.row_has(0, BASIC_TITLE, 10000));
    }
}

// 32. F5 never changes the program unasked (the owner, 2026-12-11): a program with a line out of order, a blank line
// and a line starting with a blank, typed; Save asks whether to tidy it, and No saves it as it is, the file the text
// byte for byte, blank line and all. New, and the file opened: F5 asks again (another program), naming both reasons;
// No runs it, sorted (its output A, B, C), from a RUN.BAS that is the tidy copy; and the IDE comes back with its text
// byte for byte as it was, the title the file's name alone. F5 again: nothing asked, and RUN.BAS as it was. Alt+X ends
// Basic with no question. Guards Run writing the tidy copy to RUN.BAS alone, the text, its changed flag and its undo
// left; Save writing the text as it is; and No not asked again while the text is as it was.
TEST(f5_and_save_ask_before_tidying_and_no_leaves_the_program_as_it_is)
{
    Ide m;
    command(m, "MOUNT GW: GWV.IMG");
    REQUIRE(prompt(m, 10000));
    m.start();
    const std::vector<std::string> typed = {"20 PRINT \"B\";", "10 PRINT \"A\";", "", " 30 PRINT \"C\""};
    m.program(typed);
    m.with(U_LCTRL, U_S);
    m.answer_tidy(U_N);
    m.find("Save as", 0, 5000);
    m.name("GW:/UNTIDY");
    REQUIRE(m.until("basic: saved GW:/UNTIDY.BAS (", 10000));
    CHECK(m.erows_are(typed));

    m.with(U_LCTRL, U_F4); // (saved: closed, nothing asked; opened again below from the file)
    REQUIRE(m.row_has(2, "Untitled"));
    m.open_path("GW:/UNTIDY.BAS");
    REQUIRE(m.erows_are(typed));

    m.command_clear();
    m.key(U_F5);
    const unsigned q = m.find("This program has blank lines and lines out of order.", 0, 5000);
    CHECK(m.row_has(q + 1, "OOBASIC runs it sorted, without them."));
    CHECK(m.row_has(q + 2, "Tidy the program in the editor too?"));
    m.answer_tidy(U_N, "tidy-question");
    REQUIRE(m.until("basic: run\r\n", 10000));
    const unsigned press = m.find("PRESS ANY KEY TO RETURN TO THE IDE", 0, 10000);
    bool abc = false;
    for (unsigned y = 0; y < press; ++y)
        abc = abc || m.row(y).compare(0, 3, "ABC") == 0;
    CHECK(abc);
    if (!abc)
        m.dump();
    CHECK(m.back().find("end 0 ") != std::string::npos);
    CHECK(m.erows_are(typed));
    CHECK(m.row_blank(EDIT_Y + 4));
    std::string title = m.row(2).substr(4, 72); // (between the control box and the buttons)
    title.erase(0, title.find_first_not_of(' '));
    title.erase(title.find_last_not_of(' ') + 1);
    CHECK(title == "UNTIDY.BAS");
    if (title != "UNTIDY.BAS")
        std::printf("  the title is \"%s\"\n", title.c_str());

    m.run_to_key();
    CHECK(!m.said("basic: tidy?"));
    CHECK(m.said("basic: RUN.BAS as it was\r\n"));
    CHECK(m.back().find("end 0 ") != std::string::npos);
    CHECK(m.erows_are(typed));

    m.command_clear();
    m.with(U_LALT, U_X);
    const bool ended = main_screen::shell_prompt(m, 10000);
    if (!ended)
        m.dump();
    CHECK(ended);
    const std::vector<uint8_t> got = m.volume_file("GWV.IMG", "UNTIDY.BAS");
    std::string want;
    for (const std::string &l : typed)
        want += l + "\r\n";
    CHECK(std::string(got.begin(), got.end()) == want);
    if (std::string(got.begin(), got.end()) != want)
        std::printf("  the file: \"%s\"\n", std::string(got.begin(), got.end()).c_str());
    const std::vector<uint8_t> run = m.volume_file("SYSTEM.OOF", "System/Commands/BASIC.APP/RUN.BAS");
    const std::string tidy = "10 PRINT \"A\";\r\n20 PRINT \"B\";\r\n 30 PRINT \"C\"\r\n";
    CHECK(std::string(run.begin(), run.end()) == tidy);
    if (std::string(run.begin(), run.end()) != tidy)
        std::printf("  RUN.BAS: \"%s\"\n", std::string(run.begin(), run.end()).c_str());
}

// 33. An edit asks again, and Esc runs nothing: a program with a blank line, typed; F5, the question naming blank
// lines alone; No, and it runs. A character typed at its end: F5 asks again; Esc, and nothing runs, the text as it
// was. F5 once more, asked, and No; F5 again, nothing asked. New, a window of its own beside the first (not saved),
// the same text typed in it: F5 asks. Guards No's "don't ask again" lasting only while the text is as it was and for
// the one window, and Cancel stopping the run.
TEST(an_edit_asks_again_and_esc_runs_nothing)
{
    Ide m;
    m.start();
    const std::vector<std::string> typed = {"10 PRINT 1", "", "20 PRINT 2"};
    m.program(typed);
    m.command_clear();
    m.key(U_F5);
    const unsigned q = m.find("This program has blank lines.", 0, 5000);
    CHECK(m.row_has(q + 1, "OOBASIC runs it without them."));
    m.answer_tidy(U_N);
    REQUIRE(m.until("basic: run\r\n", 10000));
    m.find("PRESS ANY KEY TO RETURN TO THE IDE", 0, 10000);
    CHECK(m.back().find("end 0 ") != std::string::npos);
    CHECK(m.erows_are(typed));

    m.type("3"); // 20 PRINT 23
    CHECK(m.erows_are({"10 PRINT 1", "", "20 PRINT 23"}));
    m.command_clear();
    m.key(U_F5);
    m.answer_tidy(U_ESC);
    m.idle(); // (all Esc does done, nothing to come)
    m.out += m.rig.take_output();
    CHECK(!m.said("basic: run"));
    CHECK(m.erows_are({"10 PRINT 1", "", "20 PRINT 23"}));
    CHECK(m.row_has(0, BASIC_TITLE));

    m.command_clear();
    m.key(U_F5);
    m.answer_tidy(U_N);
    REQUIRE(m.until("basic: run\r\n", 10000));
    m.find("PRESS ANY KEY TO RETURN TO THE IDE", 0, 10000);
    CHECK(m.back().find("end 0 ") != std::string::npos);
    m.run_to_key();
    CHECK(!m.said("basic: tidy?"));
    CHECK(m.back().find("end 0 ") != std::string::npos);

    m.with(U_LCTRL, U_N); // (a new window: nothing asked)
    REQUIRE(m.row_has(2, "Untitled"));
    REQUIRE(m.row_blank(EDIT_Y));
    m.program({"10 PRINT 1", "", "20 PRINT 23"});
    m.command_clear();
    m.key(U_F5);
    m.answer_tidy(U_ESC);
}

// 34. FIB.BAS, the demo (oobasic's demos/fib.bas, on the card as SYSTEM:/Demos/FIB.BAS), as the owner found it: it has
// a blank line between 100 and 999 and lines that start with blanks. Opened, F5: asked, blank lines alone; No; 12
// terms asked for and printed (the 12th, 144); back, the text as the file has it, row for row, the title the file's
// name alone, and Alt+X ends Basic with no question. Guards the demo running unchanged.
TEST(fib_bas_runs_and_stays_as_it_was)
{
    Ide m;
    m.start();
    m.open_path("SYSTEM:/Demos/FIB.BAS");
    std::vector<std::string> file;
    {
        std::ifstream f(FIB);
        for (std::string l; std::getline(f, l) && file.size() < 25;)
        {
            if (!l.empty() && l.back() == '\r')
                l.pop_back();
            l = l.substr(0, 70); // (as erow() reads the edit box: 70 columns, the blanks at the end dropped)
            l.erase(l.find_last_not_of(' ') + 1);
            file.push_back(l);
        }
    }
    REQUIRE(file.size() == 25);
    REQUIRE(m.erows_are(file));

    m.command_clear();
    m.key(U_F5);
    m.find("This program has blank lines.", 0, 5000);
    m.answer_tidy(U_N);
    REQUIRE(m.until("basic: run\r\n", 10000));
    m.find("NUMBER OF TERMS (2-255):?", 0, 10000); // (INPUT's prompt, its "?": line 10's text in the IDE has none)
    m.type("12\r");
    const unsigned press = m.find("PRESS ANY KEY TO RETURN TO THE IDE", 0, 30000);
    bool first = false, twelfth = false;
    for (unsigned y = 0; y < press; ++y)
    {
        first = first || m.row(y).compare(0, 4, "1: 1") == 0;
        twelfth = twelfth || m.row(y).compare(0, 9, " 12 : 144") == 0;
    }
    CHECK(first);
    CHECK(twelfth);
    if (!first || !twelfth)
        m.dump();
    CHECK(m.back().find("end 0 ") != std::string::npos);
    CHECK(m.erows_are(file));
    std::string title = m.row(2).substr(4, 72);
    title.erase(0, title.find_first_not_of(' '));
    title.erase(title.find_last_not_of(' ') + 1);
    CHECK(title == "FIB.BAS");
    if (title != "FIB.BAS")
        std::printf("  the title is \"%s\"\n", title.c_str());

    m.command_clear();
    m.with(U_LALT, U_X);
    const bool ended = main_screen::shell_prompt(m, 10000);
    if (!ended)
        m.dump();
    CHECK(ended);
}

// Several programs at once (docs/basic-ide-2.8.md, section 1, milestone 1).

/// The window in front's title, between its control box and its buttons, its blanks dropped.
std::string front_title(Ide &m)
{
    std::string t = m.row(2).substr(4, 72);
    t.erase(0, t.find_first_not_of(' '));
    t.erase(t.find_last_not_of(' ') + 1);
    return t;
}

/// The last COM1 line that starts `start`, from after it to its end; "" if none.
std::string said_line(Ide &m, const std::string &start)
{
    m.out += m.rig.take_output();
    const size_t at = m.out.rfind(start);
    if (at == std::string::npos)
        return "";
    return m.out.substr(at + start.size(), m.out.find("\r\n", at) - at - start.size());
}

// 35. Two programs, each in its own window, each run by F5 in its window, and F8 in each landing on its own stop. The
// first stops on line 20 ("Type mismatch in 20"), the second, New's window, on line 30 ("Illegal function call in
// 30"); both have a line 20, so a stop shared by the windows would land in the wrong program's line 20. F5 in the
// second runs the second (its output, not the first's) and comes back to it; Alt+F6 to the first, whose F8 knows no
// run; F5 there runs the first and comes back to it; then F8 in each, the cursor moved away first, says that window's
// own stop and lands on its own line and statement. Guards F5 taking the active window's program, the run coming back
// to the window it ran from, and the stop being each window's.
TEST(two_programs_each_run_in_its_window_and_f8_lands_on_its_own_stop)
{
    Ide m;
    m.start();
    const std::vector<std::string> one = {"10 PRINT \"FIRST\"", "20 A = \"X\""},
                                   two = {"10 PRINT \"SECOND\"", "20 PRINT 2", "30 ERROR 5"};
    m.program(one);
    m.with(U_LCTRL, U_N);
    REQUIRE(m.row_blank(EDIT_Y));
    CHECK(m.row_has(2, "Untitled"));
    m.program(two);
    m.frame("two-windows");

    auto output_has = [&](int press, const char *s) {
        for (int y = 0; y < press; ++y)
            if (m.row(static_cast<unsigned>(y)).find(s) != std::string::npos)
                return true;
        return false;
    };
    int press = m.run_to_key();
    CHECK(output_has(press, "SECOND"));
    CHECK(!output_has(press, "FIRST"));
    std::string res = m.back();
    CHECK(res.find("end 1 err 5 line 30 stmt 1") != std::string::npos);
    if (res.find("line 30") == std::string::npos)
        std::printf("  %s\n", res.c_str());
    CHECK(m.status_has("Illegal function call in 30"));
    CHECK(m.erows_are(two));
    CHECK(m.cursor_at(m.col(EDIT_Y + 2, "ERROR 5"), EDIT_Y + 2));

    m.with(U_LALT, U_F6); // the first window
    CHECK(m.erows_are(one));
    m.key(U_F8);
    CHECK(m.status_has("No run has stopped on a line"));
    press = m.run_to_key();
    CHECK(output_has(press, "FIRST"));
    CHECK(!output_has(press, "SECOND"));
    res = m.back();
    CHECK(res.find("end 1 err 13 line 20 stmt 1") != std::string::npos);
    if (res.find("line 20") == std::string::npos)
        std::printf("  %s\n", res.c_str());
    CHECK(m.status_has("Type mismatch in 20"));
    CHECK(m.erows_are(one));
    CHECK(m.cursor_at(m.col(EDIT_Y + 1, "A ="), EDIT_Y + 1));
    m.frame("first-window-landed");

    m.with(U_LALT, U_F6); // the second again: its own stop
    CHECK(m.erows_are(two));
    m.with(U_LCTRL, 0x4A); // Ctrl+Home
    CHECK(m.cursor_at(EDIT_X, EDIT_Y));
    m.key(U_F8);
    CHECK(m.status_has("Illegal function call in 30"));
    CHECK(m.cursor_at(m.col(EDIT_Y + 2, "ERROR 5"), EDIT_Y + 2));

    m.with(U_LALT, U_F6); // and the first's
    CHECK(m.erows_are(one));
    m.with(U_LCTRL, 0x4A);
    CHECK(m.cursor_at(EDIT_X, EDIT_Y));
    m.key(U_F8);
    CHECK(m.status_has("Type mismatch in 20"));
    CHECK(m.cursor_at(m.col(EDIT_Y + 1, "A ="), EDIT_Y + 1));

    m.command_clear();
    m.with(U_LALT, U_X); // (both changed: asked for each, No to both)
    m.find("The program has changed", 0, 5000);
    m.key(U_N);
    REQUIRE(m.until("basic: save Untitled? no\r\n", 5000));
    m.find("The program has changed", 0, 5000);
    m.key(U_N);
    CHECK(main_screen::shell_prompt(m, 10000));
}

// 36. Each window its own Undo, its own changed mark, and Insert for all: a line typed in the first window, the status
// bar's "*"; New: none (nothing typed there yet). A line typed in the second; Alt+F6 to the first, Ctrl+Z there:
// only the first's word goes; back in the second its text is whole, and its own Ctrl+Z and Ctrl+Y act on it alone;
// the first's Ctrl+Y gives its word back. Ins in one: OVER there and in the other; Options, Insert, chosen from the
// menu: insert again, a key typed put in. Guards the undo logs and the changed state staying each window's, and Insert reaching every one.
TEST(each_window_has_its_own_undo_and_changed_mark_and_insert_is_for_all)
{
    Ide m;
    m.start();
    m.program({"10 PRINT 1"});
    CHECK(m.status_has("* Line 10  Col 11"));
    m.with(U_LCTRL, U_N);
    REQUIRE(m.row_blank(EDIT_Y));
    CHECK(m.status_has("Line -  Col 1"));
    CHECK(m.status().find('*') == std::string::npos);
    m.program({"10 PRINT 22"});
    CHECK(m.status_has("* Line 10  Col 12"));

    m.with(U_LALT, U_F6);
    REQUIRE(m.erows_are({"10 PRINT 1"}));
    m.with(U_LCTRL, U_Z);
    CHECK(m.erows_are({"10 PRINT"}));
    m.with(U_LALT, U_F6);
    CHECK(m.erows_are({"10 PRINT 22"}));
    m.with(U_LCTRL, U_Z);
    CHECK(m.erows_are({"10 PRINT"}));
    m.with(U_LCTRL, U_Y);
    CHECK(m.erows_are({"10 PRINT 22"}));
    m.with(U_LALT, U_F6);
    CHECK(m.erows_are({"10 PRINT"}));
    m.with(U_LCTRL, U_Y);
    CHECK(m.erows_are({"10 PRINT 1"}));

    m.key(U_INS);
    CHECK(m.status_has("OVER  Line 10"));
    m.with(U_LALT, U_F6);
    CHECK(m.erows_are({"10 PRINT 22"}));
    CHECK(m.status_has("OVER  Line 10"));
    m.with(U_LALT, U_O); // Options
    m.find("Insert", 2, 5000);
    m.frame("options-menu");
    m.key(U_I);
    CHECK(m.wait([&] { return m.status().find("OVER") == std::string::npos; }, 3000));
    m.key(U_HOME);
    m.type("5");
    CHECK(m.erows_are({"510 PRINT 22"}));
}

// 37. Close asks only for a changed program, and Exit asks for each, Cancel keeping Basic: three windows, SAVED.BAS
// (saved), an untitled one (typed) and THIRD.BAS (saved, then changed). The Window menu brings SAVED.BAS to the front;
// Ctrl+F4 closes it with nothing asked. Ctrl+F4 on THIRD.BAS asks; Esc keeps it, its text as it was. Alt+X asks for
// the untitled one (No), then THIRD.BAS (Esc): Basic keeps running. Alt+X again: No, then Yes, which saves THIRD.BAS
// under its name, and Basic ends. THIRD.BAS's bytes, by oofs, are its last text. Guards the questions going to the
// changed windows alone, in order, and Cancel at any of them stopping the close or the exit.
TEST(close_asks_only_for_a_changed_program_and_exit_asks_for_each)
{
    Ide m;
    command(m, "MOUNT GW: GWV.IMG");
    REQUIRE(prompt(m, 10000));
    m.start();
    m.program({"10 PRINT 1"});
    m.save_as("GW:/SAVED");
    m.with(U_LCTRL, U_N);
    REQUIRE(m.row_blank(EDIT_Y));
    m.program({"10 PRINT 2"});
    m.with(U_LCTRL, U_N);
    REQUIRE(m.row_blank(EDIT_Y));
    m.program({"10 PRINT 3"});
    m.save_as("GW:/THIRD");
    m.type("0");
    CHECK(m.erows_are({"10 PRINT 30"}));

    m.with(U_LALT, U_W); // the Window menu: SAVED.BAS is the first
    m.find("1. SAVED.BAS", 2, 5000);
    m.find("3. THIRD.BAS", 2, 5000);
    m.frame("window-menu");
    m.key(0x1E); // 1
    CHECK(m.wait([&] { return front_title(m) == "SAVED.BAS"; }, 3000));
    CHECK(m.erows_are({"10 PRINT 1"}));
    m.command_clear();
    m.with(U_LCTRL, U_F4);
    REQUIRE(m.until("basic: closed SAVED.BAS\r\n", 5000));
    CHECK(!m.said("basic: save "));

    CHECK(m.wait([&] { return front_title(m) == "THIRD.BAS"; }, 3000));
    m.with(U_LCTRL, U_F4);
    const unsigned q = m.find("The program has changed", 0, 5000);
    CHECK(m.row_has(q + 1, "Save THIRD.BAS?"));
    m.frame("save-question");
    m.key(U_ESC);
    REQUIRE(m.until("basic: save THIRD.BAS? cancel\r\n", 5000));
    CHECK(!m.said("basic: closed THIRD.BAS"));
    CHECK(m.erows_are({"10 PRINT 30"}));

    m.command_clear();
    m.with(U_LALT, U_X);
    m.find("Save Untitled?", 0, 5000);
    m.key(U_N);
    REQUIRE(m.until("basic: save Untitled? no\r\n", 5000));
    m.find("Save THIRD.BAS?", 0, 5000);
    m.key(U_ESC);
    REQUIRE(m.until("basic: save THIRD.BAS? cancel\r\n", 5000));
    m.idle(); // (all Cancel does done, nothing to come)
    m.out += m.rig.take_output();
    CHECK(!main_screen::at_prompt(m)); // ((oobasic#29) the main screen's shell's prompt, not COM1's)
    CHECK(m.row_has(0, BASIC_TITLE));
    CHECK(m.erows_are({"10 PRINT 30"}));

    m.command_clear();
    m.with(U_LALT, U_X);
    m.find("Save Untitled?", 0, 5000);
    m.key(U_N);
    m.find("Save THIRD.BAS?", 0, 5000);
    m.key(U_Y);
    REQUIRE(m.until("basic: saved GW:/THIRD.BAS (", 10000));
    REQUIRE(main_screen::shell_prompt(m, 10000));
    const std::vector<uint8_t> got = m.volume_file("GWV.IMG", "THIRD.BAS");
    CHECK(std::string(got.begin(), got.end()) == "10 PRINT 30\r\n");
}

// 38. The Window menu's list and More windows: ten windows, each with a line of its own. With nine, the menu lists
// them "1." to "9." and has no More windows; with the tenth, More windows. "3" brings the third to the front; More
// windows... lists all ten, the third chosen at first; the tenth chosen there comes to the front. Close all asks about
// each (every one has a line typed): No to each, and one untitled window is left.
// Guards the slots found by their command and filled in order, More windows shown only past nine, and the dialog's
// list in the same order.
TEST(the_window_menu_lists_the_windows_and_more_windows_lists_them_all)
{
    Ide m;
    m.start();
    for (int i = 1; i <= 10; ++i)
    {
        if (i > 1)
        {
            m.with(U_LCTRL, U_N);
            REQUIRE(m.row_blank(EDIT_Y));
        }
        m.program({"10 REM W" + std::to_string(i)});
        if (i == 9)
        {
            m.with(U_LALT, U_W);
            const unsigned last = m.find("9. Untitled", 2, 5000);
            m.settle();
            CHECK(m.row(last + 1).find("MORE WINDOWS") == std::string::npos);
            CHECK(m.find("1. Untitled", 2, 5000) < last);
            m.key(U_ESC);
        }
    }
    m.with(U_LALT, U_W);
    const unsigned more = m.find("More windows...", 2, 5000);
    CHECK(m.row(more - 1).find("9. UNTITLED") != std::string::npos);
    m.frame("window-menu-ten");
    m.key(0x20); // 3
    CHECK(m.erows_are({"10 REM W3"}));

    m.with(U_LALT, U_W);
    m.find("More windows...", 2, 5000);
    m.key(U_O); // (its letter: M is Compare's)
    // The dialog's title (not the menu's "More windows...", which may still be up; the status bar's row may say
    // "windows" too), and its list filled: the list is filled after the dialog is drawn, and a key that comes before
    // goes to the empty list. Then the screen still.
    const bool box = m.wait([&] {
        for (unsigned y = 2; y < ROWS - 1; ++y)
        {
            const std::string r = m.row(y);
            const size_t at = r.find("WINDOWS");
            if (at != std::string::npos && r.find("MORE WINDOWS") == std::string::npos)
                return y + 3 < ROWS && m.row(y + 3).find("UNTITLED", at > 10 ? at - 10 : 0) != std::string::npos;
        }
        return false;
    });
    if (!box)
        m.dump();
    REQUIRE(box);
    m.calm();
    m.frame("more-windows");
    for (int i = 0; i < 7; ++i) // from the third to the tenth
        m.key(U_DOWN);
    m.key(U_ENTER);
    CHECK(m.erows_are({"10 REM W10"}));

    m.command_clear();
    m.with(U_LALT, U_W);
    m.find("Close all", 2, 5000);
    m.key(U_C);
    for (int i = 0; i < 10; ++i)
    {
        m.find("The program has changed", 0, 5000);
        m.key(U_N);
        REQUIRE(m.until("basic: save Untitled? no\r\n", 5000));
    }
    for (int i = 0; i < 10; ++i)
        REQUIRE(m.until("basic: closed Untitled\r\n", 10000));
    CHECK(m.row_blank(EDIT_Y));
    CHECK(m.row_has(2, "Untitled"));
    m.with(U_LALT, U_W);
    const unsigned one = m.find("1. Untitled", 2, 5000);
    m.settle();
    CHECK(m.row(one + 1).find("2. UNTITLED") == std::string::npos);
    m.key(U_ESC);
}

// 39. A program runs in its own file's folder: a program makes the folder GW:/SUB, DATA.TXT in it, and READ.BAS beside
// it, which opens DATA.TXT by its name alone and prints what it read. Basic started again as BASIC GW:/SUB/READ.BAS
// (no dialog has moved the current folder, the shell's): F5 runs READ.BAS in GW:/SUB, and it prints what DATA.TXT
// holds. An untitled program then runs in the current folder, the shell's, as before READ.BAS ran. The IDE said each
// run's folder on COM1. Guards the move to the program's folder for the run, and the move back.
TEST(a_program_runs_in_its_own_files_folder)
{
    Ide m;
    command(m, "MOUNT GW: GWV.IMG");
    REQUIRE(prompt(m, 10000));
    m.start();
    m.program({"10 MKDIR \"GW:/SUB\"", "20 OPEN \"O\",#1,\"GW:/SUB/DATA.TXT\": PRINT #1,\"BESIDE\": CLOSE",
               "30 OPEN \"O\",#1,\"GW:/SUB/READ.BAS\": Q$=CHR$(34)",
               "40 PRINT #1,\"10 OPEN \";Q$;\"I\";Q$;\",#1,\";Q$;\"DATA.TXT\";Q$;",
               "50 PRINT #1,\": INPUT #1,A$: CLOSE: PRINT \";Q$;\"GOT \";Q$;\";A$\": CLOSE"});
    m.run_to_key();
    CHECK(m.back().find("end 0 ") != std::string::npos);
    const std::string cwd = upper(said_line(m, "basic: in "));
    CHECK(!cwd.empty());
    CHECK(cwd != "GW:/SUB");
    m.with(U_LALT, U_X);
    m.find("The program has changed", 0, 5000);
    m.key(U_N);
    REQUIRE(main_screen::shell_prompt(m, 10000));

    m.command_clear();
    main_screen::shell_command(m, "BASIC GW:/SUB/READ.BAS");
    REQUIRE(m.until("basic: opened GW:/SUB/READ.BAS (", 10000));
    CHECK(m.erows_are({"10 OPEN \"I\",#1,\"DATA.TXT\": INPUT #1,A$: CLOSE: PRINT \"GOT \";A$"}));
    const int press = m.run_to_key();
    bool got = false;
    for (int y = 0; y < press; ++y)
        got = got || m.row(static_cast<unsigned>(y)).find("GOT BESIDE") != std::string::npos;
    if (!got)
        m.dump();
    CHECK(got);
    const std::string res = m.back();
    CHECK(res.find("end 0 ") != std::string::npos);
    if (res.find("end 0 ") == std::string::npos)
        std::printf("  %s\n", res.c_str());
    CHECK(upper(said_line(m, "basic: in ")) == "GW:/SUB");

    m.with(U_LCTRL, U_N); // an untitled program: in the shell's folder, as before
    REQUIRE(m.row_blank(EDIT_Y));
    m.program({"10 PRINT 1"});
    m.run_to_key();
    m.back();
    const std::string after = upper(said_line(m, "basic: in "));
    CHECK(after == cwd);
    if (after != cwd)
        std::printf("  the untitled program ran in %s, not %s\n", after.c_str(), cwd.c_str());
}

// 40. BASIC A.BAS B.BAS opens each in a window of its own, the last in front; Open of a program open already brings
// its window to the front, read from nothing, and the status bar names its whole path. Guards the command line's
// words, and Open not making a second window for one file.
TEST(basic_opens_each_file_named_and_open_brings_an_open_one_to_the_front)
{
    Ide m;
    command(m, "MOUNT GW: GWV.IMG");
    REQUIRE(prompt(m, 10000));
    m.start();
    m.program({"10 PRINT \"A\""});
    m.save_as("GW:/CMDA");
    m.with(U_LCTRL, U_N);
    REQUIRE(m.row_blank(EDIT_Y));
    m.program({"10 PRINT \"B\""});
    m.save_as("GW:/CMDB");
    m.command_clear();
    m.with(U_LALT, U_X);
    REQUIRE(main_screen::shell_prompt(m, 10000));

    m.command_clear();
    main_screen::shell_command(m, "BASIC GW:/CMDA.BAS GW:/CMDB.BAS");
    REQUIRE(m.until("basic: opened GW:/CMDA.BAS (", 10000));
    REQUIRE(m.until("basic: opened GW:/CMDB.BAS (", 10000));
    CHECK(m.wait([&] { return front_title(m) == "CMDB.BAS"; }, 5000));
    CHECK(m.erows_are({"10 PRINT \"B\""}));
    CHECK(m.status_has("Opened GW:/CMDB.BAS"));
    m.with(U_LALT, U_W);
    const unsigned b = m.find("2. CMDB.BAS", 2, 5000);
    m.settle();
    CHECK(m.row(b - 1).find("1. CMDA.BAS") != std::string::npos);
    CHECK(m.row(b + 1).find("3.") == std::string::npos);
    m.key(U_ESC);

    m.command_clear();
    m.with(U_LCTRL, U_O);
    m.find("Open", 0, 5000);
    m.name("GW:/CMDA.BAS");
    REQUIRE(m.until("basic: front GW:/CMDA.BAS\r\n", 10000));
    CHECK(!m.said("basic: opened"));
    CHECK(m.wait([&] { return front_title(m) == "CMDA.BAS"; }, 5000));
    CHECK(m.erows_are({"10 PRINT \"A\""}));
    CHECK(m.status_has("Open already: GW:/CMDA.BAS"));
    m.with(U_LALT, U_W);
    const unsigned b2 = m.find("2. CMDB.BAS", 2, 5000);
    m.settle();
    CHECK(m.row(b2 + 1).find("3.") == std::string::npos);
    m.key(U_ESC);

    m.command_clear();
    m.with(U_LALT, U_X);
    CHECK(main_screen::shell_prompt(m, 10000));
}

namespace
{
    constexpr uint8_t U_D = 0x07, U_L = 0x0F, U_M = 0x10, U_T = 0x17, U_1 = 0x1E, U_2 = 0x1F, U_8 = 0x25;
    const std::string OPTIONS_TXT = "SYSTEM:/System/Commands/BASIC.APP/OPTIONS.TXT";

    /// A colour scheme as the IDE shows it: the attributes of the program window's left frame and of a blank cell of
    /// its text (D-Flat's EDITBOX colours, config.c: Color's frame is light grey on blue, Mono's light grey on black
    /// and Reverse's black on light grey; the text black on light grey in Color and Reverse, light grey on black in
    /// Mono).
    struct Scheme
    {
        uint8_t frame, text;
        bool operator==(const Scheme &o) const { return frame == o.frame && text == o.text; }
    };
    constexpr Scheme COLOR{0x17, 0x70}, MONO{0x07, 0x07}, REVERSE{0x70, 0x70};

    Scheme scheme(Ide &m) { return {m.attr(EDIT_X - 1, EDIT_Y + 4), m.attr(EDIT_X + 30, EDIT_Y + 4)}; }
    /// The IDE drawn in `want` within a moment; the attributes said if not.
    bool scheme_is(Ide &m, Scheme want, const char *name)
    {
        const bool got = m.wait([&] { return scheme(m) == want; }, 5000);
        if (!got)
        {
            const Scheme s = scheme(m);
            std::printf("  not %s: the frame %02X, the text %02X\n", name, s.frame, s.text);
            m.dump();
        }
        return got;
    }
    /// Options, Display...: the dialog up, then `letter` (Alt and Co~lor's L, ~Mono's M or ~Reverse's R) and Enter.
    void display(Ide &m, uint8_t letter, const char *frame_name = nullptr)
    {
        m.with(U_LALT, U_O);
        m.find("Display...", 2, 5000);
        m.key(U_D);
        m.find("Colors", 2, 5000);
        m.settle();
        m.with(U_LALT, letter);
        if (frame_name)
            m.frame(frame_name);
        m.key(U_ENTER);
        m.settle();
    }
    /// Options, Tabs, and the step `digit` (2, 4, 6 or 8's key).
    void tabs(Ide &m, uint8_t digit)
    {
        m.with(U_LALT, U_O);
        m.find("Save options", 2, 5000);
        m.key(U_T);
        m.find("Every 8 columns", 2, 5000);
        m.key(digit);
        m.settle();
    }
    /// "1" typed on the program's row y (an empty one), then Tab: the cursor's column within the text, from 0.
    unsigned tab_after_1(Ide &m, unsigned y)
    {
        m.type("1");
        REQUIRE(m.cursor_at(EDIT_X + 1, y));
        m.key(U_TAB);
        m.wait([&] { return m.cursor().first != EDIT_X + 1; }, 2000);
        m.settle();
        return m.cursor().first - EDIT_X;
    }
    /// Alt+X, No to each question whether to save, and the shell's prompt back.
    void quit(Ide &m)
    {
        m.command_clear();
        m.with(U_LALT, U_X);
        for (;;)
        {
            bool asked = false;
            REQUIRE(m.wait([&] {
                m.out += m.rig.take_output();
                for (const std::string &r : m.rows())
                    asked = asked || r.find("THE PROGRAM HAS CHANGED") != std::string::npos;
                return asked || main_screen::at_prompt(m);
            }, 10000));
            if (!asked)
                break;
            m.key(U_N); // (and the screen as it now is, drawn: the next window's question, or the shell's prompt)
            REQUIRE(m.until("? no\r\n", 5000));
            m.command_clear();
        }
        REQUIRE(main_screen::shell_prompt(m, 10000));
    }
} // namespace

// (OODOS 2.15, oodos#229) Basic in a folder deeper than 255 characters: its dialog goes into it a folder at a time and
// lists it, Open takes a program there by its whole path, a run is in its folder, and Save as writes another there.
// To OODOS 2.14 (D-Flat's MAXPATH 128) Basic lost the current folder there. A whole path past 511 is refused with a
// message, never cut short. The folders are made from COM1's shell (its prompt there one line, however long).
TEST(basic_opens_lists_runs_and_saves_in_a_folder_whose_path_passes_255_characters_and_refuses_one_past_511)
{
    Ide m;
    // The debug channel sends a line longer than 127 characters in pieces, each a line of its own on COM1: "\r\n",
    // the channel's marker (ESC _ ... ESC \\) and "I " before the next. A long path is looked for with them joined,
    // what is between two pieces taken out.
    const auto joined = [](const std::string &o) {
        std::string j;
        for (size_t i = 0; i < o.size();)
        {
            if (o.compare(i, 2, "\r\n") == 0)
            {
                size_t k = i + 2;
                if (o.compare(k, 2, "\x1b_") == 0)
                {
                    const size_t e = o.find("\x1b\\", k + 2);
                    k = e == std::string::npos ? k : e + 2;
                }
                if (o.compare(k, 2, "I ") == 0)
                {
                    i = k + 2;
                    continue;
                }
            }
            j += o[i++];
        }
        return j;
    };
    const auto until_joined = [&](const std::string &text) {
        const bool got = m.wait([&] {
            m.out += m.rig.take_output();
            return joined(m.out).find(text) != std::string::npos;
        }, 10000);
        if (!got)
            std::printf("  no \"%s\" on COM1, its pieces joined:\n%s\n", text.c_str(), joined(m.out).c_str());
        return got;
    };
    auto level = [](unsigned i) {
        const std::string n = "Level" + std::to_string(i) + "_";
        return n + std::string(60 - n.size(), 'x');
    };
    // SYSTEM:/T and eight levels of 60-character names: the fifth is 314 characters, the eighth 497.
    std::string at = "SYSTEM:/T", deep;
    command(m, "MKDIR " + at);
    REQUIRE(prompt(m, 10000));
    command(m, "CD " + at);
    REQUIRE(m.until(at + "> ", 10000));
    for (unsigned i = 1; i <= 8; ++i)
    {
        command(m, "MKDIR " + level(i));
        REQUIRE(m.until(at + "> ", 10000));
        at += "/" + level(i);
        command(m, "CD " + level(i));
        REQUIRE(m.until(at + "> ", 10000));
        if (i == 5)
        {
            deep = at;
            command(m, "ECHO 10 PRINT 6*7 > A.BAS");
            REQUIRE(m.until(at + "> ", 10000));
        }
    }
    REQUIRE(deep.size() > 255);
    const std::string rel = deep.substr(8);

    // File, Open: into T and its five levels by their names, A.BAS listed there, then opened by its name.
    m.start();
    m.with(U_LCTRL, U_O);
    m.find("Open", 0, 5000);
    m.name("T");
    for (unsigned i = 1; i <= 5; ++i)
        m.name(level(i));
    m.find("A.BAS", 0, 5000);
    m.command_clear();
    m.name("A.BAS");
    REQUIRE(until_joined("basic: opened " + deep + "/A.BAS ("));
    // F5: the run in the program's folder.
    m.run_to_key();
    CHECK(m.back().find("end 0 ") != std::string::npos);
    {
        const std::string in = "basic: in " + deep, j = joined(m.out);
        const size_t p = j.rfind(in);
        REQUIRE(p != std::string::npos);
        // The folder whole, no more of a name after it: its line's end, or the next line ("basic: run") joined on.
        CHECK((j.compare(p + in.size(), 2, "\r\n") == 0 || j.compare(p + in.size(), 10, "basic: run") == 0));
    }
    // File, Save as, B: written there.
    m.command_clear();
    m.with(U_LALT, U_F);
    m.key(U_A);
    m.find("Save as", 0, 5000);
    m.name("B");
    REQUIRE(until_joined("basic: saved " + deep + "/B.BAS ("));

    // Save as again, three levels further down (497 characters): a name of 14 there would make 512 characters,
    // refused and said; one of 13 makes 511, written.
    const std::string name14 = "C" + std::string(9, 'c') + ".BAS", name13 = "D" + std::string(8, 'd') + ".BAS";
    REQUIRE(at.size() + 1 + name14.size() == 512);
    REQUIRE(at.size() + 1 + name13.size() == 511);
    m.with(U_LALT, U_F);
    m.key(U_A);
    m.find("Save as", 0, 5000);
    for (unsigned i = 6; i <= 8; ++i)
        m.name(level(i));
    m.name(name14);
    m.find("The path would be longer than", 0, 5000);
    m.key(U_ENTER);
    m.command_clear();
    m.with(U_LALT, U_F);
    m.key(U_A);
    m.find("Save as", 0, 5000);
    m.name(name13);
    REQUIRE(until_joined("basic: saved " + at + "/" + name13 + " ("));
    quit(m);

    const std::vector<uint8_t> b = m.volume_file("SYSTEM.OOF", rel + "/B.BAS");
    CHECK(std::string(b.begin(), b.end()).find("10 PRINT 6*7") != std::string::npos);
    CHECK(m.volume_file("SYSTEM.OOF", at.substr(8) + "/" + name14).empty());
    const std::vector<uint8_t> d = m.volume_file("SYSTEM.OOF", at.substr(8) + "/" + name13);
    CHECK(std::string(d.begin(), d.end()).find("10 PRINT 6*7") != std::string::npos);
}

// (oodos#229, R229-2) A path from the current volume's root named on BASIC's command line ("/ROOT.BAS", from a
// folder of the volume) is made whole as SYSTEM:/ROOT.BAS, its window's file by that name, not SYSTEM://ROOT.BAS.
TEST(basic_makes_a_path_from_the_volumes_root_whole_with_one_slash)
{
    Ide m;
    command(m, "ECHO 10 PRINT 1 > SYSTEM:/ROOT.BAS");
    REQUIRE(prompt(m, 10000));
    command(m, "MKDIR SYSTEM:/SUBDIR");
    REQUIRE(prompt(m, 10000));
    REQUIRE(main_screen::shell_prompt(m, 10000));
    main_screen::shell_command(m, "CD SYSTEM:/SUBDIR");
    REQUIRE(main_screen::shell_prompt(m, 10000));
    m.command_clear();
    main_screen::shell_command(m, "BASIC /ROOT.BAS");
    REQUIRE(m.until("basic: opened SYSTEM:/ROOT.BAS (", 10000));
    CHECK(m.erows_are({"10 PRINT 1"}));
    quit(m);
}

// (oodos#238) A name whose folder isn't there: said, "That folder can't be found:" and the folder as typed, in place
// of "That file can't be opened" from BASIC's command line; in Save As (D-Flat's dialog) said and the dialog kept,
// the name in its field. Never taken as a name in the current folder: nothing written.
TEST(basic_says_a_folder_that_cant_be_found_from_its_command_line_and_its_save_as_and_writes_nothing)
{
    Ide m;
    const auto box_gone = [&] {
        return m.wait([&] {
            for (const std::string &r : m.rows())
                if (r.find("THAT FOLDER CAN'T BE FOUND:") != std::string::npos)
                    return false;
            return true;
        }, 5000);
    };
    REQUIRE(main_screen::shell_prompt(m, 10000));
    m.command_clear();
    main_screen::shell_command(m, "BASIC Nosuch/Gone_A.BAS");
    REQUIRE(m.until("basic: at text=", 10000));
    unsigned y = m.find("That folder can't be found:", 0, 10000);
    CHECK(m.row_has(y + 1, "Nosuch"));
    for (const std::string &r : m.rows())
        CHECK(r.find("THAT FILE CAN'T BE OPENED") == std::string::npos);
    m.key(U_ENTER);
    REQUIRE(box_gone());

    // File, Save as: Nosuch/Gone_B.BAS.
    m.command_clear();
    m.with(U_LALT, U_F);
    m.key(U_A);
    const unsigned top = m.find("Save as", 0, 5000);
    m.name("Nosuch/Gone_B.BAS");
    y = m.find("That folder can't be found:", 0, 5000);
    CHECK(m.row_has(y + 1, "Nosuch"));
    m.key(U_ENTER);
    REQUIRE(box_gone());
    CHECK(m.row_has(m.find("Filename:", top), "Nosuch/Gone_B.BAS"));
    m.key(U_ESC);
    quit(m);

    CHECK(m.volume_file("SYSTEM.OOF", "Gone_A.BAS").empty());
    CHECK(m.volume_file("SYSTEM.OOF", "Gone_B.BAS").empty());
}

// 41. Options, Display...: D-Flat's dialog, its three colour schemes, and no Snowy box (CGA's, which means nothing on
// the OO-2). The IDE starts in Color (no OPTIONS.TXT); Mono, Reverse, then Color again, each read in the program
// window's frame and text. Guards the dialog reaching D-Flat and the windows taking the scheme, and our status bar
// painted again after D-Flat makes it anew.
TEST(display_chooses_each_of_the_three_colour_schemes)
{
    Ide m;
    m.start();
    CHECK(!m.said("basic: options from"));
    CHECK(scheme_is(m, COLOR, "Color at the start"));
    m.frame("scheme-color");

    m.with(U_LALT, U_O);
    const unsigned d = m.find("Display...", 2, 5000);
    CHECK(m.row_has(d + 1, "Insert"));
    CHECK(m.row_has(d + 2, "Tabs (4)"));
    CHECK(m.row_has(d + 4, "Save options"));
    m.frame("options-menu");
    m.key(U_D);
    const unsigned c = m.find("Colors", 2, 5000);
    m.settle();
    CHECK(m.row_has(c + 1, "Color"));
    CHECK(m.row_has(c + 2, "Mono"));
    CHECK(m.row_has(c + 3, "Reverse"));
    for (const std::string &r : m.rows())
        CHECK(r.find("SNOWY") == std::string::npos);
    m.frame("display-dialog");
    m.key(U_ESC);
    m.settle();
    CHECK(scheme_is(m, COLOR, "Color after Esc"));

    display(m, U_M);
    CHECK(scheme_is(m, MONO, "Mono"));
    CHECK(m.status_has("Line -  Col 1"));
    m.frame("scheme-mono");
    display(m, U_R);
    CHECK(scheme_is(m, REVERSE, "Reverse"));
    m.frame("scheme-reverse");
    display(m, U_L);
    CHECK(scheme_is(m, COLOR, "Color again"));
    m.program({"10 PRINT 1"});
    CHECK(m.status_has("Line 10  Col 11"));
}

// 42. Options, Tabs: the Tab key's step, by the cursor's column after "1" and Tab on an empty line: 4 at the start,
// then 2, then 8; the menu's title shows the step. Guards the cascaded menu's commands setting D-Flat's step.
TEST(tabs_set_the_tab_keys_step)
{
    Ide m;
    m.start();
    CHECK(tab_after_1(m, EDIT_Y) == 4);
    m.key(U_ENTER);
    tabs(m, U_2);
    CHECK(tab_after_1(m, EDIT_Y + 1) == 2);
    m.key(U_ENTER);
    m.with(U_LALT, U_O);
    m.find("Tabs (2)", 2, 5000);
    m.key(U_T);
    m.find("Every 8 columns", 2, 5000);
    m.settle();
    m.frame("tabs-menu");
    m.key(U_8);
    m.settle();
    CHECK(tab_after_1(m, EDIT_Y + 2) == 8);
    m.with(U_LALT, U_O);
    m.find("Tabs (8)", 2, 5000);
    m.key(U_ESC);
}

// 43. Options, Save options: Mono, overtype, tabs every 8, Auto numbers on and Renumber's step 5 (by a Renumber),
// saved; OPTIONS.TXT's bytes in the bundle, by oofs, are the six lines (FONT= empty: the console's), each ended by CR LF. Basic started again
// with them: Mono, OVER on the status bar, Enter after a numbered line giving the next number by 5, and Tab moving to
// column 8. Guards the file written whole, in the design's form, and read back at the start before the window is
// drawn.
TEST(save_options_writes_options_txt_and_basic_starts_again_with_them)
{
    Ide m;
    m.start();
    m.program({"10 PRINT 1", "20 PRINT 2"});
    m.renumber("10", "", "5");
    CHECK(m.erows_are({"10 PRINT 1", "15 PRINT 2"}));
    display(m, U_M);
    REQUIRE(scheme_is(m, MONO, "Mono"));
    tabs(m, U_8);
    m.with(U_LALT, U_R);
    m.find("Auto numbers", 2, 5000);
    m.key(U_A);
    CHECK(m.status_has("Auto numbers on"));
    m.key(U_INS);
    CHECK(m.status_has("OVER"));

    m.command_clear();
    m.with(U_LALT, U_O);
    m.find("Save options", 2, 5000);
    m.key(U_S);
    REQUIRE(m.until("basic: options saved " + OPTIONS_TXT + " (", 10000));
    CHECK(m.status_has("Options saved"));
    m.frame("options-saved");
    quit(m);
    const std::vector<uint8_t> got = m.volume_file("SYSTEM.OOF", "System/Commands/BASIC.APP/OPTIONS.TXT");
    const std::string want = "COLORS=MONO\r\nFONT=\r\nINSERT=0\r\nTABS=8\r\nAUTONUMBERS=1\r\nSTEP=5\r\n";
    CHECK(std::string(got.begin(), got.end()) == want);
    if (std::string(got.begin(), got.end()) != want)
        std::printf("  OPTIONS.TXT: \"%s\"\n", std::string(got.begin(), got.end()).c_str());

    m.command_clear();
    m.start();
    CHECK(m.said("basic: options from " + OPTIONS_TXT + " ("));
    CHECK(scheme_is(m, MONO, "Mono, started again"));
    CHECK(m.status_has("OVER"));
    m.frame("started-again");
    m.key(U_INS); // (insert: overtype's Tab moves only over text there)
    m.type("10 PRINT 1\r");
    CHECK(m.erows_are({"10 PRINT 1", "15"}));
    m.key(U_TAB);
    CHECK(m.cursor_at(EDIT_X + 8, EDIT_Y + 1));
    m.with(U_LALT, U_O);
    m.find("Tabs (8)", 2, 5000);
    m.key(U_ESC);
}

// 44. OPTIONS.TXT with names Basic doesn't know, a line with no "=", a value out of range and one in lower case with
// blanks round it, written by a program run from Basic: started again, Basic takes what it knows (Reverse, tabs every
// 2), passes over the rest, and keeps the defaults for the names that are missing or wrong (insert). Then the file
// removed (KILL): started again, nothing read, and every default (Color, tabs every 4). Guards a later Basic's file
// read by this one, and a missing file being the defaults.
TEST(options_txt_with_unknown_names_and_a_missing_file)
{
    Ide m;
    m.start();
    CHECK(!m.said("basic: options from"));
    m.program({"10 OPEN \"O\",#1,\"" + OPTIONS_TXT + "\"", "20 PRINT #1,\"FUTURE=7\": PRINT #1,\"COLORS=REVERSE\"",
               "30 PRINT #1,\"NO EQUALS HERE\": PRINT #1,\"TABS=5\"",
               "40 PRINT #1,\" tabs = 2 \": PRINT #1,\"INSERT=X\"", "50 PRINT #1,\"=\": CLOSE"});
    m.run_to_key();
    CHECK(m.back().find("end 0 ") != std::string::npos);
    quit(m);

    m.command_clear();
    m.start();
    CHECK(m.said("basic: options from " + OPTIONS_TXT + " ("));
    CHECK(scheme_is(m, REVERSE, "Reverse, from the file"));
    CHECK(m.status().find("OVER") == std::string::npos);
    CHECK(tab_after_1(m, EDIT_Y) == 2);
    m.frame("options-unknown");
    m.with(U_LCTRL, U_N);
    REQUIRE(m.row_blank(EDIT_Y));
    m.program({"10 KILL \"" + OPTIONS_TXT + "\""});
    m.run_to_key();
    CHECK(m.back().find("end 0 ") != std::string::npos);
    quit(m);

    m.command_clear();
    m.start();
    CHECK(!m.said("basic: options from"));
    CHECK(scheme_is(m, COLOR, "Color, with no file"));
    CHECK(tab_after_1(m, EDIT_Y) == 4);
}

// 44a. (OODOS 2.15, oobasic#35) Basic's bundle is the one it was run from, by argv[0] (PROC_PATH: a bundle's
// COMMAND.816), wherever the current folder is. A copy of BASIC.APP in a folder whose path is longer than the 54
// characters Basic's help used to allow. The system's Basic run by its full path from that folder, which holds the
// copy: its options saved, and its RUN.BAS written, in the system's bundle, none in the copy's. Then the system's
// BASIC.HLP deleted, and the copy run by its full path from SYSTEM:/, which holds no BASIC.APP: no options read (the
// system's are its own), its help read from its own bundle, and its options and RUN.BAS written there. Then BASIC
// typed in the copy's folder, the usual way: the shell runs the copy there, and it reads the copy's options. Guards
// Basic guessing its bundle (the current folder's BASIC.APP, else the system's), which goes wrong both ways, and the
// help's old limit on its path.
TEST(basic_finds_its_own_bundle_when_run_by_a_path_from_another_folder)
{
    const std::string SYS = "SYSTEM:/System/Commands/BASIC.APP", DIR = "SYSTEM:/MyOwnPrograms/ToTryOutForAWhileFromHere",
                      COPY = DIR + "/BASIC.APP";
    const auto up_by = [](Ide &m, const std::string &line) {
        main_screen::shell_command(m, line);
        REQUIRE(m.until("basic: at text=", 10000));
        REQUIRE(m.row_has(0, BASIC_TITLE, 10000));
    };
    const auto save_options_in = [](Ide &m, const std::string &bundle) {
        m.command_clear();
        m.with(U_LALT, U_O);
        m.find("Save options", 2, 5000);
        m.key(U_S);
        REQUIRE(m.until("basic: options saved ", 10000));
        REQUIRE(m.until(" bytes)\r\n", 5000)); // (the line whole)
        const std::string at = upper(said_line(m, "basic: options saved "));
        CHECK(at.rfind(upper(bundle) + "/OPTIONS.TXT (", 0) == 0);
        if (at.rfind(upper(bundle) + "/OPTIONS.TXT (", 0) != 0)
            std::printf("  options saved in %s, not %s\n", at.c_str(), bundle.c_str());
    };
    const auto run_one = [](Ide &m) {
        m.program({"10 PRINT 1"});
        m.run_to_key();
        CHECK(m.back().find("end 0 ") != std::string::npos);
    };
    Ide m;
    REQUIRE(COPY.size() > 54);
    command(m, "MKDIR SYSTEM:/MyOwnPrograms");
    REQUIRE(prompt(m, 10000));
    command(m, "MKDIR " + DIR);
    REQUIRE(prompt(m, 10000));
    command(m, "COPY " + SYS + " " + COPY);
    REQUIRE(prompt(m, 30000));
    REQUIRE(!m.volume_file("SYSTEM.OOF", COPY.substr(8) + "/BASIC.HLP").empty());
    main_screen::shell_line(m, "CD " + DIR);

    // The system's Basic by its full path, from the folder that holds the copy.
    up_by(m, SYS);
    CHECK(!m.said("basic: options from"));
    m.key(U_INS);
    CHECK(m.status_has("OVER"));
    save_options_in(m, SYS);
    run_one(m);
    quit(m);
    CHECK(!m.volume_file("SYSTEM.OOF", SYS.substr(8) + "/OPTIONS.TXT").empty());
    CHECK(!m.volume_file("SYSTEM.OOF", SYS.substr(8) + "/RUN.BAS").empty());
    CHECK(m.volume_file("SYSTEM.OOF", COPY.substr(8) + "/OPTIONS.TXT").empty());
    CHECK(m.volume_file("SYSTEM.OOF", COPY.substr(8) + "/RUN.BAS").empty());

    // The copy by its full path, from SYSTEM:/, the system's help gone.
    command(m, "DELETE " + SYS + "/BASIC.HLP");
    REQUIRE(prompt(m, 10000));
    main_screen::shell_line(m, "CD SYSTEM:/");
    up_by(m, COPY);
    CHECK(!m.said("basic: options from"));
    CHECK(m.status().find("OVER") == std::string::npos);
    m.key(U_F1);
    m.find("OOBASIC IDE help: contents", 0, 20000);
    m.key(U_ESC);
    CHECK(m.row_has(0, BASIC_TITLE));
    save_options_in(m, COPY);
    run_one(m);
    quit(m);
    CHECK(!m.volume_file("SYSTEM.OOF", COPY.substr(8) + "/OPTIONS.TXT").empty());
    CHECK(!m.volume_file("SYSTEM.OOF", COPY.substr(8) + "/RUN.BAS").empty());

    // BASIC typed in the copy's folder: the copy, with its options.
    main_screen::shell_line(m, "CD " + DIR);
    m.command_clear();
    up_by(m, "BASIC");
    const std::string from = upper(said_line(m, "basic: options from "));
    CHECK(from.rfind(upper(COPY) + "/OPTIONS.TXT (", 0) == 0);
    if (from.rfind(upper(COPY) + "/OPTIONS.TXT (", 0) != 0)
        std::printf("  options read from \"%s\", not %s's\n", from.c_str(), COPY.c_str());
}

// The OODOS shell (docs/basic-ide-2.8.md, section 2, milestone 3).

namespace
{
    /// File, OODOS shell, and the shell's prompt (after Basic's "Type EXIT" line). The machine's milliseconds from the
    /// item chosen to the prompt, printed.
    void shell_in(Ide &m)
    {
        m.command_clear();
        m.with(U_LALT, U_F);
        m.find("OODOS shell", 2, 5000);
        const unsigned long t = m.now();
        m.key(U_D);
        REQUIRE(m.until("basic: shell\r\n", 5000));
        // ((oobasic#29) the shell's lines, and Basic's before it, on the main screen: its terminal's, from OODOS 2.13)
        m.find("Type EXIT to return to Basic.", 0, 10000);
        REQUIRE(main_screen::shell_prompt(m, 30000));
        std::printf("  OODOS shell chosen to the shell's prompt: %lu ms of the machine's\n", m.now() - t);
    }
    /// `line` typed at the shell's prompt (EXIT, EXIT 7...), and Basic back: its title, its COM1 line for the shell's
    /// end, and its times (printed). That line, after "basic: shell ".
    std::string shell_out(Ide &m, const std::string &line = "EXIT")
    {
        const unsigned long t = m.now();
        m.type(line + "\r");
        REQUIRE(m.until("basic: screen given up in ", 30000));
        REQUIRE(m.until("\r\n"));
        REQUIRE(m.until("basic: shell ", 5000));
        REQUIRE(m.until("\r\n"));
        REQUIRE(m.row_has(0, BASIC_TITLE, 10000));
        std::printf("  %s typed to Basic's screen back: %lu ms of the machine's\n", line.c_str(), m.now() - t);
        std::printf("  basic: screen given up in %s\n", said_line(m, "basic: screen given up in ").c_str());
        return said_line(m, "basic: shell ");
    }
    /// A command typed at the shell's prompt, and the next prompt.
    void at_shell(Ide &m, const std::string &line)
    {
        main_screen::shell_line(m, line);
    }
    /// The status bar's changed mark ("* " before "Line") shown, or not, within a moment.
    bool marked(Ide &m, bool want)
    {
        const bool got = m.wait([&] { return (m.status().find("* LINE") != std::string::npos) == want; }, 3000);
        if (!got)
            m.dump();
        return got;
    }
} // namespace

// 45. File, OODOS shell and back: two windows, one program saved then changed, one never saved; the shell's prompt,
// a command run there and its output; EXIT, and Basic back with the windows, their text, the active window's cursor,
// each changed mark and Undo as they were. Nothing was saved on the way (the never-saved program is asked about at
// Exit), and an unchanged file isn't asked about. Guards Basic keeping its state across the shell, rather than ending
// or reloading, and the shell being a working prompt. The round trip's times are printed, not checked.
TEST(the_oodos_shell_and_exit_come_back_to_the_windows_as_they_were)
{
    Ide m;
    command(m, "MOUNT GW: GWV.IMG");
    REQUIRE(prompt(m, 10000));
    m.start();
    m.program({"10 PRINT \"KEPT\"", "20 END"});
    m.save_as("GW:/KEEP");
    m.with(U_LCTRL, U_END);
    m.type("\r30 REM CHANGED");
    CHECK(m.erows_are({"10 PRINT \"KEPT\"", "20 END", "30 REM CHANGED"}));
    m.with(U_LCTRL, U_N);
    REQUIRE(m.row_blank(EDIT_Y));
    m.program({"10 PRINT \"NEVER SAVED\"", "20 PRINT 2"});
    m.key(U_UP);
    m.key(U_HOME);
    m.key(U_RIGHT);
    m.key(U_RIGHT);
    REQUIRE(m.cursor_at(EDIT_X + 2, EDIT_Y));
    m.frame("before-shell");

    shell_in(m);
    m.find("Type EXIT to return to Basic", 0, 5000);
    m.type("ECHO ROUND TRIP\r");
    CHECK(m.wait([&] {
        for (const std::string &r : m.rows())
            if (r.compare(0, 11, "ROUND TRIP ") == 0)
                return true;
        return false;
    }, 10000));
    REQUIRE(main_screen::shell_prompt(m, 30000));
    m.frame("in-shell");
    const std::string end = shell_out(m);
    CHECK(end == "code 0 how 0");
    CHECK(m.status_has("Back from the OODOS shell"));
    CHECK(!m.said("basic: changed"));
    CHECK(front_title(m) == "UNTITLED");
    CHECK(m.erows_are({"10 PRINT \"NEVER SAVED\"", "20 PRINT 2"}));
    CHECK(m.cursor_at(EDIT_X + 2, EDIT_Y));
    CHECK(marked(m, true));
    m.frame("after-shell");

    m.with(U_LALT, U_F6);
    CHECK(m.wait([&] { return front_title(m) == "KEEP.BAS"; }, 3000));
    CHECK(m.erows_are({"10 PRINT \"KEPT\"", "20 END", "30 REM CHANGED"}));
    CHECK(marked(m, true));
    for (int i = 0; i < 8 && m.erows(3)[2] != ""; ++i)
    {
        m.with(U_LCTRL, U_Z);
        m.settle();
    }
    CHECK(m.erows_are({"10 PRINT \"KEPT\"", "20 END", ""}));
    CHECK(!m.said("basic: saved"));
    quit(m);
}

// 46. The shell's end said: EXIT 7's code on the status bar and COM1, then Pause (Break) at the shell's prompt ending
// the shell alone, Basic back with its program both times. Guards Basic reading PROC_RUN's code and how, and Break
// ending only the shell.
TEST(the_shells_exit_code_and_pause_are_said_and_basic_stays)
{
    Ide m;
    m.start();
    m.program({"10 PRINT 1"});
    shell_in(m);
    CHECK(shell_out(m, "EXIT 7") == "code 7 how 0");
    CHECK(m.status_has("The shell ended with exit code 7"));
    CHECK(m.erows_are({"10 PRINT 1"}));

    shell_in(m); // (the shell asleep at its prompt: shell_in's key()'s calm())
    m.tap(U_PAUSE);
    REQUIRE(m.until("basic: shell ", 15000));
    REQUIRE(m.until("\r\n"));
    const std::string end = said_line(m, "basic: shell ");
    CHECK(end.find(" how 1") != std::string::npos);
    if (end.find(" how 1") == std::string::npos)
        std::printf("  basic: shell %s\n", end.c_str());
    REQUIRE(m.row_has(0, BASIC_TITLE, 10000));
    CHECK(m.status_has("The shell was ended by Break"));
    CHECK(m.erows_are({"10 PRINT 1"}));
    quit(m);
}

// 47. Files changed on the card while the shell ran. CHG.BAS, open in Basic, has NEW.BAS copied over it (COPY): back,
// CHG.BAS's window comes to the front and asks; Yes loads it again (one step: Ctrl+Z gives back Basic's text), not
// marked changed, and the window that was active is again. Then CHG.BAS written by ECHO and NEW.BAS deleted: No keeps
// CHG.BAS's text, marked changed; NEW.BAS's loss is said, its text kept and marked. The shell again: nothing asked
// twice. Save then writes Basic's text over the file (read back by oofs). Guards a program edited outside Basic being
// overwritten unasked by Basic's next Save, and Yes and No each doing what they say.
TEST(a_file_changed_in_the_shell_is_asked_about_yes_loads_it_no_keeps_the_text)
{
    Ide m;
    command(m, "MOUNT GW: GWV.IMG");
    REQUIRE(prompt(m, 10000));
    m.start();
    m.program({"10 PRINT \"ONE\""});
    m.save_as("GW:/CHG");
    m.with(U_LCTRL, U_N);
    REQUIRE(m.row_blank(EDIT_Y));
    m.program({"10 PRINT \"LONGER TWO\""});
    m.save_as("GW:/NEW");

    shell_in(m);
    at_shell(m, "COPY GW:/NEW.BAS GW:/CHG.BAS");
    m.type("EXIT\r");
    m.find("CHG.BAS was changed outside Basic", 0, 30000);
    CHECK(front_title(m) == "CHG.BAS");
    m.frame("changed-outside");
    m.key(U_Y);
    REQUIRE(m.until("basic: changed CHG.BAS? yes\r\n", 5000));
    REQUIRE(m.until("basic: loaded again GW:/CHG.BAS (", 5000));
    CHECK(m.said("basic: shell code 0 how 0\r\n")); // (said before the question)
    CHECK(m.wait([&] { return front_title(m) == "NEW.BAS"; }, 3000));
    CHECK(!m.said("basic: changed NEW.BAS"));
    CHECK(m.status_has("Back from the OODOS shell"));
    m.with(U_LALT, U_F6);
    CHECK(m.wait([&] { return front_title(m) == "CHG.BAS"; }, 3000));
    CHECK(m.erows_are({"10 PRINT \"LONGER TWO\""}));
    CHECK(marked(m, false));
    m.with(U_LCTRL, U_Z);
    CHECK(m.erows_are({"10 PRINT \"ONE\""}));
    m.with(U_LCTRL, U_Y);
    CHECK(m.erows_are({"10 PRINT \"LONGER TWO\""}));

    shell_in(m);
    at_shell(m, "ECHO 10 PRINT 3 > GW:/CHG.BAS");
    at_shell(m, "DELETE GW:/NEW.BAS");
    m.type("EXIT\r");
    m.find("CHG.BAS was changed outside Basic", 0, 30000);
    m.key(U_N);
    REQUIRE(m.until("basic: changed CHG.BAS? no\r\n", 5000));
    m.find("NEW.BAS is no longer on the card", 0, 5000);
    CHECK(front_title(m) == "NEW.BAS");
    m.frame("gone-outside");
    REQUIRE(m.until("basic: gone NEW.BAS\r\n", 5000));
    m.key(U_ENTER);
    CHECK(m.wait([&] { return front_title(m) == "CHG.BAS"; }, 3000));
    CHECK(m.erows_are({"10 PRINT \"LONGER TWO\""}));
    CHECK(marked(m, true));
    m.with(U_LALT, U_F6);
    CHECK(m.wait([&] { return front_title(m) == "NEW.BAS"; }, 3000));
    CHECK(m.erows_are({"10 PRINT \"LONGER TWO\""}));
    CHECK(marked(m, true));
    m.with(U_LALT, U_F6);
    CHECK(m.wait([&] { return front_title(m) == "CHG.BAS"; }, 3000));

    shell_in(m);
    CHECK(shell_out(m) == "code 0 how 0");
    CHECK(!m.said("basic: changed"));
    CHECK(!m.said("basic: gone"));
    m.command_clear();
    m.with(U_LCTRL, U_S);
    REQUIRE(m.until("basic: saved GW:/CHG.BAS (", 10000));
    quit(m);
    const std::vector<uint8_t> got = m.volume_file("GWV.IMG", "CHG.BAS");
    const std::string want = "10 PRINT \"LONGER TWO\"\r\n";
    CHECK(std::string(got.begin(), got.end()) == want);
}

// 48. A change of the same length, the file's entry kept (ECHO over a program Basic saved two seconds before): asked
// about, by its modified time alone. Guards the check reading the time, not only the length.
TEST(a_change_of_the_same_length_is_seen_by_its_time)
{
    Ide m;
    command(m, "MOUNT GW: GWV.IMG");
    REQUIRE(prompt(m, 10000));
    m.start();
    shell_in(m);
    at_shell(m, "ECHO 10 PRINT 3 > GW:/SAME.BAS");
    shell_out(m);
    m.open_path("GW:/SAME.BAS");
    REQUIRE(m.until("\r\n"));
    const std::string opened = said_line(m, "basic: opened GW:/SAME.BAS ");
    m.rig.run_for(ms(2500)); // (FAT's time: two seconds a step)
    shell_in(m);
    at_shell(m, "ECHO 10 PRINT 4 > GW:/SAME.BAS");
    m.type("EXIT\r");
    m.find("SAME.BAS was changed outside Basic", 0, 30000);
    m.key(U_Y);
    REQUIRE(m.until("basic: loaded again GW:/SAME.BAS ", 5000));
    REQUIRE(m.until("\r\n"));
    const std::string again = said_line(m, "basic: loaded again GW:/SAME.BAS ");
    CHECK(again == opened);
    if (again != opened)
        std::printf("  opened %s, loaded again %s\n", opened.c_str(), again.c_str());
    CHECK(m.erows_are({"10 PRINT 4"}));
    quit(m);
}

// 49. The shell run five times from one Basic, STATUS in each: the memory free and bank 0's pool the same each time,
// and Basic's program as it was at the end. Guards the shell's memory (and anything Basic takes
// for it) being given back each time, so the shell can be used again and again.
TEST(the_shell_run_again_and_again_gives_its_memory_back)
{
    Ide m;
    m.start();
    m.program({"10 PRINT \"STILL HERE\""});
    std::vector<std::string> mem;
    for (int i = 0; i < 5; ++i)
    {
        shell_in(m);
        for (const std::string &r : main_screen::shell_line(m, "STATUS"))
            if (r.compare(0, 8, "Memory: ") == 0)
                mem.push_back(r.substr(8));
        REQUIRE(mem.size() == static_cast<size_t>(i + 1));
        CHECK(shell_out(m) == "code 0 how 0");
        std::printf("  round %d: Memory: %s\n", i + 1, mem.back().c_str());
    }
    for (size_t i = 1; i < mem.size(); ++i)
        CHECK(mem[i] == mem[0]);
    CHECK(m.erows_are({"10 PRINT \"STILL HERE\""}));
    quit(m);
}

// The Utilities menu and the Edit menu's Upcase and Statistics (docs/basic-ide-2.8.md, section 2, milestone 4).

namespace
{
    /// The edit box's row y as the card holds it, case and all (rows() gives it in upper case), its blanks at the end
    /// dropped.
    std::string raw_erow(Ide &m, unsigned y)
    {
        std::string l;
        for (unsigned x = EDIT_X; x < EDIT_X + 70; ++x)
            l += static_cast<char>(m.ch(x, y));
        l.erase(l.find_last_not_of(' ') + 1);
        return l;
    }
    /// The edit box's first rows are `want`, case and all, within a moment; the screen said if not.
    bool raw_erows_are(Ide &m, const std::vector<std::string> &want)
    {
        std::vector<std::string> got;
        const bool same = m.wait([&] {
            got.clear();
            for (unsigned i = 0; i < want.size(); ++i)
                got.push_back(raw_erow(m, EDIT_Y + i));
            return got == want;
        }, 3000);
        if (!same)
            for (unsigned i = 0; i < want.size(); ++i)
                std::printf("  row %u is \"%s\", not \"%s\"\n", EDIT_Y + i, got[i].c_str(), want[i].c_str());
        return same;
    }
    /// Text marked by `keys` pressed with Shift held down throughout (Shift let go between them starts a new mark).
    void mark(Ide &m, const std::vector<uint8_t> &keys)
    {
        REQUIRE(m.rig.usb_key(U_LSHIFT, true));
        REQUIRE(keys_sent(m));
        for (uint8_t k : keys)
            m.key(k);
        REQUIRE(m.rig.usb_key(U_LSHIFT, false));
        REQUIRE(keys_sent(m));
        m.calm();
    }
    /// The ASCII table's grid on the screen: the row of its first codes (0 to 15) and the client's first column, from
    /// the line under the grid, which names the code chosen (`line`, as "65  &H41  CHR$(65)") 17 rows below them.
    struct Grid
    {
        unsigned top = 0, left = 0;
        unsigned x(unsigned n) const { return left + 6 + 3 * (n & 15); }
        unsigned y(unsigned n) const { return top + n / 16; }
    };
    Grid ascii_grid(Ide &m, const std::string &line)
    {
        const unsigned info = m.find(line, 2);
        Grid g;
        g.top = info - 17;
        g.left = m.col(info, line) - 1;
        return g;
    }
    /// Utilities, ASCII table..., and its grid, the code chosen `line` (as ascii_grid takes it). The machine's
    /// milliseconds from the item chosen to the line under the grid, printed.
    Grid ascii_open(Ide &m, const std::string &line)
    {
        m.with(U_LALT, U_U);
        m.find("ASCII table...", 2);
        const unsigned long t = m.now();
        m.key(U_A);
        const Grid g = ascii_grid(m, line);
        std::printf("  ASCII table chosen to its grid drawn: %lu ms of the machine's\n", m.now() - t);
        return g;
    }
} // namespace

// 50. Utilities, ASCII table: the Utilities menu between Run and Options; the dialog's grid holds each of the 256 codes
// in its cell (0 to 31 and 127 to 255 as well, read from the card's text surface), each row its first code at its
// left, and the line under it names the code chosen, 65 at first ("65  &H41  CHR$(65)"), its cell in the chosen
// colours. Right, Down, Up, Left, End, Home, a key typed and a click on a cell each choose; F1 opens its help page and
// Esc there comes back; Esc closes it with nothing put in. Opened again on the code chosen last; "A" typed, Enter puts
// CHR$(65) in at the cursor, the cursor after it; a double click on B's cell puts CHR$(66) in. F5 prints AB; one Ctrl+Z
// takes CHR$(66) back. Guards the grid drawn in the console's font with no character of D-Flat's taken for its own,
// each way of choosing, and Enter's CHR$(n) as one step of Undo.
TEST(the_ascii_table_shows_each_character_and_enter_puts_chr_in)
{
    Ide m;
    m.start();
    const std::string bar = m.row(1);
    CHECK(bar.find("RUN") < bar.find("UTILITIES"));
    CHECK(bar.find("UTILITIES") < bar.find("OPTIONS"));
    m.type("10 PRINT ");

    Grid g = ascii_open(m, "65  &H41  CHR$(65)");
    CHECK(m.row(g.top - 2).find("ASCII TABLE") != std::string::npos);
    CHECK(m.row_has(g.top + 18, "Enter or a double click puts CHR$(n) in; Esc closes"));
    unsigned wrong = 0;
    for (unsigned n = 0; n < 256; ++n)
        if (m.ch(g.x(n), g.y(n)) != n)
        {
            if (wrong++ < 8)
                std::printf("  code %u's cell holds %u\n", n, m.ch(g.x(n), g.y(n)));
        }
    CHECK(wrong == 0);
    for (unsigned r = 0; r < 16; ++r)
    {
        char label[8];
        std::snprintf(label, sizeof label, "%3u", r * 16);
        CHECK(m.row(g.top + r).substr(g.left + 1, 3) == label);
    }
    CHECK(m.attr(g.x(65), g.y(65)) != m.attr(g.x(66), g.y(66)));
    m.frame("ascii-table");

    m.key(U_RIGHT);
    ascii_grid(m, "66  &H42  CHR$(66)");
    CHECK(m.attr(g.x(66), g.y(66)) != m.attr(g.x(65), g.y(65)));
    m.key(U_DOWN);
    ascii_grid(m, "82  &H52  CHR$(82)");
    m.key(U_UP);
    m.key(0x50); // Left
    ascii_grid(m, "65  &H41  CHR$(65)");
    m.key(U_END);
    ascii_grid(m, "79  &H4F  CHR$(79)");
    m.key(U_HOME);
    ascii_grid(m, "64  &H40  CHR$(64)");
    m.type("z");
    ascii_grid(m, "122  &H7A  CHR$(122)");
    m.click_at(g.x(1), g.y(1));
    ascii_grid(m, "1  &H01  CHR$(1)");
    m.key(U_F1);
    m.find("The 256 characters, 16 rows of 16", 0, 10000);
    m.key(U_ESC);
    ascii_grid(m, "1  &H01  CHR$(1)");
    m.key(U_ESC);
    CHECK(m.wait([&] {
        for (const std::string &r : m.rows())
            if (r.find("CHR$(1)") != std::string::npos)
                return false;
        return true;
    }, 3000));
    CHECK(m.erows_are({"10 PRINT"}));

    g = ascii_open(m, "1  &H01  CHR$(1)");
    m.type("A");
    ascii_grid(m, "65  &H41  CHR$(65)");
    m.type("\r");
    CHECK(raw_erows_are(m, {"10 PRINT CHR$(65)"}));
    CHECK(m.cursor_at(EDIT_X + 17, EDIT_Y));
    m.type(";");
    g = ascii_open(m, "65  &H41  CHR$(65)");
    m.click_at(g.x(66), g.y(66));
    m.click();
    CHECK(raw_erows_are(m, {"10 PRINT CHR$(65);CHR$(66)"}));
    CHECK(m.cursor_at(EDIT_X + 26, EDIT_Y));

    const int press = m.run_to_key();
    bool ab = false;
    for (int y = 0; y < press; ++y)
        ab = ab || m.row(static_cast<unsigned>(y)).compare(0, 3, "AB ") == 0;
    CHECK(ab);
    if (!ab)
        m.dump();
    m.back();
    m.with(U_LCTRL, U_Z);
    CHECK(raw_erows_are(m, {"10 PRINT CHR$(65);"}));
}

// 51. Edit, Upcase: three lines typed in lower case, with a string, a remark after ', DATA's items holding a ":" in
// a string, a REM, and REMARK, a name. Upcase with no text marked changes the cursor's line alone, its code and not
// its string or remark, and says how many letters; the second and third lines marked, Upcase changes DATA and READ
// and B$, not DATA's items, and REM but not what follows it, and REMARK and PRINT both. One Ctrl+Z gives the two
// lines back as typed, the next the first; Ctrl+Y twice upcases them again, and Upcase then has nothing to do. Guards
// the line read as OOBASIC reads it, the block's lines alone, and each Upcase being one step.
TEST(upcase_changes_the_code_not_strings_remarks_or_data_in_one_step)
{
    const std::string l10 = "10 a$ = \"keep me\": print a$ ' and this",
                      l20 = "20 data one, \"two:x\", three: read b$: rem stays",
                      l30 = "30 remark = 1: print remark",
                      u10 = "10 A$ = \"keep me\": PRINT A$ ' and this",
                      u20 = "20 DATA one, \"two:x\", three: READ B$: REM stays",
                      u30 = "30 REMARK = 1: PRINT REMARK";
    Ide m;
    m.start();
    m.program({l10, l20, l30});
    CHECK(raw_erows_are(m, {l10, l20, l30}));
    m.with(U_LCTRL, U_HOME);
    m.with(U_LALT, U_E);
    const unsigned up = m.find("Upcase", 2);
    CHECK(m.row_has(up + 1, "Statistics..."));
    m.frame("edit-menu");
    m.key(U_A);
    CHECK(raw_erows_are(m, {u10, l20, l30}));
    CHECK(m.status_has("7 letters put in upper case"));

    m.key(U_DOWN);
    m.key(U_HOME);
    mark(m, {U_DOWN, U_END});
    m.with(U_LALT, U_E);
    m.find("Upcase", 2);
    m.key(U_A);
    CHECK(raw_erows_are(m, {u10, u20, u30}));
    CHECK(m.status_has("29 letters put in upper case"));

    m.with(U_LCTRL, U_Z);
    CHECK(raw_erows_are(m, {u10, l20, l30}));
    m.with(U_LCTRL, U_Z);
    CHECK(raw_erows_are(m, {l10, l20, l30}));
    m.with(U_LCTRL, U_Y);
    m.with(U_LCTRL, U_Y);
    CHECK(raw_erows_are(m, {u10, u20, u30}));
    m.with(U_LCTRL, U_HOME);
    m.with(U_LALT, U_E);
    m.find("Upcase", 2);
    m.key(U_A);
    CHECK(m.status_has("Nothing to put in upper case"));
    CHECK(raw_erows_are(m, {u10, u20, u30}));
}

// 52. Edit, Statistics: a program of four lines, one blank. With nothing marked, the whole program: 4 lines, 35 bytes
// as saved (each line and its CR LF), line numbers 10 to 30, in the box and on COM1. Line 20 marked whole (to the
// next line's start, which isn't counted): 1 line, 13 bytes, 20 to 20. Marked from the middle of line 10 to the
// second column of line 20: the three lines it is on, 27 bytes, 10 to 20. Guards the counting, as Save writes the
// file, and the marked lines.
TEST(statistics_count_the_program_and_the_marked_lines)
{
    Ide m;
    m.start();
    m.program({"10 PRINT 1", "", "20 PRINT 22", "30 END"});
    m.command_clear();
    m.with(U_LALT, U_E);
    m.find("Statistics...", 2);
    m.key(U_S);
    REQUIRE(m.until("basic: statistics ", 5000));
    REQUIRE(m.until("\r\n"));
    CHECK(said_line(m, "basic: statistics ") == "4 lines, 35 bytes, 10 to 30");
    m.find("The whole program", 2);
    m.find("Lines:           4", 2);
    m.find("Bytes as saved:  35", 2);
    m.find("Line numbers:    10 to 30", 2);
    m.frame("statistics");
    m.type("\r");
    CHECK(m.wait([&] { return m.status().find("LINE 30") != std::string::npos; }, 3000));

    m.with(U_LCTRL, U_HOME);
    m.key(U_DOWN);
    m.key(U_DOWN);
    m.with(U_LSHIFT, U_DOWN);
    m.command_clear();
    m.with(U_LALT, U_E);
    m.find("Statistics...", 2);
    m.key(U_S);
    REQUIRE(m.until("basic: statistics ", 5000));
    REQUIRE(m.until("\r\n"));
    CHECK(said_line(m, "basic: statistics ") == "1 lines, 13 bytes, 20 to 20");
    m.find("The lines marked", 2);
    m.find("Line numbers:    20 to 20", 2);
    m.type("\r"); // (the box closed: type()'s calm())

    m.with(U_LCTRL, U_HOME);
    m.key(U_RIGHT);
    m.key(U_RIGHT);
    m.key(U_RIGHT);
    mark(m, {U_DOWN, U_DOWN, U_RIGHT});
    m.command_clear();
    m.with(U_LALT, U_E);
    m.find("Statistics...", 2);
    m.key(U_S);
    REQUIRE(m.until("basic: statistics ", 5000));
    REQUIRE(m.until("\r\n"));
    CHECK(said_line(m, "basic: statistics ") == "3 lines, 27 bytes, 10 to 20");
    m.find("Bytes as saved:  27", 2);
    m.type("\r");
}

// Window's arranging and Compare (oodos's D-Flat, arrange.c and compare.c; docs/basic-ide-2.8.md, milestone D). Two
// windows side by side: the left's frame in column 1, its text from 2; the right's frame in 40, its text from 41. A
// repaint of both windows takes the machine some hundreds of milliseconds, so each check waits for what it looks for.

namespace
{
    constexpr uint8_t K_M = 0x10, K_E = 0x08, K_LEFT = 0x50, K_HOME = 0x4A;
    constexpr unsigned LX = 1, RX = 40; // the two windows' left frames, side by side

    /// Row y's text in a window whose frame is in column fx (its text from fx + 1, `w` columns), blanks dropped.
    std::string wtext(Ide &m, unsigned fx, unsigned y, unsigned w = 37)
    {
        std::string l = m.row(y).substr(fx + 1, w);
        l.erase(l.find_last_not_of(' ') + 1);
        return l;
    }
    /// `ok()` holds within 5 s; the screen and `what` said if it never does.
    template <typename F> bool until_seen(Ide &m, const char *what, F ok)
    {
        const bool got = m.wait(ok, 5000);
        if (!got)
        {
            std::printf("  never: %s\n", what);
            m.dump();
        }
        return got;
    }
    /// The status bar's count is n: "n differences", "1 difference", or "Difference i of n" with the cursor in one.
    bool count_is(Ide &m, unsigned n)
    {
        const std::string a = " " + std::to_string(n) + " DIFFERENCE", b = " OF " + std::to_string(n) + " ";
        return until_seen(m, "the count on the status bar", [&] {
            const std::string r = m.status();
            return r.find(a) != std::string::npos || r.find(b) != std::string::npos;
        });
    }
    /// A window's text rows, frame in column fx, from its first to the first empty one.
    std::vector<std::string> wlines(Ide &m, unsigned fx)
    {
        std::vector<std::string> v;
        for (unsigned y = EDIT_Y; y < ROWS - 2; ++y)
        {
            const std::string l = wtext(m, fx, y);
            if (l.empty())
                break;
            v.push_back(l);
        }
        return v;
    }
    bool is_corner(uint8_t c) { return c == 0xC9 || c == 0xBB || c == 0xDA || c == 0xBF; }
    /// Window, Compare...: the dialog up, its "Match lines by number" box `on` or not, then OK; the count n shown.
    void compare(Ide &m, bool number, unsigned n)
    {
        m.with(U_LALT, U_W);
        m.find("Tile side by side", 2);
        m.key(K_M);
        const unsigned box = m.find("Match lines by number:", 2); // (its focus set: key()'s calm())
        const bool on = m.row(box).find("[X]") != std::string::npos;
        if (on != number)
        {
            m.with(U_LALT, U_N);
            CHECK(m.row_has(box, number ? "[X]" : "[ ]"));
        }
        m.frame(number ? "compare-dialog" : "compare-dialog-by-text");
        m.key(U_ENTER);
        REQUIRE(count_is(m, n));
    }
} // namespace

// 53. Compare by line number: two programs, the second (on the left) the first with line 20 changed, a line 35 put
// in and line 60 taken out. The dialog's "Match lines by number" box is on at first. The two side by side, the
// count on the status bar; 20 marked changed on both sides, in cyan; 35 put in on the left, in green, its place on
// the right; 60 only on the right; the lines alike plain. Alt+Down through the three, the count saying which, the
// last staying; Alt+Up back. Alt+Shift+Right copies 20 to the right; one Ctrl+Z there takes it back; from the right,
// Alt+Shift+Left copies 60 to the left; one Ctrl+Z there takes that back. End compare takes the marks and the count
// away. Guards Basic's Window menu reaching D-Flat's compare, its key (the numbers), its count beside the line and
// column, and the keys each way.
TEST(compare_by_number_marks_steps_through_and_copies_each_way)
{
    Ide m;
    m.start();
    const std::vector<std::string> one = {"10 A", "20 B", "30 C", "40 D", "50 E", "60 F", "70 G"},
                                   two = {"10 A", "20 X", "30 C", "35 NEW", "40 D", "50 E", "70 G"};
    m.program(one);
    m.with(U_LCTRL, U_N);
    REQUIRE(m.row_blank(EDIT_Y));
    m.program(two);
    m.with(U_LCTRL, K_HOME);
    compare(m, true, 3);
    CHECK(m.status_has("3 differences  * Line 10  Col 1"));
    const unsigned y20 = EDIT_Y + 1, y35 = EDIT_Y + 3, y60 = EDIT_Y + 5;
    CHECK(until_seen(m, "the two side by side, the second on the left", [&] {
        return wtext(m, LX, EDIT_Y) == "10 A" && wtext(m, LX, y35) == "35 NEW" && wtext(m, RX, y60) == "60 F" &&
               m.ch(RX, y20) == '*';
    }));
    m.frame("compare-by-number");
    CHECK(m.ch(LX, y20) == '*');
    CHECK((m.attr(LX + 2, y20) >> 4) == 3 && (m.attr(RX + 2, y20) >> 4) == 3); // cyan: changed
    CHECK(m.ch(LX, y35) == '+');
    CHECK((m.attr(LX + 2, y35) >> 4) == 2); // green: only on the left
    CHECK(m.ch(RX, y35) == '^');            // (40 D, the line after its place)
    CHECK(m.ch(RX, y60) == '+');
    CHECK((m.attr(RX + 2, y60) >> 4) == 2);
    CHECK(m.ch(LX, y60 + 1) == '^'); // (70 G)
    for (unsigned y : {EDIT_Y, EDIT_Y + 2u})
    {
        CHECK(m.ch(LX, y) != '*' && m.ch(LX, y) != '+' && m.ch(LX, y) != '^');
        CHECK((m.attr(LX + 2, y) >> 4) != 3 && (m.attr(LX + 2, y) >> 4) != 2);
    }

    const char *at[] = {"Difference 1 of 3  * Line 20", "Difference 2 of 3  * Line 35", "Difference 3 of 3  * Line 70"};
    for (const char *s : at)
    {
        m.with(U_LALT, U_DOWN);
        CHECK(m.status_has(s));
    }
    m.with(U_LALT, U_DOWN); // past the last: it stays
    m.idle(); // (all Alt+Down does done, nothing to come)
    CHECK(m.status_has(at[2]));
    m.with(U_LALT, U_UP);
    CHECK(m.status_has(at[1]));
    m.with(U_LALT, U_UP);
    CHECK(m.status_has(at[0]));

    // 20 copied to the right, and taken back there by one Ctrl+Z
    m.with2(U_LALT, U_LSHIFT, U_RIGHT);
    CHECK(until_seen(m, "20 X copied to the right", [&] { return wtext(m, RX, y20) == "20 X"; }));
    CHECK(count_is(m, 2));
    m.frame("compare-copied-right");
    m.with(U_LALT, U_F6);
    m.with(U_LCTRL, U_Z);
    CHECK(until_seen(m, "the copy taken back", [&] { return wtext(m, RX, y20) == "20 B"; }));
    CHECK(count_is(m, 3));
    CHECK(wtext(m, LX, y20) == "20 X");

    // from the right: to 60 (the third), copied to the left, and taken back there
    m.with(U_LALT, U_DOWN);
    m.with(U_LALT, U_DOWN);
    CHECK(m.status_has("Difference 3 of 3  * Line 60"));
    m.with2(U_LALT, U_LSHIFT, K_LEFT);
    // (the left scrolled so its 60 is level with the right's: its rows read whole)
    const std::vector<std::string> merged = {"20 X", "30 C", "35 NEW", "40 D", "50 E", "60 F", "70 G"},
                                   unmerged = {"20 X", "30 C", "35 NEW", "40 D", "50 E", "70 G"};
    CHECK(until_seen(m, "60 F copied to the left", [&] {
        const auto l = wlines(m, LX);
        return l.size() >= merged.size() && std::equal(merged.begin(), merged.end(), l.end() - merged.size());
    }));
    CHECK(count_is(m, 2));
    m.with(U_LALT, U_F6);
    m.with(U_LCTRL, U_Z);
    CHECK(until_seen(m, "the copy to the left taken back", [&] {
        const auto l = wlines(m, LX);
        return l.size() >= unmerged.size() && std::equal(unmerged.begin(), unmerged.end(), l.end() - unmerged.size());
    }));
    CHECK(count_is(m, 3));

    // End compare: the marks and the count gone, the texts kept
    m.with(U_LALT, U_W);
    m.find("End compare", 2);
    m.key(K_E);
    CHECK(until_seen(m, "the marks gone", [&] {
        for (unsigned y = EDIT_Y; y < EDIT_Y + 8; ++y)
            for (unsigned x : {LX, RX})
                if (m.ch(x, y) == '*' || m.ch(x, y) == '+' || m.ch(x, y) == '^')
                    return false;
        return m.status().find("DIFFERENCE") == std::string::npos;
    }));
    m.frame("compare-ended");
    const auto l = wlines(m, LX), r = wlines(m, RX);
    CHECK(std::find(l.begin(), l.end(), "20 X") != l.end());
    CHECK(std::find(r.begin(), r.end(), "20 B") != r.end());
}

// 54. Compare by text: a program and a renumbered copy of it (10 to 40 as 100 to 130, its GOTO's target too). With
// "Match lines by number" off, the numbers are set aside: one difference, the GOTO's line, against its partner. Compare
// again, the box on: every line differs by its number, one block of four. Guards the key's characters left out by
// text, the box's choice reaching the matching, and Compare again.
TEST(compare_by_text_matches_a_renumbered_copy_line_for_line)
{
    Ide m;
    m.start();
    m.program({"10 PRINT 1", "20 PRINT 2", "30 GOTO 10", "40 END"});
    m.with(U_LCTRL, U_N);
    REQUIRE(m.row_blank(EDIT_Y));
    m.program({"100 PRINT 1", "110 PRINT 2", "120 GOTO 100", "130 END"});
    m.with(U_LCTRL, K_HOME);
    compare(m, false, 1);
    CHECK(until_seen(m, "only the GOTO's line marked", [&] {
        return m.ch(LX, EDIT_Y + 2) == '*' && m.ch(RX, EDIT_Y + 2) == '*' && m.ch(LX, EDIT_Y + 1) != '*' &&
               m.ch(RX, EDIT_Y + 3) != '*';
    }));
    m.frame("compare-by-text");
    compare(m, true, 1);
    CHECK(until_seen(m, "every line marked", [&] {
        for (unsigned y = EDIT_Y; y < EDIT_Y + 4; ++y)
            if (m.ch(LX, y) != '*' || m.ch(RX, y) != '*')
                return false;
        return true;
    }));
}

// 55. Tile and Cascade with one, two and three windows. One: Shift+F4 leaves it filling Basic's window. Two: Shift+F4
// sets them side by side (39 columns each), the active one at the left; again, stacked (13 and 14 rows). Three: Tile
// side by side, 26 columns each; Tile stacked, 9 rows each; Cascade, each a row lower and two columns right, the
// active one in front. Guards the menu's items and Shift+F4 reaching D-Flat's arranging from Basic.
TEST(tile_and_cascade_one_two_and_three_windows)
{
    Ide m;
    m.start();
    m.program({"10 REM ONE"});
    m.with(U_LSHIFT, U_F4);
    m.idle(); // (all Shift+F4 does done, nothing to come)
    CHECK(is_corner(m.ch(1, 2)) && is_corner(m.ch(78, 2)));
    CHECK(!is_corner(m.ch(39, 2)) && !is_corner(m.ch(40, 2)));
    CHECK(wtext(m, 1, EDIT_Y, 76) == "10 REM ONE");

    m.with(U_LCTRL, U_N);
    REQUIRE(m.row_blank(EDIT_Y));
    m.program({"10 REM TWO"});
    m.with(U_LSHIFT, U_F4);
    CHECK(until_seen(m, "two side by side", [&] {
        return is_corner(m.ch(1, 2)) && is_corner(m.ch(39, 2)) && is_corner(m.ch(40, 2)) &&
               is_corner(m.ch(78, 2)) && wtext(m, 1, EDIT_Y) == "10 REM TWO" && wtext(m, 40, EDIT_Y) == "10 REM ONE";
    }));
    m.frame("tile-two-side-by-side");
    m.with(U_LSHIFT, U_F4);
    CHECK(until_seen(m, "two stacked", [&] {
        return is_corner(m.ch(1, 2)) && is_corner(m.ch(1, 15)) && is_corner(m.ch(78, 15)) &&
               wtext(m, 1, EDIT_Y, 76) == "10 REM TWO" && wtext(m, 1, 16, 76) == "10 REM ONE";
    }));

    m.with(U_LCTRL, U_N);
    REQUIRE(m.row_blank(EDIT_Y));
    m.program({"10 REM THREE"});
    auto window_item = [&](uint8_t letter) {
        m.with(U_LALT, U_W);
        m.find("Tile side by side", 2);
        m.key(letter);
    };
    window_item(U_S);
    CHECK(until_seen(m, "three side by side", [&] {
        for (unsigned x : {1u, 26u, 27u, 52u, 53u, 78u})
            if (!is_corner(m.ch(x, 2)))
                return false;
        std::set<std::string> others = {wtext(m, 27, EDIT_Y, 24), wtext(m, 53, EDIT_Y, 24)};
        return wtext(m, 1, EDIT_Y, 24) == "10 REM THREE" &&
               others == std::set<std::string>{"10 REM ONE", "10 REM TWO"};
    }));
    m.frame("tile-three-side-by-side");
    window_item(0x17); // T
    CHECK(until_seen(m, "three stacked", [&] {
        for (unsigned y : {2u, 11u, 20u})
            if (!is_corner(m.ch(1, y)) || !is_corner(m.ch(78, y)))
                return false;
        return wtext(m, 1, EDIT_Y, 76) == "10 REM THREE";
    }));
    window_item(U_A);
    CHECK(until_seen(m, "three cascaded, the active one in front", [&] {
        return is_corner(m.ch(1, 2)) && is_corner(m.ch(3, 3)) && m.ch(5, 4) == 0xC9 &&
               wtext(m, 5, 5, 60) == "10 REM THREE";
    }));
    m.frame("cascade-three");
}

// 56. (OODOS 2.9, its font manager) Options, Display's Font list: Spleen chosen (Alt+F, S, Enter) shows at once on
// the IDE's text layer (its TILE a font of the card's, not the built-in $0200); Save options writes FONT=Spleen 8x16 in
// OPTIONS.TXT, and Basic started again is in Spleen from its first screen. Then a FONT= naming a family not installed,
// written by a program: started again, the console's font, with no error box. Guards the choice lost at a restart, and
// Basic failing to start, or starting with a message, when its saved font has gone.
TEST(the_font_chosen_in_display_is_saved_and_basic_starts_again_in_it)
{
    constexpr unsigned BUILTIN = 0x200;
    Ide m;
    auto tile = [&] {
        const DpVideo &c = m.card();
        return static_cast<unsigned>(c.peek(DpVideo::LAYER0 + DpVideo::TILE) |
                                     c.peek(DpVideo::LAYER0 + DpVideo::TILE + 1) << 8);
    };
    m.start();
    CHECK(tile() == BUILTIN);
    m.with(U_LALT, U_O);
    m.find("Display...", 2, 5000);
    m.key(U_D);
    const unsigned fy = m.find("FONT:", 2, 5000);
    // (2.12, oodos#94: the list names each family's each size, in name order, the console's first)
    CHECK(m.find("OO TERM 8X16 (CONSOL", fy) < m.find("FIXED 4X6", fy));
    m.settle();
    m.with(U_LALT, U_F);
    m.key(U_S); // ('s', the list's jump to Spleen 8x16: no Caps Lock)
    REQUIRE(m.find("SPLEEN 8X16", fy) > fy);
    m.frame("display-font");
    m.key(U_ENTER);
    REQUIRE(m.wait([&] { return tile() != BUILTIN; }, 5000));
    const unsigned spleen = tile();
    CHECK(spleen > BUILTIN && spleen <= 0x27F);
    m.settle();
    m.frame("font-spleen");
    m.command_clear();
    m.with(U_LALT, U_O);
    m.find("Save options", 2, 5000);
    m.key(U_S);
    REQUIRE(m.until("basic: options saved " + OPTIONS_TXT + " (", 10000));
    quit(m);
    const std::vector<uint8_t> got = m.volume_file("SYSTEM.OOF", "System/Commands/BASIC.APP/OPTIONS.TXT");
    CHECK(std::string(got.begin(), got.end()).find("\r\nFONT=Spleen 8x16\r\n") != std::string::npos);

    m.command_clear();
    m.start();
    CHECK(tile() == spleen);
    m.program({"10 OPEN \"O\",#1,\"" + OPTIONS_TXT + "\"", "20 PRINT #1,\"FONT=Nothing 8x16\": CLOSE"});
    m.run_to_key();
    CHECK(m.back().find("end 0 ") != std::string::npos);
    quit(m);

    m.command_clear();
    m.start();
    CHECK(m.said("basic: options from " + OPTIONS_TXT + " ("));
    CHECK(tile() == BUILTIN);
    m.settle();
    for (const std::string &r : m.rows())
        CHECK(r.find("ERROR") == std::string::npos);
}

// 57. (OODOS 2.12, oodos#94 and oobasic#18) Basic fills terminal 0 at its size and follows a change of font: at 80 x 30
// the program window from (1, 2) to (78, 28) and the status bar on row 29; Gohufont 6x11 chosen in Options, Display,
// the terminal its size in that font (106 x 43, read from the card's cell registers) and Basic laid out again on it,
// the program window filling Basic's window still (its maximize button and its scroll bar's right arrow at the new
// right, its title centred on the wider row), the typed line and the cursor where they were, the status bar on the
// last row; F5 runs OOBASIC on its own screen and Basic comes back at that size; the console's font again, 80 x 30,
// laid out as at first. Guards a screen drawn at 80 x 30 whatever the terminal's size, and the program window left at
// its old size when Basic's window changes.
TEST(basic_fills_the_terminal_at_its_size_and_follows_a_change_of_font)
{
    constexpr uint8_t MAXB = 24, RIGHTARROW = 0x10, U_D = 0x07;
    Ide m;
    // Options, Display's Font list, the entry starting with `letter` chosen (unshifted: lower case), or the first,
    // the console's, with Home; OK.
    auto font = [&](uint8_t letter) {
        m.with(U_LALT, U_O);
        m.find("Display...", 2, 5000);
        m.key(U_D);
        m.find("FONT:", 2, 5000);
        m.settle();
        m.with(U_LALT, U_F);
        if (letter)
            m.key(letter);
        else
            m.key(U_HOME);
        m.key(U_ENTER);
    };
    m.start();
    CHECK(m.cols() == 80);
    CHECK(m.nrows() == 30);
    REQUIRE(m.row_has(2, "Untitled"));
    CHECK(m.status_has("F1=Help"));
    m.type("10 PRINT 1");
    CHECK(m.cursor_at(EDIT_X + 10, EDIT_Y));
    m.calm();
    const unsigned title80 = m.col(2, "Untitled");
    CHECK(m.ch(77, 2) == MAXB);
    CHECK(m.ch(77, 28) == RIGHTARROW);

    // Gohufont 6x11: the terminal's size the screen's pixels over the font's cell (layer 0's CELLW and CELLH).
    font(U_G);
    unsigned C = 0, R = 0; // the terminal's columns and rows in the new font
    REQUIRE(m.wait([&] {
        if (!m.ide_shown() || m.cell_size() == std::make_pair(8u, 16u))
            return false;
        C = W / m.cell_size().first;
        R = H / m.cell_size().second;
        return m.cols() == C && m.nrows() == R;
    }, 5000));
    std::printf("  the terminal in Gohufont: %u x %u\n", C, R);
    CHECK(m.row_has(0, BASIC_TITLE));
    CHECK(m.row_has(R - 1, "F1=Help"));
    REQUIRE(m.row_has(2, "Untitled"));
    m.calm();
    m.frame("font-gohufont");
    const bool laid_out = m.wait([&] { return m.ch(C - 3, 2) == MAXB && m.ch(C - 3, R - 2) == RIGHTARROW; }, 3000);
    if (!laid_out)
        m.dump();
    CHECK(laid_out);
    CHECK(m.col(2, "Untitled") > title80 + 8);
    CHECK(m.erow_is(EDIT_Y, "10 PRINT 1"));
    CHECK(m.cursor_at(EDIT_X + 10, EDIT_Y));
    CHECK(m.status_has("Line 10  Col 11"));

    // F5: OOBASIC on its own screen, then Basic again at the new size.
    m.run_to_key();
    CHECK(!m.ide_shown());
    CHECK(m.back().find("end 0 ") != std::string::npos);
    REQUIRE(m.wait([&] { return m.ide_shown() && m.cols() == C && m.nrows() == R; }, 5000));
    CHECK(m.wait([&] { return m.ch(C - 3, 2) == MAXB && m.ch(C - 3, R - 2) == RIGHTARROW; }, 3000));
    CHECK(m.erow_is(EDIT_Y, "10 PRINT 1"));
    CHECK(m.status_has("Ended"));

    // The console's font: 80 x 30, laid out as at first.
    font(0);
    REQUIRE(m.wait([&] { return m.ide_shown() && m.cols() == 80 && m.nrows() == 30; }, 5000));
    REQUIRE(m.row_has(2, "Untitled"));
    m.calm();
    CHECK(m.wait([&] { return m.ch(77, 2) == MAXB && m.ch(77, 28) == RIGHTARROW; }, 3000));
    CHECK(m.col(2, "Untitled") == title80);
    CHECK(m.status_has("F1=Help"));
    quit(m);
}

int main()
{
    std::printf("the test API %s, kit %s\n", ooe::test_api::version_string().c_str(), KIT.c_str());
    return oodos_test::run_all();
}
