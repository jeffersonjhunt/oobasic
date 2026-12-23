/**
 * @file test_ooap.cpp
 * @brief OOBASIC on OODOS 2.x, stage GW6 (oobasic issue 2): single precision's +, -, * and / on the OO-AP, the OO-2's
 * optional math card, when it is fitted and OOBASIC holds it (OEMAP.ASM), the CPU's when it isn't, the same answers.
 * @copyright Copyright (c) 2026 Jefferson J. Hunt (MIT)
 *
 * The card is GW2's (card.img), OOBASIC typed at the shell in the console's mode, as ob_console runs it; the OO-AP is
 * fitted by the test API's set_ooap(), off by default (the owner's answer 9). T5, the issue's cases:
 *   - ooap's test vectors for FADD, FSUB, FMUL and FDIV in MBF mode with SINGLE (MBF32, its `edge` and `basic` sets, at
 *     the ooap commit oodos's oodos2/ooap.pin names) and GW-BASIC's answers to the same operands (ooap's gwbasic/, its
 *     contract (d)) run through OOBASIC's +, -, * and / by a BASIC program (CVS in, MKS$ out), the card off and on:
 *     every result bit for bit the data's (a 0 is its exponent byte alone, as the data write it), and everything the
 *     two runs print, Overflow's and Division by zero's messages too, the same;
 *   - the test programs (test/programs, T2's) run with the card off and on, each printing the same, and what PC-BASIC
 *     or the source prints;
 *   - with the card on, OOBASIC holds it (OODOS's own record of the holder, ooap.s's ap_own) and its answers are the
 *     card's (its OPBUF after a product); with it off, no one does;
 *   - a failing card refused (its firmware never up: OODOS's E_IO; firmware of another major: E_NODEV): no one holds
 *     it, nothing is said, and the CPU's arithmetic is right;
 *   - a card another program holds (OBHOOK.816 with -A, obhook.c): "OO-AP in use" said, and the CPU's arithmetic.
 *   - the card's answers used: a loop of single precision's arithmetic takes fewer of the machine's cycles with the
 *     card on than off (a relation between two runs, no figure).
 * The cycles of a loop of single-precision arithmetic with the card off and on are a measurement (OODOS_MEASURE=1),
 * said, not checked.
 */

#include "kernel_rig.h"

#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <dirent.h>
#include <fstream>
#include <sstream>
#include <string>
#include <vector>

using namespace oodos_rig;

namespace
{
    const std::string GWCARD = OOBASIC_CARD;
    const std::string PROGRAMS = OOBASIC_PROGRAMS;
    const std::string VECTORS = OOBASIC_OOAP_VECTORS;
    const std::string GWDATA = OOBASIC_OOAP_GWBASIC;
    const std::string OK = "Ok\r\n";
    constexpr unsigned GW_ID = 3; // the shell is ID 2, the program it runs 3
    constexpr uint8_t MODULE = 5;
    constexpr uint32_t OOAP = 0xF85000, OPBUF = 0x08, DP_FWVER = 0x08A; // (ooap's host contract; the protocol's)
    constexpr unsigned HEADER = 128, REC = 96;

    std::string text_of(const std::string &path)
    {
        std::ifstream f(path, std::ios::binary);
        std::stringstream s;
        s << f.rdbuf();
        return s.str();
    }

    /// The kit booted from card.img to the shell's prompt, its video card floated (OOBASIC in the console's mode, as
    /// ob_console runs it), the OO-AP fitted if `on`; `fault` (if given) applied to the card before the prompt.
    struct Ob : Boot
    {
        explicit Ob(bool on, Rig::FaultId (*fault)(Rig &) = nullptr) : Boot(card_media(GWCARD))
        {
            if (on)
            {
                rig.set_ooap(true);
                if (!rig.load_kit(KIT) || !rig.insert_sd(card_media(GWCARD)) || !rig.add_labels(LABELS))
                {
                    std::printf("  %s\n", rig.error().c_str());
                    REQUIRE(false);
                }
            }
            rig.fault_floating(0x9000, 0x1000, ooe::emu::Space::Io);
            if (fault)
                REQUIRE(fault(rig) != 0);
            REQUIRE(prompt(*this));
        }

