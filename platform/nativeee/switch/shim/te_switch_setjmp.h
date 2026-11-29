/* platform/nativeee/switch/shim/te_switch_setjmp.h -- force-included (-include) into the wasm2c runtime's TUs on the Switch
 * lane: wasm-rt.h spells its trap unwinding as sigsetjmp(buf, 1) / siglongjmp on every non-Windows host, and devkitA64's
 * newlib defines those only for Cygwin / RTEMS. Horizon has no POSIX signals for the application, so the plain
 * setjmp / longjmp pair IS the POSIX pair here (the signal-mask save that sigsetjmp adds has nothing to save). */
#ifndef TE_SWITCH_SHIM_SETJMP_H
#define TE_SWITCH_SHIM_SETJMP_H
#include <setjmp.h>
#ifndef sigsetjmp
#define sigsetjmp(env, savemask) setjmp(env)
#endif
#ifndef siglongjmp
#define siglongjmp(env, val) longjmp(env, val)
#endif
#endif
