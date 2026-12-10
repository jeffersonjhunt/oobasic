/**
 * @file test_ide.cpp
 * @brief The BASIC IDE, BASIC.APP (docs/basic-ide.md, milestone 2): typed at the shell, a program typed in its edit
 * box on the USB keyboard, run by F5 through OOBASIC's hook, and the screen's cells checked: the IDE's, OOBASIC's
 * while it runs, and the IDE's again, the cursor on the line and statement where the run stopped. The line checks on
 * Run and Save, and a program saved, opened again, and its file read back from the card by oofs.
 * @copyright Copyright (c) 2026 Jefferson J. Hunt (MIT)
 *
 * The card is idecard.img (tests.cmake): the shell, OOBASIC.816 and BASIC.APP in SYSTEM:/System/Commands, and GWV.IMG,
 * an empty OOFS volume, in the FAT root. The screen is read as the card shows it (the test API's screen_text, the
 * text layer the card's registers name now), so the same calls read the IDE's screen and OOBASIC's. The text
 * cursor is the IDE's sprite 1 (D-Flat's port): its place in pixels gives its cell.
 *
 * OB_IDE_FRAMES=<a folder> writes a few frames there as PPM files (the editor, OOBASIC's output, an error landed on),
 * for a person to look at; nothing checks them.
 */

#include "kernel_rig.h"

#include "dp_video.h"
#include "fs_rig.h"

#include <cctype>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <iterator>
#include <string>
#include <vector>

using namespace oodos_rig;
using ooe::emu::DpVideo;

namespace
{
    const std::string IDECARD = OOBASIC_IDECARD, OOFS = OODOS_OOFS, SCRATCH = OODOS_SCRATCH;
    constexpr unsigned ROWS = 30, W = 640, H = 480;
    // USB HID usages
    constexpr uint8_t U_A = 0x04, U_C = 0x06, U_N = 0x11, U_O = 0x12, U_S = 0x16, U_X = 0x1B, U_ENTER = 0x28,
                      U_ESC = 0x29, U_BS = 0x2A, U_F5 = 0x3E, U_F8 = 0x41, U_PAUSE = 0x48, U_END = 0x4D,
                      U_DOWN = 0x51, U_LCTRL = 0xE0, U_LALT = 0xE2;
    constexpr unsigned EDIT_X = 2, EDIT_Y = 3; // the edit box's first cell: inside the application's border, the
                                               // menu bar and its own border

    std::string upper(std::string s)
    {
        for (char &c : s)
            c = static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
        return s;
    }

