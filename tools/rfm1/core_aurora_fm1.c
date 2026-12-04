/* SPDX-License-Identifier: GPL-3.0-only */
/* AURORA as an FM1VST core, for its .rfm1 (RemoteFM1): firmware/src/aurora.c on GR!MM's browser shim fm1_web.c
 * (GRIMM_WEB), in the GR!MM tree tools/build_rfm1.sh prepares (the commit tools/build_fwsc.sh builds on). FM1VST's
 * Dinghy family glue (dinghy_pre.h, dinghy_glue.h) runs app_main as a coroutine. Adapted from FM1VST's
 * core-glue/dinghy/core_grimm.c (GPL-3.0-only); what differs for AURORA:
 *
 *   the stores    only the settings (aurora.c's power-on state and moments: settings_save / settings_load, fm1_web.c's
 *                 web_set), in a DNGY record at the device's 0xFC000 (platform.c). AURORA saves at once (SAVE), so a
 *                 sync has nothing deferred
 *   MIDI out      fm1_web.c drops it: aurora_hook/analog_tables.h points midi_send at the glue. No glow to hook
 *   SysEx         every frame goes to ota.c (AURORA has no editor mailbox), with AURORA's package identity
 *   the output    as GR!MM 2: app_audio applies MASTER itself (fm1_master: the shim's web_master_q12) and writes the
 *                 DAC's 24-bit words; out_usb16 makes them Q15 */
#define GRIMM_WEB 1
#include "dinghy_pre.h"

#define import_module(x) unused           /* (fm1_web.c's wasm imports: plain declarations here, defined below) */
#define import_name(x) unused
#include "aurora.c"
#undef import_module
#undef import_name
#include "exit_end.h"
#undef NB                                 /* (aurora.c's bell count: dinghy_glue.h has a local of that name) */

#define FM1CORE_AUR_SETTINGS_AT 0x000FC000u   /* platform.c's device layout: the settings record */

/* ---- the shim's imports */
uint32_t web_ticks(void) { return fm1t_ticks24(); }
void web_yield(void) { fm1core_dg_poll(); }

/* ---- MIDI out (aurora_hook/analog_tables.h) */
static void fm1core_aur_midi_send(uint32_t st, uint32_t d1, uint32_t d2) { fm1core_dg_midi_out(st, d1, d2); }

/* ---- SysEx: all to the updater (dinghy_glue.h FM1CORE_DG_SYSEX_IN) */
static void fm1core_dg_ota_frame(const uint8_t *p, uint32_t n);
static void fm1core_aur_sx_in(const uint8_t *p, uint32_t n) { fm1core_dg_ota_frame(p, n); }

/* ---- the hooks (dinghy_glue.h) */
static void fm1core_dg_hal_in(uint32_t notes, uint32_t held, uint32_t down, uint32_t up, const int32_t *enc)
{
    uint32_t i;
    web_owed = 0;                         /* (the shim's own audio stays unrendered: the glue's ISR renders) */
    web_notes_pressed |= notes & ~web_key_mask;
    web_key_mask = notes;
    web_key_tap = 0;
    fm1_in.notes = notes;
    fm1_in.buttons = held;
    web_pressed |= down;
    web_released |= up;
    for (i = 0; i < 7u; i++)
        web_enc_steps[i] += enc[i];
}
static uint8_t fm1core_dg_led_level(uint32_t id)
{
    const uint32_t lit = id < 14u ? web_led_btn >> id & 1u : id < 41u ? web_led_key >> (id - 14u) & 1u : 0u;
    return lit ? FM1P_LED_LIT : FM1P_LED_OFF;
}
static int fm1core_dg_midi_put(uint8_t st, uint8_t d1, uint8_t d2)   /* fm1_web.c web_midi */
{
    if (mq_w - mq_r >= 64u)
        return 0;
    mq[mq_w % 64u][0] = st;
    mq[mq_w % 64u][1] = d1;
    mq[mq_w % 64u][2] = d2;
    mq_w++;
    return 1;
}
static uint32_t fm1core_aur_set_writes;
static void fm1core_dg_stores_load(void)
{
    uint32_t n = 0;
    web_want = 0;                         /* (every poll yields: one pass a tick) */
    if (!fm1core_dg_sector_read(FM1CORE_AUR_SETTINGS_AT, web_set, sizeof web_set, &n))
        web_set_len = (int32_t)n;         /* (settings_load: the length must match the app's) */
    else
        web_set_len = -1;
    fm1core_aur_set_writes = web_set_writes;
}
static void fm1core_aur_stores(void)
{
    if (web_set_writes != fm1core_aur_set_writes && web_set_len >= 0) {
        fm1core_aur_set_writes = web_set_writes;
        fm1core_dg_sector_save(FM1CORE_AUR_SETTINGS_AT, web_set, (uint32_t)web_set_len);
    }
}
static void fm1core_dg_stores_poll(void) { fm1core_aur_stores(); }
static int fm1core_dg_sync(void)
{
    fm1core_aur_stores();
    return 1;
}
static void fm1core_dg_info(char *buf, uint32_t n)
{
    snprintf(buf, n, "page %u, scene %s%s", (unsigned)page, SCENES[g_scene].name, g_run ? ", playing" : "");
}

/* ---- the output stage (dinghy_glue.h FM1CORE_DG_RENDER): MASTER into the app, its 24-bit words as Q15 */
static void fm1core_aur_render(int32_t *o, uint32_t frames, int32_t master_q12)
{
    web_master_q12 = master_q12;
    app_audio(o, frames);
    out_usb16(o, o, 2u * frames);         /* (in place: each word read before it is written) */
}
#define FM1CORE_DG_RENDER(o, n, q12) fm1core_aur_render((o), (n), (q12))

/* the M-UPGRADE identity: AURORA's own package (tools/build_fwsc.sh AURORA_ID) */
#define FELUCCA_ID "FM-1_9441126"
#define FM1CORE_DG_OTA_C "ota.c"
#define FM1CORE_DG_SYSEX_IN(p, n) fm1core_aur_sx_in((p), (n))

/* idle: nothing. The family's idle copies the screen and the LEDs out as frame does, which costs a 115 KB compare (and,
 * as AURORA draws a strip every 3 ms, mostly a copy) every device millisecond: over half the time in an interpreter
 * (rfm1_run --profile). frame, every 15 ms, still does it; AURORA's own frames are 50 ms apart (FRAME_MS) */
#define fm1core_dg_idle fm1core_dg_idle_family
#include "dinghy_glue.h"
#undef fm1core_dg_idle
void fm1core_dg_idle(void) {}
