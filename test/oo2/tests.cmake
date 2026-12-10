# OOBASIC's tests on OODOS, for oodos's test/oo2/CMakeLists.txt to include (its OODOS_OUTSIDE): `make test-oo2` runs them
# (test/README.md). What this uses is made there: oo2_progtest, the card builder's SYSCARD_ARGS and SYSCARD_DEPS, an empty
# OOFS volume (FS_IMAGES's WORK.IMG) and an empty CP/M one, and OOBASIC.816, from this working tree (OOBASIC_SRC).
set(OB_TEST "${CMAKE_CURRENT_LIST_DIR}")
set(OB_PROGRAMS "${OB_TEST}/../programs")
set(OB_BUILD "${CMAKE_CURRENT_BINARY_DIR}/oobasic-test")
file(MAKE_DIRECTORY "${OB_BUILD}")

# OBHOOK.816, the IDE hook's parent (obhook.c: OOBASIC.816 run with -I:, its block said), in C by oo2_c816.
oo2_c816(OBHOOK "${OB_TEST}/obhook.c")
add_custom_target(ob_hook DEPENDS "${PROGS_BUILD}/OBHOOK.816")
if(OODOS_CC STREQUAL "oocc")
    add_dependencies(ob_hook oo2_oslib)
endif()

# The card: OOBASIC.816 and OBHOOK.816 in /System/Commands, and in the FAT root two volumes for the tests to mount:
# GWV.IMG the empty OOFS one, GWCPM.IMG the CP/M one with two programs as GW-BASIC on the OO-1 saves them (cpm.py).
add_custom_command(
    OUTPUT "${OB_BUILD}/GWCPM.IMG"
    COMMAND "${Python3_EXECUTABLE}" -I "${OB_TEST}/cpm.py" "${CPM_IMAGES_BUILD}/BLANKR.IMG" "${OB_TEST}/.."
            "${OB_BUILD}/GWCPM.IMG"
    DEPENDS "${CPM_IMAGES_BUILD}/BLANKR.IMG" "${OB_TEST}/cpm.py" "${OB_TEST}/../basic.py" "${OB_TEST}/../mbf.py"
    COMMENT "the tests' CP/M volume"
    VERBATIM)
add_custom_command(
    OUTPUT "${OB_BUILD}/card.img"
    COMMAND "${Python3_EXECUTABLE}" -I "${MKSYSCARD}" ${SYSCARD_ARGS} --command "OOBASIC.816=${BASIC_BUILD}/OOBASIC.816"
            --command "OBHOOK.816=${PROGS_BUILD}/OBHOOK.816"
            --file "GWV.IMG=${FS_IMAGES}/WORK.IMG" --file "GWCPM.IMG=${OB_BUILD}/GWCPM.IMG" "${OB_BUILD}/card.img"
    DEPENDS ${SYSCARD_DEPS} "${BASIC_BUILD}/OOBASIC.816" "${PROGS_BUILD}/OBHOOK.816" "${FS_IMAGES}/WORK.IMG"
            "${OB_BUILD}/GWCPM.IMG"
    COMMENT "the tests' card: the shell, OOBASIC.816, OBHOOK.816 and the two volumes"
    VERBATIM)
add_custom_target(ob_card DEPENDS "${OB_BUILD}/card.img")
add_dependencies(ob_card oo2_card oo2_oofsbin oo2_progs oo2_images oo2_cpmimages oo2_oobasic ob_hook)
add_custom_target(ob_tests)

# ob_test(NAME [SHARES n] [DEFS...]): test_NAME.cpp, as the test ob_NAME (or ob_NAME_1ofn and so on).
function(ob_test name)
    oo2_progtest(ob_${name} SOURCE "${OB_TEST}/test_${name}.cpp" ${ARGN} OOBASIC_CARD="${OB_BUILD}/card.img"
                 OOBASIC_PROGRAMS="${OB_PROGRAMS}")
    add_dependencies(test_ob_${name} ob_card)
    add_dependencies(ob_tests test_ob_${name})
endfunction()
ob_test(console)
ob_test(screen SHARES 7 OODOS_FONT="${OODOS_ROOT}/oo2/font/vga8x16.bin")
ob_test(gfx SHARES 7 OOBASIC_GFX="${OB_TEST}/gfx")
ob_test(dev OODOS_SCRATCH="${OB_BUILD}")
