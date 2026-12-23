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
add_dependencies(ob_hook oo2_oslib) # (os.lib made once, before OBHOOK.816 links it)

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
ob_test(screen SHARES 7 OODOS_FONT="${KERNEL_BUILD}/console.fnt")
ob_test(gfx SHARES 7 OOBASIC_GFX="${OB_TEST}/gfx")
ob_test(dev OODOS_SCRATCH="${OB_BUILD}")

# GW6 (oobasic issue 2), single precision on the OO-AP: ooap's test vectors as oodos's build takes them (OOAP_SRC, at
# oodos2/ooap.pin), and GW-BASIC's answers to the same operands (ooap's gwbasic/, its contract (d)) from ooap's
# repository at the same commit.
set(OB_OOAP_GWBASIC "${OB_BUILD}/ooap-${OOAP_PIN}")
if(NOT EXISTS "${OB_OOAP_GWBASIC}/gwbasic/basic")
    find_program(OODOS_GIT git REQUIRED)
    file(MAKE_DIRECTORY "${OB_OOAP_GWBASIC}")
    execute_process(COMMAND "${OODOS_GIT}" -c safe.directory=* -C "${OOAP_REPO}" archive --format=tar "${OOAP_PIN}"
                            gwbasic
                    COMMAND tar xf - -C "${OB_OOAP_GWBASIC}"
                    RESULTS_VARIABLE OB_OOAP_GOT)
    if(NOT EXISTS "${OB_OOAP_GWBASIC}/gwbasic/basic")
        file(REMOVE_RECURSE "${OB_OOAP_GWBASIC}")
        message(FATAL_ERROR "no ooap gwbasic/ at ${OOAP_PIN} from ${OOAP_REPO} (${OB_OOAP_GOT}): set OOAP_REPO")
    endif()
endif()
ob_test(ooap OOBASIC_OOAP_VECTORS="${OOAP_SRC}/vectors" OOBASIC_OOAP_GWBASIC="${OB_OOAP_GWBASIC}/gwbasic")

# The BASIC IDE (docs/basic-ide.md): BASIC.APP built by ide/'s Makefile against this rig's oodos tree (its D-Flat and
# os.lib, by oocc as the rig's programs are), and its own card, idecard.img: the shell, OOBASIC.816 and BASIC.APP in
# /System/Commands, demos/fib.bas as /Demos/FIB.BAS, and GWV.IMG, the empty OOFS volume, in the FAT root. Only ob_ide
# uses them.
set(OB_IDE "${OB_TEST}/../../ide")
file(GLOB OB_IDE_SOURCES CONFIGURE_DEPENDS "${OB_IDE}/*.c" "${OB_IDE}/*.h" "${OB_IDE}/*.txt" "${OB_IDE}/*.py"
     "${OB_IDE}/Makefile" "${OB_TEST}/../../LICENSE" "${OB_TEST}/../../IBMRES.ASM" "${OB_TEST}/../../GWDATA.ASM"
     "${OODOS_ROOT}/oodos2/dflat/mkhelp.py" "${OODOS_ROOT}/oodos2/dflat/*.c" "${OODOS_ROOT}/oodos2/dflat/*.h" "${OODOS_ROOT}/oodos2/dflat/port/*"
     "${OODOS_ROOT}/oodos2/dflat/NOTICE" "${OODOS_ROOT}/oodos2/dflat/Makefile")
add_custom_command(
    OUTPUT "${OB_BUILD}/ide/BASIC.APP/COMMAND.816" "${OB_BUILD}/ide/BASIC.APP/BASIC.HLP"
    COMMAND ${CMAKE_COMMAND} -E env ${OOCC_ENV_VARS} "${OODOS_MAKE}" -s -C "${OB_IDE}" "OODOS_SRC=${OODOS_ROOT}"
            "OUT=${OB_BUILD}/ide" "OSLIB=${OOCC_BUILD}/oslib/os.lib"
    DEPENDS ${OB_IDE_SOURCES} "${OOCC_BUILD}/oslib/os.lib" "${OOCC_SH}" "${OOCC_BUILD}/pin.txt"
    COMMENT "BASIC.APP, the OOBASIC IDE, by oocc (ide/): ob_ide's"
    VERBATIM)
add_custom_command(
    OUTPUT "${OB_BUILD}/idecard.img"
    COMMAND "${Python3_EXECUTABLE}" -I "${MKSYSCARD}" ${SYSCARD_ARGS} --command "OOBASIC.816=${BASIC_BUILD}/OOBASIC.816"
            --command "BASIC.APP=${OB_BUILD}/ide/BASIC.APP" --text "Demos/FIB.BAS=${OB_TEST}/../../demos/fib.bas"
            --file "GWV.IMG=${FS_IMAGES}/WORK.IMG" "${OB_BUILD}/idecard.img"
    DEPENDS ${SYSCARD_DEPS} "${BASIC_BUILD}/OOBASIC.816" "${OB_BUILD}/ide/BASIC.APP/COMMAND.816"
            "${OB_BUILD}/ide/BASIC.APP/BASIC.HLP" "${OB_TEST}/../../demos/fib.bas"
            "${FS_IMAGES}/WORK.IMG"
    COMMENT "the IDE's card: the shell, OOBASIC.816, BASIC.APP, the demo FIB.BAS and an empty volume"
    VERBATIM)
add_custom_target(ob_idecard DEPENDS "${OB_BUILD}/idecard.img")
add_dependencies(ob_idecard oo2_card oo2_oofsbin oo2_progs oo2_images oo2_oslib oo2_oobasic)
# Basic's version, IDE_VERSION in ide/basic.c, which the title bar and the About box show: the test reads it from there.
file(STRINGS "${OB_IDE}/basic.c" OB_IDE_VERSION REGEX "^#define IDE_VERSION ")
string(REGEX REPLACE "^#define IDE_VERSION +\"([^\"]+)\".*" "\\1" OB_IDE_VERSION "${OB_IDE_VERSION}")
if(NOT OB_IDE_VERSION MATCHES "^[0-9]")
    message(FATAL_ERROR "no IDE_VERSION in ${OB_IDE}/basic.c")
endif()
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${OB_IDE}/basic.c")
oo2_progtest(ob_ide SOURCE "${OB_TEST}/test_ide.cpp" OOBASIC_IDECARD="${OB_BUILD}/idecard.img"
             OOBASIC_IDE_VERSION="${OB_IDE_VERSION}"
             OOBASIC_IBMRES="${OB_TEST}/../../IBMRES.ASM" OOBASIC_FIB="${OB_TEST}/../../demos/fib.bas"
             OODOS_OOFS="$<TARGET_FILE:oofs.tool>" OODOS_SCRATCH="${OB_BUILD}/idescratch")
add_dependencies(test_ob_ide ob_idecard oofs.tool)
add_dependencies(ob_tests test_ob_ide)
