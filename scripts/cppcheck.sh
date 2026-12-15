#!/usr/bin/env bash
#
# EFI Boot Guard
#
# Copyright (c) Siemens AG, 2021-2026
#
# Authors:
#  Claudius Heine <ch@denx.de>
#  Jan Kiszka <jan.kiszka@siemens.com>
#
# This work is licensed under the terms of the GNU GPL, version 2.  See
# the COPYING file in the top-level directory.
#
# SPDX-License-Identifier:      GPL-2.0-only
#

ignore=""
ignore+=" -i tests/fff"

path=${1-$(pwd)}

suppress=""
# Justified suppressions:
# Does not belong to the project
suppress+=" --suppress=*:/usr/include/*"
suppress+=" --suppress=*:/usr/include/bits/*"
# Function 'efi_main' is called by efi:
suppress+=" --suppress=unusedFunction:$path/main.c"
suppress+=" --suppress=unusedFunction:$path/kernel-stub/main.c"
# Usage of register_driver is not understood:
suppress+=" --suppress=unusedFunction:$path/drivers/watchdog/wdat.c"
# Some functions are defined for API only
suppress+=" --suppress=unusedFunction:$path/env/env_api.c"
suppress+=" --suppress=unusedFunction:$path/env/fatvars.c"
# False positives, functions used for testing
suppress+=" --suppress=unusedFunction:$path/tools/tests/fake_devices.c"
suppress+=" --suppress=unusedFunction:$path/tools/tests/test_ebgenv_api.c"
suppress+=" --suppress=unusedFunction:$path/tools/tests/test_probe_config_file.c"
# Avoid noise regarding Ignore* or otherwise unused fields
suppress+=" --suppress=unusedStructMember:$path/kernel-stub/main.c"
suppress+=" --suppress=unusedStructMember:$path/kernel-stub/fdt.c"
# Not applicable because of API requirements
suppress+=" --suppress=constParameterPointer:$path/env/env_api.c"
# Not applicable because of API requirements
suppress+=" --suppress=constParameterCallback:$path/drivers/watchdog/ipcbx21a.c"
suppress+=" --suppress=constParameterCallback:$path/drivers/watchdog/ipc4x7e_wdt.c"
suppress+=" --suppress=constParameterCallback:$path/drivers/watchdog/w83627hf_wdt.c"
suppress+=" --suppress=constParameterCallback:$path/kernel-stub/initrd.c"
suppress+=" --suppress=constParameterCallback:$path/tools/tests/test_ebgenv_api_internal.c"

# Suppressions only needed for older cppcheck
if [ $( (cppcheck --version | cut -d' ' -f2; echo "2.22") | sort -V | head -1 ) != "2.22" ]; then
    # Not applicable because of API requirements
    suppress+=" --suppress=constParameterPointer:$path/drivers/watchdog/ipcbx21a.c"
    suppress+=" --suppress=constParameterPointer:$path/drivers/watchdog/ipc4x7e_wdt.c"
    suppress+=" --suppress=constParameterPointer:$path/drivers/watchdog/w83627hf_wdt.c"
fi

enable="--check-level=exhaustive \
        --enable=warning \
        --enable=style \
        --enable=performance \
        --enable=portability \
        --enable=unusedFunction"

includes="-I . \
          -I include \
          -I /usr/include \
          -I /usr/include/linux \
          -I /usr/include/efi \
          -I /usr/include/efi/x86_64 \
          -I /usr/include/x86_64-linux-gnu"

cpp_conf="-U__WINT_TYPE__ -U__GNUC__ -U__glibc_const_generic \
          --include=$(dirname "$0")/cppcheck-support.h \
          -DHAVE_WATCHDOGS"

build_tmp=$(mktemp -d)

# Exit code '1' is returned if arguments are not valid or if no input
# files are provided. Compare 'cppcheck --help'.
cppcheck -f -q --error-exitcode=2 \
    -j $(nproc) --cppcheck-build-dir="$build_tmp" \
    $enable $suppress $ignore $cpp_conf $includes $path "$@" \
    2>&1 | tee "$build_tmp/output.log"
res=$?
if [ $res -eq 0 ]; then
    [ $(stat -c %s "$build_tmp/output.log") -eq 0 ] || res=1
fi

rm -r "$build_tmp"
exit $res
