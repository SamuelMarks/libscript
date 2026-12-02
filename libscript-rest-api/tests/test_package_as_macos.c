/**
 * ## Overview
 * Unit test suite verifying /v1/package-as target validation, catalog serialization, and
 * macOS .pkg / .dmg + Windows .msi dispatch parity in libscript-rest-api.
 *
 * ## Usage
 * Executed via CTest (`ctest --output-on-failure`).
 */
#include "rest_api.h"

#include <stdio.h>
#include <string.h>

/**
 * @brief Asserts that every native package format is both valid and listed in the catalog JSON.
 * @return 0 on pass, 1 on failure.
 */
int main(void) {
    char catalog[2048];
    char resp[2048];
    const char *required_targets[] = {
        "docker", "msi", "deb", "rpm", "apk", "pkg", "dmg"
    };
    size_t i;

    if (rest_list_package_as_targets(catalog, sizeof(catalog)) != 0) {
        fprintf(stderr, "[FAIL] rest_list_package_as_targets returned non-zero\n");
        return 1;
    }

    for (i = 0; i < sizeof(required_targets) / sizeof(required_targets[0]); ++i) {
        char quoted[32];
        if (!rest_is_valid_package_as_target(required_targets[i])) {
            fprintf(stderr, "[FAIL] target '%s' rejected by rest_is_valid_package_as_target\n",
                    required_targets[i]);
            return 1;
        }
        snprintf(quoted, sizeof(quoted), "\"%s\"", required_targets[i]);
        if (strstr(catalog, quoted) == NULL) {
            fprintf(stderr, "[FAIL] target '%s' missing from rest_list_package_as_targets: %s\n",
                    required_targets[i], catalog);
            return 1;
        }
    }

    if (rest_dispatch_package_as(".", "pkg", "synthesis/macos/specs/gitea.packaging.json",
                                 "pkg", "tmp/gitea.pkg", 1, resp, sizeof(resp)) != 0) {
        fprintf(stderr, "[FAIL] rest_dispatch_package_as(pkg) failed: %s\n", resp);
        return 1;
    }
    if (strstr(resp, "\"target\":\"pkg\"") == NULL) {
        fprintf(stderr, "[FAIL] unexpected pkg dispatch payload: %s\n", resp);
        return 1;
    }

    if (rest_dispatch_package_as(".", "dmg", "synthesis/macos/specs/gitea.packaging.json",
                                 "dmg", "tmp/gitea.dmg", 1, resp, sizeof(resp)) != 0) {
        fprintf(stderr, "[FAIL] rest_dispatch_package_as(dmg) failed: %s\n", resp);
        return 1;
    }
    if (strstr(resp, "\"target\":\"dmg\"") == NULL) {
        fprintf(stderr, "[FAIL] unexpected dmg dispatch payload: %s\n", resp);
        return 1;
    }

    printf("[PASS] All macOS .pkg/.dmg & native package-as REST API unit assertions passed.\n");
    return 0;
}