        /// ooap.s's ap_own: the card's holder's process ID, 0 none.
        uint8_t owner() const
        {
            const auto a = rig.label_long("ap_own");
            REQUIRE(a.has_value());
            return rig.peek_physical(*a);
        }

        /// OOBASIC typed at the shell's prompt, and its first Ok waited for.
        void start()
        {
            command(*this, "OOBASIC");
            REQUIRE(until(OK, 60000));
        }
        /// `line` typed at OOBASIC's prompt and the next Ok waited for: what was said between the line's echo and the Ok.
        std::string say(const std::string &line, unsigned limit_ms = 60000, const std::string &first = "")
        {
            rig.take_output();
            out.clear();
            seen = 0;
            rig.type(first + line + "\r");
            if (!until(OK, limit_ms))
                return "<no Ok>";
            const size_t echo = out.find("\r\n");
            const size_t from = echo == std::string::npos ? 0 : echo + 2;
            const size_t ok = out.rfind(OK);
            return out.substr(from, ok - from);
        }
        /// A program typed in after NEW, then RUN: what it printed.
        std::string run(const std::string &program, unsigned limit_ms = 600000)
        {
            REQUIRE(say("NEW", 60000, "\x15") == ""); // ^U first: a Syntax error's line, put up to edit, rubbed out
            std::istringstream in(program);
            std::string l;
            while (std::getline(in, l)) // a line at a time, its echo waited for
            {
                if (!l.empty() && l.back() == '\r')
                    l.pop_back();
                if (l.empty())
                    continue;
                rig.type(l + "\r");
                REQUIRE(until(l + "\r", 10000));
            }
            return say("RUN", limit_ms);
        }
    };

    Rig::FaultId never_ready(Rig &rig) { return rig.fault_dp_never_ready(MODULE); }
    Rig::FaultId other_major(Rig &rig) { return rig.fault_dp_register(MODULE, DP_FWVER, 0x00, 0x7F); }

    bool has(const std::string &o, const std::string &text)
    {
        const bool got = o.find(text) != std::string::npos;
        if (!got)
            std::printf("  no \"%s\" in:\n%s\n", text.c_str(), o.c_str());
        return got;
    }

    // ---- ooap's vectors and GW-BASIC's answers ------------------------------------------------------------------

    struct Rec
    {
        std::string a, b; ///< the operands, MBF32 as 8 hex digits in memory order (MKS$'s)
        std::string want; ///< the result, the same; a 0 as its exponent byte alone, 00000000
    };

    std::string hex(const uint8_t *p, size_t n)
    {
        std::string s;
        char t[3];
        for (size_t i = 0; i < n; ++i)
        {
            std::snprintf(t, sizeof t, "%02X", p[i]);
            s += t;
        }
        return s;
    }
    /// An MBF32 as the data write it: exponent 0 is 0, every byte.
    std::string mbf_value(const std::string &h) { return h.substr(6, 2) == "00" ? "00000000" : h; }

    /// The records of a file of ooap's contract (c) (a vectors file) or (d) (GW-BASIC's), MBF32 and SINGLE's.
    std::vector<Rec> records(const std::string &path)
    {
        const std::string d = text_of(path);
        if (d.size() < HEADER)
            std::printf("  no file %s\n", path.c_str());
        REQUIRE(d.size() >= HEADER);
        const auto *u = reinterpret_cast<const uint8_t *>(d.data());
        const unsigned n = u[20] | u[21] << 8 | u[22] << 16 | static_cast<unsigned>(u[23]) << 24;
        REQUIRE(u[18] == 0x80 && u[19] == 6); // MBF with SINGLE, MBF32
        REQUIRE(d.size() >= HEADER + n * REC);
        std::vector<Rec> r;
        for (unsigned i = 0; i < n; ++i)
        {
            const uint8_t *p = u + HEADER + i * REC;
            REQUIRE(p[38] == 6);
            r.push_back({hex(p + 4, 4), hex(p + 12, 4), mbf_value(hex(p + 20, 4))});
        }
        return r;
    }

