/**
 * @file run816.cpp
 * @brief Runs OOBASIC's test link on ooe-6502's 65816 core, as OODOS 2.x would run the program.
 * @copyright Copyright (c) 2026 Jefferson J. Hunt (MIT)
 *
 *   run816 LINK [--load ADDR:FILE]... [--dump ADDR:LEN:FILE]... [--count ADDR]... [--outcount ADDR]
 *               [--max N] [--input FILE] [--trace N]
 *   run816 LINK --ooap-operands IN.vec --out OUT.gwb --commit HEX40 --build NAME [--max N]
 *
 * LINK.a and LINK.b are the link's two code banks, the test harness (harness.s) first in A. They load at banks $02 and
 * $03, and the workspace is bank $01: DBR, so a 16-bit address of --load, --dump and --outcount is the workspace's.
 * The direct page and the stack are bank 0's: D = 0, S = $01FF. It starts at $02:0000 in native mode with 8-bit
 * registers.
 *
 * OODOS 2.x's one entry, OS_CALL ($00:F800, JSL; the function in X, 16-bit registers), is answered here, not run, for
 * the console group alone; anything else stops the run, an error:
 *
 *   $0001 OS_EXIT     stop
 *   $0100 CON_OUT     A's low byte, to stdout
 *   $0101 CON_IN      the next character of --input's lines, each ended by a CR; with none left it stops, as when
 *                     READY asks for another line
 *   $0102 CON_STATUS  no key, A = 0 (--input is read by lines only)
 *
 * Each returns with carry clear, the result in A, as by RTL. STP stops too. Then each --dump writes LEN bytes
 * from the workspace's ADDR to FILE; --count reports how many times PBR:PC reached ADDR (24 bits: the link's
 * labels); --outcount keeps a 16-bit count of the characters output at the workspace's ADDR, so the harness can tell
 * what each vector printed. --trace N: on a run that doesn't stop, the last N instructions' PBR:PC, A, X, Y, S and P,
 * to stderr. Numbers are hex with an optional $ or 0x, except --max and --trace, which are decimal.
 *
 * Everything outside the CPU is 16 MB of RAM.
 *
 * --ooap-operands (ooap's contract (d), its contracts/gwbasic.md): reads a
 * vectors file of ooap's contract (c) (contracts/vectors.md) and writes OUT,
 * the same records answered by GW-BASIC's own routines, through the harness's
 * math vectors (harness.s), PER_RUN a run. Only what contract (d) covers is
 * taken: MBF mode with SINGLE (mode $80), MBF32 operands, and
 *
 *   FADD FSUB FMUL FDIV ($08-$0B)  $FADDS $FSUBS $FMULS $FDIVS: A op B
 *   FINT ($10), FTRUNC ($11)       INT, FIX ($INT, FIXER) of B
 *   FLD ($01) from MBF32           CDBL ($CDS) of A: its records to MBF64
 *   FLD ($01) from MBF64           CSNG ($CSD) of A: its records to MBF32
 *   FTOA ($30)                     STR$ ($FOUT) of A: the text, sign or space first
 *   ATOF ($31)                     VAL (CHRGTR, $FINDB) of the text, then $FS
 *
 * FLD's other records (the formats GW-BASIC hasn't) are left out, so OUT
 * may hold fewer records than IN; anything else contract (d) doesn't cover
 * is refused (exit 2). OUT's header is contract (d)'s: the magic OOAPGWB,
 * --commit (this repository's) at +32, --build (the sign-on's name) at +72,
 * the source 2, the mode's version 1 and IN's CRC-32 at +106. A record keeps
 * IN's operation, mode, formats, operands and text, and holds GW-BASIC's
 * answer, exactness 0, no cycles. ERRCODE is what GW-BASIC printed or raised:
 * "Overflow" OVF, "Division by zero" DZ, an Illegal function call OPERR; an
 * underflow is GW-BASIC's silent 0 (no UNF). A result with exponent 0 is
 * written as 0, every byte, as a store of 0 is.
 */

#include "cpu65816.h"

#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <string>
#include <vector>

