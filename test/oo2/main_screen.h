/**
 * @file main_screen.h
 * @brief The main screen's shell, for the tests that run OOBASIC on its display (oobasic#29).
 * @copyright Copyright (c) 2026 Jefferson J. Hunt (MIT)
 *
 * From OODOS 2.13 (oodos#95) the main screen with the USB keyboard is one terminal and COM1 another, each with its
 * own shell: a program started on COM1 is COM1's and can't have the display. The tests that read OOBASIC's screen
 * start it at the main screen's shell, typed on the USB keyboard, and wait for that shell's prompt on the screen.
 * Before 2.13 the one shell had both, so these work on either.
 */
#pragma once

#include "kernel_rig.h"

#include <algorithm>
#include <string>
#include <vector>

namespace main_screen
{
    using namespace oodos_rig;

    /// The screen's rows as the rig reads them (the layer shown), the blank ones at its foot dropped.
    inline std::vector<std::string> shell_rows(const Boot &m)
    {
        std::vector<std::string> v;
        const std::string s = m.rig.screen_text();
        for (size_t i = 0; i < s.size();)
        {
            const size_t j = s.find('\n', i);
            v.push_back(s.substr(i, j == std::string::npos ? std::string::npos : j - i));
            i = j == std::string::npos ? s.size() : j + 1;
        }
        while (!v.empty() && v.back().empty())
            v.pop_back();
        return v;
    }

    /// The screen's text, its rows joined: a row as wide as the screen (80) went on into the next (a line longer than a
    /// row, wrapped), so no line's end after it.
    inline std::string shell_text(const Boot &m)
    {
        std::string s;
        for (const std::string &r : shell_rows(m))
            s += r + (r.size() == 80 ? "" : "\n");
        return s;
    }

    /// `row` a shell's prompt: a folder ("NAME:/...") and '>', the trailing space the screen's row doesn't keep.
    inline bool is_prompt(const std::string &row)
    {
        return row.size() > 2 && row.back() == '>' && row.find(":/") != std::string::npos;
    }

    /// The main screen's shell at its prompt now: the screen's last row its prompt.
    inline bool at_prompt(const Boot &m)
    {
        const std::vector<std::string> v = shell_rows(m);
        return !v.empty() && is_prompt(v.back());
    }

    /// Run until `done` is true, in `limit_ms` of the machine's time.
    template <typename F> bool shell_wait(Boot &m, F done, unsigned limit_ms)
    {
        for (unsigned t = 0; t <= limit_ms; t += 10)
        {
            if (done())
                return true;
            m.rig.run_for(ms(10));
        }
        return done();
    }

    /// The main screen's shell at its prompt: the screen's last row its prompt, in `limit_ms` of the machine's time.
    inline bool shell_prompt(Boot &m, unsigned limit_ms = 30000)
    {
        if (shell_wait(m, [&] { return at_prompt(m); }, limit_ms))
            return true;
        std::printf("  no prompt on the main screen:\n%s\n", m.rig.screen_text().c_str());
        return false;
    }

    /// How many times the screen's text holds `text`.
    inline unsigned shell_count(const Boot &m, const std::string &text)
    {
        const std::string s = shell_text(m);
        unsigned n = 0;
        for (size_t at = s.find(text); at != std::string::npos; at = s.find(text, at + 1))
            ++n;
        return n;
    }

    /// The screen's text holds `text` more than `before` times, in `limit_ms` of the machine's time (REQUIREd): the
    /// last such line, from `text` to its end. With `whole`, once the shell's prompt has come after it: its line then
    /// all the rows up to the prompt, as one (a row is 80 columns, its trailing spaces cut, and a longer line goes on
    /// into the next).
    inline std::string shell_more(Boot &m, const std::string &text, unsigned before, unsigned limit_ms = 30000,
                                  bool whole = false)
    {
        const bool got = shell_wait(m, [&] { return shell_count(m, text) > before && (!whole || at_prompt(m)); },
                                    limit_ms);
        if (!got)
            std::printf("  no \"%s\" on the main screen:\n%s\n", text.c_str(), m.rig.screen_text().c_str());
        REQUIRE(got);
        if (!whole)
        {
            const std::string s = shell_text(m);
            const size_t at = s.rfind(text);
            return s.substr(at, s.find('\n', at) - at);
        }
        const std::vector<std::string> v = shell_rows(m);
        size_t i = v.size() - 1;
        while (i > 0 && v[i - 1].find(text) == std::string::npos)
            --i;
        REQUIRE(i > 0);
        std::string line = v[i - 1].substr(v[i - 1].find(text));
        for (size_t j = i; j + 1 < v.size(); ++j)
            line = line + std::string(80 - std::min<size_t>(80, v[j - 1].size()), ' ') + v[j];
        return line;
    }