    /// The BASIC program that runs `recs` through operation `k` (1 +, 2 -, 3 *, 4 /), A op B, and prints each result
    /// as MKS$'s 4 bytes in hex, a line each.
    std::string program(unsigned k, const std::vector<Rec> &recs)
    {
        std::string p = "10 DEFINT I-N\n"
                        "20 DEF FNC$(X$)=CHR$(VAL(\"&H\"+MID$(X$,1,2)))+CHR$(VAL(\"&H\"+MID$(X$,3,2)))+"
                        "CHR$(VAL(\"&H\"+MID$(X$,5,2)))+CHR$(VAL(\"&H\"+MID$(X$,7,2)))\n"
                        "30 READ K,N\n"
                        "40 FOR I=1 TO N:READ S$:A!=CVS(FNC$(LEFT$(S$,8))):B!=CVS(FNC$(RIGHT$(S$,8)))\n"
                        "50 ON K GOSUB 100,110,120,130\n"
                        "60 R$=MKS$(C!):FOR J=1 TO 4:PRINT RIGHT$(\"0\"+HEX$(ASC(MID$(R$,J,1))),2);:NEXT:PRINT:NEXT:END\n"
                        "100 C!=A!+B!:RETURN\n"
                        "110 C!=A!-B!:RETURN\n"
                        "120 C!=A!*B!:RETURN\n"
                        "130 C!=A!/B!:RETURN\n";
        p += "1000 DATA " + std::to_string(k) + "," + std::to_string(recs.size()) + "\n";
        unsigned line = 1010;
        for (size_t i = 0; i < recs.size(); i += 8, line += 10)
        {
            p += std::to_string(line) + " DATA ";
            for (size_t j = i; j < std::min(recs.size(), i + 8); ++j)
                p += (j > i ? "," : "") + recs[j].a + recs[j].b;
            p += "\n";
        }
        return p;
    }

    /// The lines of `o` that are a result: 8 hex digits.
    std::vector<std::string> results(const std::string &o)
    {
        std::vector<std::string> r;
        std::istringstream in(o);
        std::string l;
        while (std::getline(in, l))
        {
            if (!l.empty() && l.back() == '\r')
                l.pop_back();
            if (l.size() == 8 && l.find_first_not_of("0123456789ABCDEF") == std::string::npos)
                r.push_back(l);
        }
        return r;
    }

    const char *const OPS[] = {"fadd", "fsub", "fmul", "fdiv"};
    const char *const SETS[] = {"edge", "basic"};

    /// Each set's and operation's program run, the card `on` or off: what each printed, in order.
    std::vector<std::string> vectors_run(bool on)
    {
        Ob m(on);
        m.start();
        CHECK(m.owner() == (on ? GW_ID : 0));
        std::vector<std::string> outs;
        for (const char *set : SETS)
            for (unsigned k = 0; k < 4; ++k)
                outs.push_back(m.run(program(k + 1, records(VECTORS + "/" + set + "/" + OPS[k] + "-mbf-single-mbf32.vec"))));
        return outs;
    }

    /// test/programs' names, sorted.
    std::vector<std::string> program_names()
    {
        std::vector<std::string> names;
        if (DIR *d = opendir(PROGRAMS.c_str()))
        {
            while (const dirent *e = readdir(d))
            {
                const std::string n = e->d_name;
                if (n.size() > 4 && n.compare(n.size() - 4, 4, ".bas") == 0)
                    names.push_back(n.substr(0, n.size() - 4));
            }
            closedir(d);
        }
        std::sort(names.begin(), names.end());
        return names;
    }

