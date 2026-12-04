# SPDX-License-Identifier: GPL-3.0-only
# AURORA (https://github.com/andrewdamelio/aurora-fm1) as an FM1VST core and its .rfm1, on FM1VST's Dinghy family glue.
# tools/build_rfm1.sh copies this folder into FM1VST's core-glue/dinghy/ and links the AURORA checkout at
# cores/aurora_fm1; the tree it compiles is GR!MM at the commit build_fwsc.sh builds on with firmware/src/aurora.c added
# (build/rfm1-grimm, no .git of its own: the commit in the .rfm1 is AURORA's). Its headers in firmware/gen are
# committed (NO_GEN). The id is aurora_fm1: FM1VST's "aurora" is twochannels' AURORA. Adapted from core_grimm.cmake.
include(${CMAKE_CURRENT_LIST_DIR}/dinghy.cmake)
set(_aur ${CMAKE_SOURCE_DIR}/cores/aurora_fm1)
set(_aur_src ${_aur}/build/rfm1-grimm)
if(NOT DEFINED AURORA_RFM1_VERSION)
    set(AURORA_RFM1_VERSION "dev")
endif()
fm1_add_core(aurora_fm1 ${CMAKE_CURRENT_LIST_DIR} SOURCE ${_aur_src}
             UNIT core_aurora_fm1.c DESC core_aurora_fm1_desc.c FAMILY dinghy LICENSE GPL-3.0-only
             CREDITS "AURORA by Andrew D'Amelio, on GR!MM by GRiMMBIENT (its platform, DSP and SPACE reverb), on Dinghy by zvenson (Felucca by Leo Kuroshita, Hügelton Instruments, with SLOOP's changes by isod89), GPL-3.0-only. The choir's single cycles are GR!MM's, made from VocalSet: A Singing Voice Dataset (Julia Wilkins, Prem Seetharaman, Alison Wahl, Bryan Pardo, Northwestern University, 2018, https://doi.org/10.5281/zenodo.1442513), CC BY 4.0. The screen's font: Terminus Font (Dimitar Toshkov Zhekov), SIL OFL 1.1. The .rfm1 glue is FM1VST's (Quixotic7), GPL-3.0-only."
             NO_GEN VERSION ${AURORA_RFM1_VERSION} DEFINES APP_VER="${AURORA_RFM1_VERSION}"
             INCLUDES ${_aur_src}/firmware/gen ${CMAKE_CURRENT_LIST_DIR}
             FLAGS "-Dsection(x)=aligned(4)" "-iquote${CMAKE_CURRENT_LIST_DIR}/aurora_hook")
dinghy_core(aurora_fm1 core_aurora_fm1.c)
fm1_add_rfm1(aurora_fm1
             AUTHORS "Andrew D'Amelio"
             LICENSE_FILES "GPL-3.0-only ({name})=${_aur}/LICENSE"
                           "LICENSING.md ({name})=${_aur}/LICENSING.md"
                           "LICENSING.md (GR!MM in {name})=LICENSING.md"
                           "CC-BY-4.0 (the choir in {name})=LICENSES/CC-BY-4.0.txt"
                           "MIT (Emscripten in {name})=LICENSES/MIT-Emscripten.txt"
                           "MIT (musl in {name})=LICENSES/MIT-musl.txt"
                           "OFL-1.1 (the Terminus font in {name})=assets/fonts/Terminus-LICENSE.txt")