    /// `text` as typed on the USB keyboard to come out as written: Caps Lock is on from power-up, so each letter's
    /// case is swapped. (The rows are compared without case, so OOBASIC's own Caps Lock doesn't matter.)
    std::string keys(std::string text)
    {
        for (char &c : text)
            if (c >= 'a' && c <= 'z')
                c = static_cast<char>(c - 32);
            else if (c >= 'A' && c <= 'Z')
                c = static_cast<char>(c + 32);
        return text;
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

        /// The screen's rows as the card shows them, upper case, each padded to 80 columns.
        std::vector<std::string> rows()
        {
            std::vector<std::string> r;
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
        std::string row(unsigned y) { return rows()[y]; }
        void dump()
        {
            const auto r = rows();
            for (unsigned y = 0; y < ROWS; ++y)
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
        /// The first row from `from` holding `s` (without case), within `limit_ms`: REQUIREd, the screen said if none.
        unsigned find(const std::string &s, unsigned from = 0, unsigned limit_ms = 5000)
        {
            unsigned y = 0;
            const std::string u = upper(s);
            const bool got = wait([&] {
                const auto r = rows();
                for (y = from; y < ROWS; ++y)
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

        /// A key on the USB keyboard, pressed and let go.
        void key(uint8_t usage)
        {
            REQUIRE(rig.usb_key(usage, true));
            rig.run_for(ms(30));
            REQUIRE(rig.usb_key(usage, false));
            rig.run_for(ms(30));
        }
        /// A modifier held with a key.
        void with(uint8_t mod, uint8_t usage)
        {
            REQUIRE(rig.usb_key(mod, true));
            rig.run_for(ms(30));
            key(usage);
            REQUIRE(rig.usb_key(mod, false));
            rig.run_for(ms(30));
        }
        /// Text typed on the USB keyboard, as written.
        void type(const std::string &t)
        {
            REQUIRE(rig.type_usb(keys(t)));
            rig.run_for(ms(100));
        }
        /// A dialog's name field emptied and `name` typed in it, then Enter.
        void name(const std::string &n)
        {
            key(U_END);
            for (int i = 0; i < 24; ++i)
                key(U_BS);
            type(n + "\r");
        }

        /// BASIC typed at the prompt, and its screen up: the title, the menu bar, an empty program.
        void start()
        {
            const unsigned long t = now();
            command(*this, "BASIC");
            REQUIRE(until("basic: at text="));
            REQUIRE(row_has(0, "OOBASIC IDE", 10000));
            std::printf("  BASIC typed to its screen up: %lu ms of the machine's\n", now() - t);
        }
        /// The program typed into the edit box, a line at a time (Enter after each but the last).
        void program(const std::vector<std::string> &lines)
        {
            for (size_t i = 0; i < lines.size(); ++i)
                type(lines[i] + (i + 1 < lines.size() ? "\r" : ""));
            rig.run_for(ms(200));
        }

        /// Sprite 1, the text cursor: its cell (x, y), from the IDE's sprite table (the card's SPRTAB).
        std::pair<unsigned, unsigned> cursor()
        {
            const DpVideo &c = card();
            const unsigned tab = c.peek(DpVideo::SPRTAB) | c.peek(DpVideo::SPRTAB + 1) << 8;
            const std::vector<uint8_t> e = c.handle_read(static_cast<uint16_t>(tab), 8, 8);
            REQUIRE(e.size() == 8);
            const unsigned x = e[2] | (e[3] & 3) << 8, y = e[4] | (e[5] & 3) << 8;
            return {x / 8, y / 16};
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
            key(U_F5);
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
        /// A key at OOBASIC's "Press any key", and the IDE back: its title, and its COM1 lines (the result, and the
        /// times it says: printed). The result line, from "basic: ran".
        std::string back()
        {
            const unsigned long t = now();
            key(U_X);
            REQUIRE(until("basic: screen given up in ", 10000));
            REQUIRE(until("\r\n"));
            REQUIRE(row_has(0, "OOBASIC IDE", 10000));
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
        /// COM1's text so far forgotten, so until() looks only at what comes next.
        void command_clear()
        {
            out += rig.take_output();
            out.clear();
            seen = 0;
        }

        /// The status bar, the application's last row.
        std::string status() { return row(ROWS - 1); }
        bool status_has(const std::string &s, unsigned limit_ms = 3000) { return row_has(ROWS - 1, s, limit_ms); }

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

// 1. BASIC starts: the title "OOBASIC IDE" in the application's top border, the menu bar's File and Run, an empty
// untitled program in the edit box, the cursor at its first cell. Alt+R pulls the Run menu down, its two items there.
// Alt+X ends it with no question, and the shell's prompt is back. Guards the bundle being found and run by its name,
// and the menus the milestone gives.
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
    CHECK(m.until("basic: done\r\n", 10000));
    CHECK(prompt(m, 10000));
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
    // The output stays until a key.
    m.rig.run_for(ms(1500));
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
    m.key(U_F5);
    REQUIRE(m.until("basic: run\r\n", 10000));
    m.find("LOOP", 0, 30000);
    m.rig.run_for(ms(500));
    m.with(U_LCTRL, U_C);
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
    m.key(U_F5);
    REQUIRE(m.until("basic: run\r\n", 10000));
    m.find("LOOP", 0, 30000);
    m.rig.run_for(ms(500));
    REQUIRE(m.rig.usb_key(U_PAUSE, true));
    m.rig.usb_key(U_PAUSE, false);
    const std::string pr = m.result();
    CHECK(pr.find("how 1 end none") != std::string::npos);
    if (pr.find("end none") == std::string::npos)
        std::printf("  %s\n", pr.c_str());
    CHECK(m.row_has(0, "OOBASIC IDE", 10000));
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
    m.rig.run_for(ms(500));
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
    m.rig.run_for(ms(500));
    m.out += m.rig.take_output();
    CHECK(!m.said("basic: run"));
}

// 7. Save sorts and saves: lines typed out of order, with a blank line and a line that is only a number, Save as on
// the second volume (GW:, mounted first) as SORTED (".BAS" added): the text shown in number order without the blank
// and the bare number, the title the file's name. New, then Open: the text back. Then BASIC ends, and the file's
// bytes, read from the card's GWV.IMG by oofs, are the lines in order, each ended by CR LF.
TEST(save_sorts_the_lines_and_the_file_reads_back)
{
    Ide m;
    command(m, "MOUNT GW: GWV.IMG");
    REQUIRE(prompt(m, 10000));
    m.start();
    m.program({"30 PRINT \"C\"", "10 PRINT \"A\"", "", "25", "20 PRINT \"B\""});
    m.with(U_LCTRL, U_S); // untitled: Save as
    m.find("Save as", 0, 5000);
    m.name("GW:/SORTED");
    REQUIRE(m.until("basic: saved GW:/SORTED.BAS (", 10000));
    CHECK(m.row_has(EDIT_Y, "10 PRINT \"A\""));
    CHECK(m.row_has(EDIT_Y + 1, "20 PRINT \"B\""));
    CHECK(m.row_has(EDIT_Y + 2, "30 PRINT \"C\""));
    CHECK(m.row(EDIT_Y + 3).substr(EDIT_X, 70).find_first_not_of(' ') == std::string::npos);
    CHECK(m.row_has(2, "SORTED.BAS"));

    m.with(U_LCTRL, U_N);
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
    REQUIRE(m.until("basic: done\r\n", 10000));
    REQUIRE(prompt(m, 10000));
    const std::vector<uint8_t> got = m.volume_file("GWV.IMG", "SORTED.BAS");
    const std::string want = "10 PRINT \"A\"\r\n20 PRINT \"B\"\r\n30 PRINT \"C\"\r\n";
    CHECK(std::string(got.begin(), got.end()) == want);
    if (std::string(got.begin(), got.end()) != want)
        std::printf("  the file: \"%s\"\n", std::string(got.begin(), got.end()).c_str());
}

int main()
{
    std::printf("the test API %s, kit %s\n", ooe::test_api::version_string().c_str(), KIT.c_str());
    return oodos_test::run_all();
}