    /// What PC-BASIC prints for test program `n` (its .out), or the source (its .differ), as ob_console's T2 has it.
    std::string want_of(const std::string &n)
    {
        std::string want = text_of(PROGRAMS + "/" + n + ".out");
        want.erase(std::remove(want.begin(), want.end(), '\xff'), want.end());
        const std::string differ = text_of(PROGRAMS + "/" + n + ".differ");
        if (!differ.empty())
        {
            std::istringstream in(differ);
            std::string l;
            std::getline(in, l); // "# why"
            want.clear();
            while (std::getline(in, l))
                want += l + "\r\n";
        }
        return want;
    }

    /// A loop of single precision's four operations, for the cycles it takes.
    const std::string LOOP = "10 X!=1.5:Y!=.7\n"
                             "20 FOR I%=1 TO 300:X!=X!*Y!+X!/3!-Y!:NEXT\n"
                             "30 PRINT X!\n";

    /// `p` run with the card `on` or off: its output, and the machine's cycles from RUN typed to the next Ok.
    std::pair<std::string, uint64_t> timed(bool on, const std::string &p)
    {
        Ob m(on);
        m.start();
        m.run(p); // (typed in, and run once)
        const uint64_t c0 = m.rig.cycles();
        const std::string o = m.say("RUN", 600000);
        return {o, m.rig.cycles() - c0};
    }
} // namespace

TEST(t5_ooap_s_vectors_and_gw_basic_s_answers_through_the_four_operations_card_off_and_on_bit_for_bit)
{
    const std::vector<std::string> off = vectors_run(false), on = vectors_run(true);
    REQUIRE(off.size() == 8 && on.size() == 8);
    unsigned i = 0, n = 0, bad = 0;
    for (const char *set : SETS)
        for (unsigned k = 0; k < 4; ++k, ++i)
        {
            const std::string name = std::string(set) + "/" + OPS[k];
            const auto v = records(VECTORS + "/" + name + "-mbf-single-mbf32.vec");
            const auto g = records(GWDATA + "/" + name + "-mbf32.gwb");
            REQUIRE(v.size() == g.size());
            CHECK(off[i] == on[i]); // everything said, the messages too
            if (off[i] != on[i])
                std::printf("  %s: the card off printed\n%s\n  and on\n%s\n", name.c_str(), off[i].c_str(),
                            on[i].c_str());
            for (const auto *o : {&off[i], &on[i]})
            {
                const auto r = results(*o);
                CHECK(r.size() == v.size());
                for (size_t j = 0; j < std::min(r.size(), v.size()); ++j, ++n)
                {
                    REQUIRE(v[j].a == g[j].a && v[j].b == g[j].b); // (the same operands)
                    const std::string got = mbf_value(r[j]);
                    if (got != v[j].want || got != g[j].want)
                    {
                        ++bad;
                        std::printf("  %s #%zu card %s: %s op %s = %s, the vectors' %s, GW-BASIC's %s\n", name.c_str(), j,
                                    o == &off[i] ? "off" : "on", v[j].a.c_str(), v[j].b.c_str(), r[j].c_str(),
                                    v[j].want.c_str(), g[j].want.c_str());
                    }
                }
            }
        }
    std::printf("  T5: %u results, %u not the data's\n", n, bad);
    CHECK(n > 0);
    CHECK(bad == 0);
}

TEST(t5_the_test_programs_print_the_same_with_the_card_off_and_on)
{
    const auto names = program_names();
    std::printf("  %zu programs in %s\n", names.size(), PROGRAMS.c_str());
    REQUIRE(!names.empty());
    std::vector<std::string> off;
    {
        Ob m(false);
        m.start();
        for (const std::string &n : names)
            off.push_back(m.run(text_of(PROGRAMS + "/" + n + ".bas")));
    }
    Ob m(true);
    m.start();
    CHECK(m.owner() == GW_ID);
    unsigned differ = 0, wrong = 0;
    for (size_t i = 0; i < names.size(); ++i)
    {
        const std::string on = m.run(text_of(PROGRAMS + "/" + names[i] + ".bas"));
        if (on != off[i])
        {
            ++differ;
            std::printf("  %s: the card off printed\n%s\n  and on\n%s\n", names[i].c_str(), off[i].c_str(), on.c_str());
        }
        if (on != want_of(names[i]))
        {
            ++wrong;
            std::printf("  %s with the card on: got\n%s\n  want\n%s\n", names[i].c_str(), on.c_str(),
                        want_of(names[i]).c_str());
        }
    }
    std::printf("  T5: %zu programs, %u differ between the card off and on, %u not as they should print\n",
                names.size(), differ, wrong);
    CHECK(differ == 0);
    CHECK(wrong == 0);
}

