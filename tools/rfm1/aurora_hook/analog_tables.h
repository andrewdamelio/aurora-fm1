/* SPDX-License-Identifier: GPL-3.0-only */
/* AURORA's .rfm1 core (core_aurora_fm1.c): MIDI out. GR!MM's fm1_web.c drops it (its midi_send is a no-op: a page has
 * no MIDI out), so the name is pointed at the glue here, after fm1_web.c has defined it: dsp.c, the first file aurora.c
 * includes after platform.c, includes "analog_tables.h", which finds this file first (the -iquote directory of
 * core_aurora_fm1.cmake). The real header (firmware/gen) follows. As FM1VST's core-glue/dinghy/grimm_hook. */
#define midi_send fm1core_aur_midi_send
static void fm1core_aur_midi_send(uint32_t st, uint32_t d1, uint32_t d2);
#include_next "analog_tables.h"
