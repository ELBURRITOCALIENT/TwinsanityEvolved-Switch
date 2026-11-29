// te_switch.cpp -- the Nintendo Switch runner's start-up (te_switch.h). Phase-1 skeleton: it makes the runner's source set
// complete for the Switch lane and boots the same arguments the Vita bakes; nothing here has run on a console yet.
#include "te_switch.h"

#include <switch.h>   // libnx: socketInitializeDefault, nxlinkStdio, socketExit

#include <sys/stat.h>
#include <unistd.h>

#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <string>
#include <vector>

namespace te::nx {

namespace {

// Everything the port owns on the card, in one folder (the Vita's ux0:data/twinsanity, the desktop's game folder).
// homebrew launched from hbmenu lives in sdmc:/switch/; the NRO may sit anywhere, the data does not move with it.
constexpr const char* kDataDir = "sdmc:/switch/twinsanityevolved";

std::vector<std::string> g_args;
std::vector<char*> g_argv;
FILE* g_log = nullptr;
int g_nxlink_fd = -1;
bool g_socket_up = false;

std::string Trim(const std::string& s) {
    size_t b = 0, e = s.size();
    while (b < e && (s[b] == ' ' || s[b] == '\t' || s[b] == '\r' || s[b] == '\n' || s[b] == '"')) ++b;
    while (e > b && (s[e - 1] == ' ' || s[e - 1] == '\t' || s[e - 1] == '\r' || s[e - 1] == '\n' || s[e - 1] == '"')) --e;
    return s.substr(b, e - b);
}

bool Exists(const std::string& path) {
    struct stat st;
    return ::stat(path.c_str(), &st) == 0;
}

// THE DISC CHOICE: sdmc:/switch/twinsanityevolved/disc-image.txt -- the SAME file the launcher writes in a computer's game
// folder: one line, the image's path. A path with a device name ("sdmc:/...") is taken as it is, anything else is relative to
// the data folder; without the file (or when the file it names is not there), game.iso beside it.
//   NOTE: a PS2 DVD image is larger than FAT32's 4 GiB file limit allows when the card is FAT32; format the card exFAT
//   (the console formats and reads it natively) or the open fails -- te_switch logs the size it sees.
std::string DiscPath() {
    const std::string fallback = std::string(kDataDir) + "/game.iso";
    std::ifstream f(std::string(kDataDir) + "/disc-image.txt");
    std::string line;
    if (!f || !std::getline(f, line)) return fallback;
    line = Trim(line);
    if (line.empty()) return fallback;
    const std::string path = line.find(':') != std::string::npos ? line : std::string(kDataDir) + "/" + line;
    return Exists(path) ? path : fallback;
}

// sdmc:/switch/twinsanityevolved/args.txt, when present, replaces the baked arguments: whitespace-separated tokens, # to end of line.
bool ReadArgsFile(std::vector<std::string>* out) {
    std::ifstream f(std::string(kDataDir) + "/args.txt");
    if (!f) return false;
    std::string line;
    bool any = false;
    while (std::getline(f, line)) {
        const size_t hash = line.find('#');
        if (hash != std::string::npos) line.resize(hash);
        size_t i = 0;
        while (i < line.size()) {
            while (i < line.size() && (line[i] == ' ' || line[i] == '\t' || line[i] == '\r')) ++i;
            size_t j = i;
            while (j < line.size() && line[j] != ' ' && line[j] != '\t' && line[j] != '\r') ++j;
            if (j > i) { out->push_back(line.substr(i, j - i)); any = true; }
            i = j;
        }
    }
    return any;
}

}  // namespace

void Startup(int* argc, char*** argv) {
    // the folder tree (mkdir on an existing folder just fails)
    ::mkdir("sdmc:/switch", 0777);
    ::mkdir(kDataDir, 0777);
    ::mkdir((std::string(kDataDir) + "/memcards").c_str(), 0777);

    // the log: over nxlink (`nxlink -s twinsanityevolved.nro` on the PC) when the build asks for it AND a server started us --
    // nxlinkStdio() dup2s stdout / stderr onto its socket, so the PC then has the log live and the card's file is not
    // opened; otherwise (a start from hbmenu) stderr goes to a file on the card
#if defined(TE_SWITCH_NXLINK)
    if (R_SUCCEEDED(socketInitializeDefault())) {
        g_socket_up = true;
        g_nxlink_fd = nxlinkStdio();   // -1 when no nxlink server started this run
    }
#endif
    if (g_nxlink_fd < 0) {
        g_log = std::freopen((std::string(kDataDir) + "/twinsanityevolved.log").c_str(), "w", stderr);
        if (g_log) std::setvbuf(stderr, nullptr, _IOLBF, 0);
    }
    std::fprintf(stderr, "[twinsanityevolved] switch: data folder %s, log %s, nxlink %s\n", kDataDir,
                 g_nxlink_fd >= 0 ? "over nxlink" : g_log ? "on the card" : "NOT opened", g_nxlink_fd >= 0 ? "connected" : "off");

    // the arguments: baked unless args.txt names them (the first slot is the program's name, as argv[0])
    g_args.clear();
    g_args.push_back((*argc > 0 && (*argv)[0]) ? (*argv)[0] : "twinsanityevolved");
    std::vector<std::string> tokens;
    const bool from_file = ReadArgsFile(&tokens);
    if (from_file) {
        for (auto& t : tokens) g_args.push_back(t);
    } else {
        // the same set the Vita bakes: no keyboard / mouse layer (the pads are the input), the memory cards and the settings
        // file under the data folder; --hz is NOT baked, so ps2r.ini's game.hz (the Options row) decides
        const std::string disc = DiscPath();
        g_args.insert(g_args.end(), {"--iso", disc, "--no-kbm", "--mc-dir", std::string(kDataDir) + "/memcards",
                                     "--config", std::string(kDataDir) + "/ps2r.ini"});
        std::fprintf(stderr, "[twinsanityevolved] switch: disc image %s%s\n", disc.c_str(), Exists(disc) ? "" : " (NOT FOUND)");
    }
    g_argv.clear();
    for (auto& a : g_args) g_argv.push_back(a.data());
    g_argv.push_back(nullptr);
    *argc = static_cast<int>(g_args.size());
    *argv = g_argv.data();
    std::fprintf(stderr, "[twinsanityevolved] switch: arguments (%s):", from_file ? "args.txt" : "built in");
    for (int i = 1; i < *argc; ++i) std::fprintf(stderr, " %s", (*argv)[i]);
    std::fprintf(stderr, "\n");
}

void Shutdown() {
    std::fflush(stderr);
    if (g_nxlink_fd >= 0) { close(g_nxlink_fd); g_nxlink_fd = -1; }
    if (g_socket_up) { socketExit(); g_socket_up = false; }
    if (g_log) { std::fclose(g_log); g_log = nullptr; }
}

}  // namespace te::nx