TEST(with_the_card_on_oobasic_holds_it_and_the_answers_are_the_card_s_off_no_one_does)
{
    {
        Ob m(true);
        m.start();
        CHECK(m.owner() == GW_ID);
        // The product is the last arithmetic before the Ok (the constants were read first): its MKS$ in OPBUF, which
        // only the card's FST writes.
        CHECK(m.say("A!=1.5:B!=2.25:C!=A!*B!") == "");
        std::vector<uint8_t> op;
        for (uint32_t i = 0; i < 4; ++i)
            op.push_back(m.rig.peek_cpu(OOAP + OPBUF + i));
        CHECK(hex(op.data(), 4) == "00005882"); // 3.375
        CHECK(m.say("PRINT C!") == " 3.375 \r\n");
        command(m, "SYSTEM");
        REQUIRE(prompt(m));
        CHECK(m.owner() == 0); // given back at its end
    }
    {
        Ob m(false);
        m.start();
        CHECK(m.owner() == 0);
        CHECK(m.say("PRINT 1.5*2.25") == " 3.375 \r\n");
    }
}

TEST(a_failing_card_is_refused_and_the_cpu_does_the_arithmetic)
{
    const std::string line = "PRINT 1.5*2.25;1/3;2.5-4;1E+38*10;1/0";
    std::string cpu;
    {
        Ob m(false);
        m.start();
        cpu = m.say(line);
    }
    CHECK(has(cpu, " 3.375 ") && has(cpu, "Overflow") && has(cpu, "Division by zero"));
    for (auto fault : {never_ready, other_major})
    {
        Ob m(true, fault);
        m.start();
        CHECK(m.out.find("OO-AP") == std::string::npos); // nothing said
        CHECK(m.owner() == 0);
        CHECK(m.say(line) == cpu);
    }
}

TEST(a_card_another_program_holds_is_said_in_use_and_the_cpu_does_the_arithmetic)
{
    Ob m(true);
    // OBHOOK.816 takes the card (-A), then runs OOBASIC with a program that isn't there: it starts, says what it found,
    // and ends.
    command(m, "OBHOOK -A SYSTEM:/NONE.BAS");
    REQUIRE(m.until("obhook: code", 60000));
    REQUIRE(prompt(m));
    CHECK(has(m.out, "obhook: ap 0\r\n"));
    CHECK(has(m.out, "OO-AP in use\r\n"));
    CHECK(has(m.out, "File not found"));
    CHECK(m.owner() == 0); // OBHOOK's, given back at its end
}

// The card's answers are used: the same loop takes fewer of the machine's cycles with the card on than off (a relation
// between two runs of the emulated machine, never a figure; the figures are the measurement's, below).
TEST(the_card_on_takes_fewer_cycles_than_the_cpu_for_the_same_loop)
{
    const auto [o0, c0] = timed(false, LOOP);
    const auto [o1, c1] = timed(true, LOOP);
    CHECK(o0 == o1);
    CHECK(c1 < c0);
}

MEASURE(the_cycles_of_single_precision_arithmetic_with_the_card_off_and_on)
{
    const auto [o0, c0] = timed(false, LOOP);
    const auto [o1, c1] = timed(true, LOOP);
    CHECK(o0 == o1);
    std::printf("  %s: printed %s; %llu cycles with the card off, %llu on\n", "300 rounds of *, +, / and -",
                o0.substr(0, o0.find('\r')).c_str(), static_cast<unsigned long long>(c0), static_cast<unsigned long long>(c1));
}

int main()
{
    std::printf("the test API %s, kit %s\n", ooe::test_api::version_string().c_str(), KIT.c_str());
    return oodos_test::run_all();
}
