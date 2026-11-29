// te_switch.h -- the Nintendo Switch runner's start-up: homebrew has no command line worth using, no terminal and no home
// directory, so the arguments are baked (or read from sdmc:/switch/twinsanityevolved/args.txt), stderr goes to a log file
// under the same folder (and over nxlink when built with TE_SWITCH_NXLINK) and the disc image is the file named by
// disc-image.txt there. Compiled on the Switch lane only (runner/te_switch.cpp; CMake NINTENDO_SWITCH). Phase-1 skeleton:
// what the Vita's te_vita.cpp does beyond this (CPU/GPU clocks, the card's pace census, the memory budget report, a logger
// thread) is added as the device runs show it is needed.
#pragma once

namespace te::nx {

// Replaces argc/argv with the Switch's arguments (the storage they point at lives for the process) and redirects stderr /
// stdout to sdmc:/switch/twinsanityevolved/twinsanityevolved.log. Called first in main().
void Startup(int* argc, char*** argv);

// The log flushed and closed, nxlink's socket service released. Called last in main().
void Shutdown();

}  // namespace te::nx