using namespace ooe::emu;

namespace
{
    class FlatBus : public Bus
    {
    public:
        FlatBus() : mem_(1u << 24, 0) {}
        uint8_t read(uint16_t addr) override { return mem_[addr]; }
        void write(uint16_t addr, uint8_t data) override { mem_[addr] = data; }
        uint8_t peek(uint16_t addr) const override { return mem_[addr]; }
        uint8_t read_long(uint32_t addr) override { return mem_[addr & 0xFFFFFF]; }
        void write_long(uint32_t addr, uint8_t data) override { mem_[addr & 0xFFFFFF] = data; }
        uint8_t peek_long(uint32_t addr) const override { return mem_[addr & 0xFFFFFF]; }

        uint8_t &at(uint32_t addr) { return mem_[addr & 0xFFFFFF]; }

    private:
        std::vector<uint8_t> mem_;
    };

    constexpr uint32_t BANK_A = 0x020000;
    constexpr uint32_t BANK_B = 0x030000;
    constexpr uint32_t WS = 0x010000; // the workspace's bank (DBR)
    constexpr uint32_t OS_CALL = 0x00F800;

    unsigned long parse_hex(const std::string &s)
    {
        std::string t = s;
        if (!t.empty() && t[0] == '$')
            t = t.substr(1);
        return std::strtoul(t.c_str(), nullptr, 16);
    }

    bool read_file(const std::string &path, std::vector<uint8_t> &bytes)
    {
        std::ifstream in(path, std::ios::binary);
        if (!in)
        {
            std::fprintf(stderr, "run816: cannot read %s\n", path.c_str());
            return false;
        }
        bytes.assign(std::istreambuf_iterator<char>(in), std::istreambuf_iterator<char>());
        return true;
    }

    bool put(FlatBus &bus, uint32_t addr, const std::vector<uint8_t> &bytes, const std::string &what)
    {
        if ((addr & 0xFFFF) + bytes.size() > 0x10000)
        {
            std::fprintf(stderr, "run816: %s does not fit at $%06X\n", what.c_str(), addr);
            return false;
        }
        for (size_t i = 0; i < bytes.size(); ++i)
            bus.at(static_cast<uint32_t>(addr + i)) = bytes[i];
        return true;
    }

    bool load(FlatBus &bus, uint32_t addr, const std::string &path)
    {
        std::vector<uint8_t> bytes;
        return read_file(path, bytes) && put(bus, addr, bytes, path);
    }

    // The link's two code banks.
    bool load_program(FlatBus &bus, const std::string &link)
    {
        return load(bus, BANK_A, link + ".a") && load(bus, BANK_B, link + ".b");
    }

    uint32_t ws(unsigned long addr) { return WS | static_cast<uint32_t>(addr & 0xFFFF); }

    struct Dump
    {
        uint32_t addr;
        size_t len;
        std::string path;
    };

    struct Count
    {
        uint32_t addr;
        unsigned long hits;
    };
    struct Run
    {
        unsigned long long max_steps = 2'000'000'000ULL;
        std::vector<Count> counts;
        long outcount = -1;
        std::string input;              // --input's lines, each ended by a CR, for CON_IN
        size_t trace_n = 0;             // --trace's instructions
        std::string *capture = nullptr; // where the console's output goes, if not stdout
        unsigned long long steps = 0, cycles = 0;
    };