    /// `line` typed on the USB keyboard at the main screen's shell, once it is at its prompt; COM1's output so far
    /// cleared from `out`, as command() does. The test API types it exactly as written.
    inline void shell_command(Boot &m, const std::string &line)
    {
        REQUIRE(shell_prompt(m));
        m.rig.take_output();
        m.out.clear();
        m.seen = 0;
        REQUIRE(m.rig.type_usb(line + "\r"));
    }

    // ---- (oobasic#38) waits on a state, in place of a fixed time ---------------------------------------------------

    /// One key on the USB keyboard, `mod` (0 none) held round it: each change (the modifier down, the key down, the
    /// key up, the modifier up) read by the kernel before the next (keys_sent: kernel_rig.h's usb_idle), as a user's
    /// fingers make them one after another. Whatever the key asks for may still be under way.
    inline void usb_tap(Boot &m, uint8_t usage, uint8_t mod = 0)
    {
        if (mod)
        {
            REQUIRE(m.rig.usb_key(mod, true));
            REQUIRE(keys_sent(m));
        }
        REQUIRE(m.rig.usb_key(usage, true));
        REQUIRE(keys_sent(m));
        REQUIRE(m.rig.usb_key(usage, false));
        REQUIRE(keys_sent(m));
        if (mod)
        {
            REQUIRE(m.rig.usb_key(mod, false));
            REQUIRE(keys_sent(m));
        }
    }

    /// Text typed on the USB keyboard, as written (the test API's US layout), and read by the kernel (keys_sent):
    /// what the keys ask for may still be under way (a program run goes on running).
    inline void usb_text(Boot &m, const std::string &text)
    {
        REQUIRE(m.rig.type_usb(text));
        REQUIRE(keys_sent(m));
    }

    /// OOBASIC done with what it was given, and the screen holding what it drew: the machine quiet (kernel_rig.h's
    /// settle: OOBASIC asleep on its next key, the kernel and every program idle), then the video card idle
    /// (video_card_idle: every command it was sent carried out, so its registers and memory read as drawn).
    /// `limit_ms` of the machine's time for each.
    inline bool basic_done(Boot &m, unsigned limit_ms = 15000)
    {
        if (!settle(m, limit_ms))
            return false;
        if (run_until(m, [&] { return video_card_idle(m.rig); }, limit_ms))
            return true;
        std::printf("  the video card not idle in %u ms\n", limit_ms);
        return false;
    }

    /// `text` typed on the USB keyboard and Enter, at OOBASIC's prompt (or a line its editor holds), and the line
    /// done (basic_done, REQUIREd, `limit_ms` at most): a statement's work, or a program's run to its end.
    inline void basic_line(Boot &m, const std::string &text, unsigned limit_ms = 15000)
    {
        usb_text(m, text + "\r");
        REQUIRE(basic_done(m, limit_ms));
    }
} // namespace main_screen

namespace main_screen
{
    /// `line` typed at the main screen's shell (shell_command), and its prompt again after it: the rows it printed
    /// between its own row (the last ending with it) and the prompt.
    inline std::vector<std::string> shell_line(Boot &m, const std::string &line, unsigned limit_ms = 30000)
    {
        shell_command(m, line);
        std::vector<std::string> said;
        const bool got = shell_wait(m, [&] {
            const std::vector<std::string> v = shell_rows(m);
            for (size_t i = v.size(); i-- > 0;)
                if (v[i].size() >= line.size() + 2 && v[i].compare(v[i].size() - line.size() - 2, std::string::npos, "> " + line) == 0)
                {
                    if (i + 1 >= v.size() || !is_prompt(v.back()))
                        return false;
                    said.assign(v.begin() + static_cast<long>(i) + 1, v.end() - 1);
                    return true;
                }
            return false;
        }, limit_ms);
        if (!got)
            std::printf("  no \"%s\" and the prompt after it on the main screen:\n%s\n", line.c_str(),
                        m.rig.screen_text().c_str());
        REQUIRE(got);
        return said;
    }
} // namespace main_screen
