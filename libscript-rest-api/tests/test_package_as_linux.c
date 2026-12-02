/**
 * ## Overview
 * Unit test suite verifying /v1/package-as target validation, catalog serialization, and
 * Linux .deb / .rpm / .apk multi-package & meta-package dispatch parity in libscript-rest-api.
 *
 * ## Usage
 * Executed via CTest (`ctest --output-on-failure`).
 */
#include "rest_api.h"

#include <stdio.h>
#include <string.h>

/**
 * @brief Asserts that deb, rpm, and apk package-as targets are valid, cataloged, and dispatchable.
 * @return 0 on pass, 1 on failure.
 */
int main(void) {
    char catalog[2048];
    char resp[2048];
    const char *linux_targets[] = {
        "deb", "rpm", "apk"
    };
    const char *linux_outputs[] = {
        "tmp/my_server_api.deb",
        "tmp/my_server_api.rpm",
        "tmp/my_server_api.apk"
    };
    size_t i;

    if (rest_list_package_as_targets(catalog, sizeof(catalog)) != 0) {
        fprintf(stderr, "[FAIL] rest_list_package_as_targets returned non-zero\n");
        return 1;
    }

    for (i = 0U; i < sizeof(linux_targets) / sizeof(linux_targets[0]); ++i) {
        char quoted[32];
        char expected_tgt[64];

        if (!rest_is_valid_package_as_target(linux_targets[i])) {
            fprintf(stderr, "[FAIL] target '%s' rejected by rest_is_valid_package_as_target\n",
                    linux_targets[i]);
            return 1;
        }
        if (!rest_is_valid_artifact_format(linux_targets[i])) {
            fprintf(stderr, "[FAIL] format '%s' rejected by rest_is_valid_artifact_format\n",
                    linux_targets[i]);
            return 1;
        }
        snprintf(quoted, sizeof(quoted), "\"%s\"", linux_targets[i]);
        if (strstr(catalog, quoted) == NULL) {
            fprintf(stderr, "[FAIL] target '%s' missing from rest_list_package_as_targets: %s\n",
                    linux_targets[i], catalog);
            return 1;
        }

        if (rest_dispatch_package_as(".", linux_targets[i],
                                     "synthesis/linux/specs/my_server_api_stack.packaging.json",
                                     linux_targets[i], linux_outputs[i], 1,
                                     resp, sizeof(resp)) != 0) {
            fprintf(stderr, "[FAIL] rest_dispatch_package_as(%s) failed: %s\n",
                    linux_targets[i], resp);
            return 1;
        }

        snprintf(expected_tgt, sizeof(expected_tgt), "\"target\":\"%s\"", linux_targets[i]);
        if (strstr(resp, expected_tgt) == NULL) {
            fprintf(stderr, "[FAIL] unexpected %s dispatch payload: %s\n",
                    linux_targets[i], resp);
            return 1;
        }
    }

    printf("[PASS] All Linux .deb/.rpm/.apk package-as REST API unit assertions passed.\n");
    return 0;
}