    // Run the program loaded, from its first byte, until it stops.
    int run(FlatBus &bus, Run &o)
    {
        Cpu65816 cpu(bus);
        Registers816 start;
        start.pc = 0;
        start.pbr = BANK_A >> 16;
        start.dbr = WS >> 16;
        start.d = 0;
        start.s = 0x01FF;
        start.p = Cpu65816::FLAG_M | Cpu65816::FLAG_X | Cpu65816::FLAG_I;
        start.e = false;
        cpu.set_regs(start);

        size_t next = 0, trace_at = 0;
        std::vector<Registers816> o_trace(o.trace_n);
        unsigned long long steps = 0;
        bool done = false;
        auto counted = [&](unsigned n) {
            if (o.outcount < 0)
                return;
            const uint32_t at = ws(static_cast<unsigned long>(o.outcount));
            const unsigned c = (bus.at(at) | (bus.at(ws(at + 1)) << 8)) + n;
            bus.at(at) = static_cast<uint8_t>(c);
            bus.at(ws(at + 1)) = static_cast<uint8_t>(c >> 8);
        };
        for (; steps < o.max_steps && !done; ++steps)
        {
            Registers816 r = cpu.regs();
            const uint32_t pc = static_cast<uint32_t>(r.pbr) << 16 | r.pc;
            for (Count &c : o.counts)
                if (pc == c.addr)
                    ++c.hits;
            if (pc == OS_CALL)
            {
                const auto arg = static_cast<uint8_t>(r.a);
                switch (r.x)
                {
                case 0x0001:
                    done = true;
                    break;
                case 0x0100:
                    if (o.capture)
                        o.capture->push_back(static_cast<char>(arg));
                    else
                        std::fputc(arg, stdout);
                    counted(1);
                    r.a = 0;
                    break;
                case 0x0101:
                    if (next >= o.input.size())
                    {
                        done = true;
                        break;
                    }
                    r.a = static_cast<uint8_t>(o.input[next++]);
                    break;
                case 0x0102:
                    r.a = 0;
                    break;
                default:
                    std::fprintf(stderr, "run816: OS_CALL function $%04X is not answered here\n", r.x);
                    return 1;
                }
                if (done)
                    break;
                // Back as by RTL: the return address less one and its bank, from the stack in bank 0.
                const uint16_t lo = bus.at(static_cast<uint16_t>(r.s + 1));
                const uint16_t hi = bus.at(static_cast<uint16_t>(r.s + 2));
                r.pbr = bus.at(static_cast<uint16_t>(r.s + 3));
                r.s = static_cast<uint16_t>(r.s + 3);
                r.pc = static_cast<uint16_t>(((hi << 8) | lo) + 1);
                r.p = static_cast<uint8_t>(r.p & ~Cpu65816::FLAG_C);
                cpu.set_regs(r);
                continue;
            }
            if (o.trace_n)
                o_trace[trace_at++ % o.trace_n] = r;
            if (r.e)
            {
                std::fprintf(stderr, "run816: emulation mode at $%06X\n", pc);
                return 1;
            }
            cpu.step();
            if (cpu.state() == Cpu65816::State::Stopped)
                break;
        }
        std::fflush(stdout);

        if (steps >= o.max_steps)
        {
            const Registers816 &r = cpu.regs();
            std::fprintf(stderr, "run816: no stop within %llu instructions (PC $%02X:%04X)\n", o.max_steps, r.pbr, r.pc);
            for (size_t k = trace_at > o.trace_n ? trace_at - o.trace_n : 0; k < trace_at; ++k)
            {
                const Registers816 &t = o_trace[k % o.trace_n];
                std::fprintf(stderr, "  $%02X:%04X A=%04X X=%04X Y=%04X S=%04X P=%02X DBR=%02X\n", t.pbr, t.pc, t.a, t.x, t.y,
                             t.s, t.p, t.dbr);
            }
            return 1;
        }
        o.steps = steps;
        o.cycles = static_cast<unsigned long long>(cpu.cycles());
        return 0;
    }

    // --- --ooap-operands: ooap's contract (d) -----------------------------------------------------

    // ooap's codes: the operations (contract (a)'s CMD), the formats, ERRCODE's bits.
    constexpr unsigned OP_FLD = 0x01, OP_FADD = 0x08, OP_FSUB = 0x09, OP_FMUL = 0x0A, OP_FDIV = 0x0B;
    constexpr unsigned OP_FINT = 0x10, OP_FTRUNC = 0x11, OP_FTOA = 0x30, OP_ATOF = 0x31;
    constexpr uint8_t FMT_MBF32 = 6, FMT_MBF64 = 7;
    constexpr uint8_t MODE_MBF_SINGLE = 0x80;
    constexpr uint8_t E_OVF = 0x01, E_DZ = 0x04, E_OPERR = 0x08;
    constexpr size_t HDR = 128, REC = 96;
    constexpr uint8_t MODE_VERSION = 1; // the runner's mode's version, contract (d)'s +105

