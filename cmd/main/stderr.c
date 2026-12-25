// SPDX-License-Identifier: Apache-2.0
#include <stdio.h>

void moonepc_error_byte(int code) {
    fputc(code, stderr);
}