    // The harness (harness.s): its control block, its vectors, their operations.
    constexpr uint16_t CTRL = 0xCBF0, OUTCNT = 0xCBFE, VECTORS = 0xCC00;
    constexpr size_t VLEN = 80, PER_RUN = 160, TEXTMAX = 23;
    constexpr uint8_t H_ADD = 1, H_SUB = 2, H_MUL = 3, H_DIV = 4, H_INT = 8, H_FIX = 9, H_FOUT = 17, H_CSD = 20;
    constexpr uint8_t H_CDS = 50, H_VAL = 51;
    constexpr uint8_t VT_SNG = 4, VT_DBL = 8;
    // GW-BASIC's error numbers: Illegal function call, Overflow, Division by zero.
    constexpr uint8_t ERR_FC = 5, ERR_OV = 6, ERR_DZ = 11;

    uint32_t crc32(const std::vector<uint8_t> &data)
    {
        uint32_t crc = 0xFFFFFFFFu;
        for (uint8_t b : data)
        {
            crc ^= b;
            for (int k = 0; k < 8; ++k)
                crc = (crc >> 1) ^ (0xEDB88320u & (0u - (crc & 1u)));
        }
        return ~crc;
    }

    unsigned le16(const uint8_t *p) { return static_cast<unsigned>(p[0] | (p[1] << 8)); }
    uint32_t le32(const uint8_t *p)
    {
        return static_cast<uint32_t>(p[0]) | static_cast<uint32_t>(p[1]) << 8 | static_cast<uint32_t>(p[2]) << 16 |
               static_cast<uint32_t>(p[3]) << 24;
    }

    // A record the harness answers: where it came from, and the vector that asks it.
    struct Job
    {
        const uint8_t *rec;
        std::array<uint8_t, VLEN> vec{};
        uint8_t want_typ;
    };

    int ooap_fail(const std::string &in, size_t index, const char *why)
    {
        std::fprintf(stderr, "run816: %s, record %zu: %s\n", in.c_str(), index, why);
        return 2;
    }

    int ooap_mode(const std::string &link, const std::string &in, const std::string &out, const std::string &commit,
                  const std::string &build, unsigned long long max_steps)
    {
        if (commit.size() != 40 || commit.find_first_not_of("0123456789abcdef") != std::string::npos)
        {
            std::fprintf(stderr, "run816: --commit must be 40 lower-case hex digits\n");
            return 2;
        }
        if (build.empty() || build.size() > 32)
        {
            std::fprintf(stderr, "run816: --build must be 1 to 32 characters\n");
            return 2;
        }
        std::vector<uint8_t> vec;
        if (!read_file(in, vec))
            return 2;
        if (vec.size() < HDR || std::memcmp(vec.data(), "OOAPVEC", 8) != 0 || le16(&vec[10]) != HDR ||
            le16(&vec[12]) != REC)
        {
            std::fprintf(stderr, "run816: %s is not a vectors file of contract (c)\n", in.c_str());
            return 2;
        }
        const uint32_t n = le32(&vec[20]);
        if (vec.size() != HDR + REC * static_cast<size_t>(n))
        {
            std::fprintf(stderr, "run816: %s: %u records, but %zu bytes\n", in.c_str(), n, vec.size());
            return 2;
        }
        const unsigned op = le16(&vec[16]);
        const uint8_t mode = vec[18], fmt = vec[19];
        // Contract (d)'s table: MBF mode with SINGLE, MBF32 operands but CSNG's MBF64.
        const bool covered = mode == MODE_MBF_SINGLE &&
                             ((fmt == FMT_MBF32 && (op == OP_FADD || op == OP_FSUB || op == OP_FMUL ||
                                                    op == OP_FDIV || op == OP_FINT || op == OP_FTRUNC ||
                                                    op == OP_FTOA || op == OP_ATOF || op == OP_FLD)) ||
                              (fmt == FMT_MBF64 && op == OP_FLD));
        if (!covered)
        {
            std::fprintf(stderr, "run816: %s: operation $%02X, mode $%02X, format %u: not in contract (d)\n",
                         in.c_str(), op, mode, fmt);
            return 2;
        }

        std::vector<Job> jobs;
        size_t left_out = 0;
        for (size_t i = 0; i < n; ++i)
        {
            const uint8_t *r = &vec[HDR + REC * i];
            if (le16(r) != op || r[2] != mode || r[3] != fmt)
                return ooap_fail(in, i, "its operation, mode or format isn't the header's");
            Job j{r, {}, VT_SNG};
            const uint8_t *a = r + 4, *b = r + 12;
            auto put_single = [&](const uint8_t *x) { std::memcpy(&j.vec[4], x, 4); };
            j.vec[1] = VT_SNG;
            switch (op)
            {
            case OP_FADD:
            case OP_FSUB:
            case OP_FMUL:
            case OP_FDIV:
                if (r[38] != FMT_MBF32)
                    return ooap_fail(in, i, "its result's format isn't MBF32");
                j.vec[0] = static_cast<uint8_t>(H_ADD + (op - OP_FADD));
                put_single(a);
                std::memcpy(&j.vec[12], b, 4);
                break;
            case OP_FINT:
            case OP_FTRUNC:
                if (r[38] != FMT_MBF32)
                    return ooap_fail(in, i, "its result's format isn't MBF32");
                j.vec[0] = op == OP_FINT ? H_INT : H_FIX;
                put_single(b); // a unary command reads B, the source
                break;
            case OP_FLD:
                if (fmt == FMT_MBF32 && r[38] == FMT_MBF64)
                {
                    j.vec[0] = H_CDS;
                    put_single(a);
                    j.want_typ = VT_DBL;
                }
                else if (fmt == FMT_MBF64 && r[38] == FMT_MBF32)
                {
                    j.vec[0] = H_CSD;
                    j.vec[1] = VT_DBL;
                    std::memcpy(&j.vec[4], a, 8);
                }
                else
                {
                    ++left_out; // a format GW-BASIC hasn't, or a load to its own format: not contract (d)'s
                    continue;
                }
                break;
            case OP_FTOA:
                j.vec[0] = H_FOUT;
                put_single(a);
                break;
            case OP_ATOF:
            {
                if (r[38] != FMT_MBF32)
                    return ooap_fail(in, i, "its result's format isn't MBF32");
                const size_t len = strnlen(reinterpret_cast<const char *>(r + 48), 32);
                if (len > TEXTMAX)
                    return ooap_fail(in, i, "its text is longer than the harness's 23 characters");
                j.vec[0] = H_VAL;
                std::memcpy(&j.vec[56], r + 48, len);
                break;
            }
            default:
                return ooap_fail(in, i, "not in contract (d)");
            }
            jobs.push_back(j);
        }

        // The harness runs them, PER_RUN at a time, each run on a fresh image.
        std::vector<uint8_t> result(HDR + REC * jobs.size(), 0);
        size_t zeroed = 0;
        for (size_t start = 0; start < jobs.size(); start += PER_RUN)
        {
            const size_t count = std::min(PER_RUN, jobs.size() - start);
            FlatBus bus;
            std::vector<uint8_t> data;
            for (size_t k = 0; k < count; ++k)
                data.insert(data.end(), jobs[start + k].vec.begin(), jobs[start + k].vec.end());
            const std::vector<uint8_t> ctrl{0, 0, static_cast<uint8_t>(count), static_cast<uint8_t>(count >> 8)};
            if (!load_program(bus, link) || !put(bus, ws(CTRL), ctrl, "the control block") ||
                !put(bus, ws(VECTORS), data, "the vectors"))
                return 2;
            std::string printed;
            Run o;
            o.max_steps = max_steps;
            o.outcount = OUTCNT;
            o.capture = &printed;
            if (run(bus, o))
                return 1;
            size_t at = 0;
            for (size_t k = 0; k < count; ++k)
            {
                const size_t index = start + k;
                const Job &j = jobs[index];
                uint8_t v[VLEN];
                for (size_t m = 0; m < VLEN; ++m)
                    v[m] = bus.at(ws(static_cast<unsigned long>(VECTORS + VLEN * k + m)));
                const std::string said = printed.substr(std::min(at, printed.size()), v[3]);
                at += v[3];
                uint8_t errcode = 0;
                if (said == "Overflow\r\n")
                    errcode = E_OVF;
                else if (said == "Division by zero\r\n")
                    errcode = E_DZ;
                else if (!said.empty())
                    return ooap_fail(in, index, ("GW-BASIC printed something unmapped: " + said).c_str());
                uint8_t *w = &result[HDR + REC * index];
                std::memcpy(w, j.rec, 20);       // the operation, mode, format and operands
                std::memcpy(w + 48, j.rec + 48, 32); // the text in (ATOF's)
                w[38] = j.rec[38];
                if (v[22])
                {
                    // An error GW-BASIC raised: no value; its bit.
                    if (v[22] == ERR_OV)
                        errcode |= E_OVF;
                    else if (v[22] == ERR_DZ)
                        errcode |= E_DZ;
                    else if (v[22] == ERR_FC)
                        errcode |= E_OPERR;
                    else
                        return ooap_fail(in, index, "GW-BASIC raised an error contract (d) doesn't map");
                }
                else if (op == OP_FTOA)
                {
                    std::memset(w + 48, 0, 32);
                    for (size_t m = 0; m < TEXTMAX && v[32 + m]; ++m)
                        w[48 + m] = v[32 + m];
                }
                else
                {
                    if (v[20] != j.want_typ)
                        return ooap_fail(in, index, "GW-BASIC's result isn't of the type expected");
                    if (j.want_typ == VT_DBL)
                        std::memcpy(w + 20, v + 24, 8);
                    else
                        std::memcpy(w + 20, v + 28, 4);
                    const size_t len = j.want_typ == VT_DBL ? 8 : 4;
                    if (w[20 + len - 1] == 0) // exponent 0: the value 0, written as a store of 0 writes it
                    {
                        bool any = false;
                        for (size_t m = 0; m < len; ++m)
                            any |= w[20 + m] != 0;
                        if (any)
                            ++zeroed;
                        std::memset(w + 20, 0, len);
                    }
                }
                w[36] = errcode;
                w[37] = 0; // exact
            }
            if (at != printed.size())
            {
                std::fprintf(stderr, "run816: %s: the output's %zu characters aren't the vectors' %zu\n",
                             in.c_str(), printed.size(), at);
                return 1;
            }
        }

        // Contract (d)'s header: contract (c)'s with its own fields.
        uint8_t *h = result.data();
        std::memcpy(h, "OOAPGWB", 8);
        std::memcpy(h + 8, &vec[8], 2);   // the contract's version, as the vectors'
        std::memcpy(h + 10, &vec[10], 4); // the header's and a record's lengths
        h[14] = h[15] = 0;                // no cycle counts
        std::memcpy(h + 16, &vec[16], 4); // the operation, mode, format
        const auto records = static_cast<uint32_t>(jobs.size());
        for (int k = 0; k < 4; ++k)
            h[20 + k] = static_cast<uint8_t>(records >> (8 * k));
        std::memcpy(h + 24, &vec[24], 8); // the seed
        std::memcpy(h + 32, commit.data(), 40);
        std::memcpy(h + 72, build.data(), build.size());
        h[104] = 2;
        h[105] = MODE_VERSION;
        const uint32_t crc = crc32(vec);
        for (int k = 0; k < 4; ++k)
            h[106 + k] = static_cast<uint8_t>(crc >> (8 * k));

        std::ofstream f(out, std::ios::binary);
        f.write(reinterpret_cast<const char *>(result.data()), static_cast<std::streamsize>(result.size()));
        if (!f)
        {
            std::fprintf(stderr, "run816: cannot write %s\n", out.c_str());
            return 2;
        }
        std::fprintf(stderr, "run816: %s: %u records, %zu answered, %zu left out (not contract (d)'s), %zu zeros "
                             "written whole\n",
                     in.c_str(), n, jobs.size(), left_out, zeroed);
        return 0;
    }
} // namespace

int main(int argc, char **argv)
{
    if (argc < 2)
    {
        std::fprintf(stderr, "usage: run816 LINK [--load ADDR:FILE]... [--dump ADDR:LEN:FILE]... "
                             "[--count ADDR]... [--outcount ADDR] [--max N] [--input FILE] [--trace N]\n"
                             "       run816 LINK --ooap-operands IN.vec --out OUT.gwb --commit HEX40 --build NAME "
                             "[--max N]\n");
        return 2;
    }

    FlatBus bus;
    std::vector<Dump> dumps;
    Run o;
    std::string ooap_in, ooap_out, commit, build;
    if (!load_program(bus, argv[1]))
        return 2;
    for (int i = 2; i < argc; ++i)
    {
        const std::string arg = argv[i];
        if (arg == "--load" && i + 1 < argc)
        {
            const std::string v = argv[++i];
            const size_t colon = v.find(':');
            if (colon == std::string::npos || !load(bus, ws(parse_hex(v.substr(0, colon))), v.substr(colon + 1)))
                return 2;
        }
        else if (arg == "--dump" && i + 1 < argc)
        {
            const std::string v = argv[++i];
            const size_t a = v.find(':');
            const size_t b = v.find(':', a + 1);
            if (a == std::string::npos || b == std::string::npos)
                return 2;
            dumps.push_back({ws(parse_hex(v.substr(0, a))), static_cast<size_t>(parse_hex(v.substr(a + 1, b - a - 1))),
                             v.substr(b + 1)});
        }
        else if (arg == "--count" && i + 1 < argc)
            o.counts.push_back({static_cast<uint32_t>(parse_hex(argv[++i])), 0});
        else if (arg == "--outcount" && i + 1 < argc)
            o.outcount = static_cast<long>(parse_hex(argv[++i]));
        else if (arg == "--input" && i + 1 < argc)
        {
            std::ifstream f(argv[++i], std::ios::binary);
            if (!f)
                return 2;
            for (std::string l; std::getline(f, l);)
                o.input += l + '\r';
        }
        else if (arg == "--trace" && i + 1 < argc)
            o.trace_n = std::strtoul(argv[++i], nullptr, 10);
        else if (arg == "--max" && i + 1 < argc)
            o.max_steps = std::strtoull(argv[++i], nullptr, 10);
        else if (arg == "--ooap-operands" && i + 1 < argc)
            ooap_in = argv[++i];
        else if (arg == "--out" && i + 1 < argc)
            ooap_out = argv[++i];
        else if (arg == "--commit" && i + 1 < argc)
            commit = argv[++i];
        else if (arg == "--build" && i + 1 < argc)
            build = argv[++i];
        else
        {
            std::fprintf(stderr, "run816: unknown argument %s\n", arg.c_str());
            return 2;
        }
    }

    if (!ooap_in.empty() || !ooap_out.empty())
    {
        if (ooap_in.empty() || ooap_out.empty() || !dumps.empty() || !o.counts.empty() || o.outcount >= 0)
        {
            std::fprintf(stderr, "run816: --ooap-operands and --out go together, with --commit, --build and --max\n");
            return 2;
        }
        return ooap_mode(argv[1], ooap_in, ooap_out, commit, build, o.max_steps);
    }
    if (run(bus, o))
        return 1;
    for (const Dump &d : dumps)
    {
        std::ofstream out(d.path, std::ios::binary);
        for (size_t i = 0; i < d.len; ++i)
            out.put(static_cast<char>(bus.at(ws(d.addr + i))));
    }
    std::fprintf(stderr, "run816: %llu instructions, %llu cycles\n", o.steps, o.cycles);
    for (const Count &c : o.counts)
        std::fprintf(stderr, "run816: $%06X reached %lu times\n", c.addr, c.hits);
    return 0;
}
