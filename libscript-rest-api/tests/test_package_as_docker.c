/**
 * ## Overview
 * Unit test suite verifying /v1/package-as target validation, catalog serialization, and
 * Dockerfile + Docker Compose synthesis dispatch parity in libscript-rest-api.
 *
 * ## Usage
 * Executed via CTest (`ctest --output-on-failure`).
 */
#include "rest_api.h"

#include <stdio.h>
#include <string.h>

/**
 * @brief Asserts that docker, dockerfile, docker_compose, and docker-compose targets are valid, cataloged, and dispatchable.
 * @return 0 on pass, 1 on failure.
 */
int main(void) {
    char catalog[2048];
    char resp[2048];
    const char *docker_targets[] = {
        "docker", "dockerfile", "docker_compose", "docker-compose"
    };
    const char *docker_outputs[] = {
        "tmp/rest_api_docker/Dockerfile.mega",
        "tmp/rest_api_docker/Dockerfile.alias",
        "tmp/rest_api_docker/compose_a/docker-compose.yml",
        "tmp/rest_api_docker/compose_b/docker-compose.yml"
    };
    size_t i;

    if (rest_list_package_as_targets(catalog, sizeof(catalog)) != 0) {
        fprintf(stderr, "[FAIL] rest_list_package_as_targets returned non-zero\n");
        return 1;
    }

    for (i = 0U; i < sizeof(docker_targets) / sizeof(docker_targets[0]); ++i) {
        char quoted[48];
        char expected_tgt[64];

        if (!rest_is_valid_package_as_target(docker_targets[i])) {
            fprintf(stderr, "[FAIL] target '%s' rejected by rest_is_valid_package_as_target\n",
                    docker_targets[i]);
            return 1;
        }
        if (!rest_is_valid_artifact_format(docker_targets[i])) {
            fprintf(stderr, "[FAIL] format '%s' rejected by rest_is_valid_artifact_format\n",
                    docker_targets[i]);
            return 1;
        }
        snprintf(quoted, sizeof(quoted), "\"%s\"", docker_targets[i]);
        if (strstr(catalog, quoted) == NULL) {
            fprintf(stderr, "[FAIL] target '%s' missing from rest_list_package_as_targets: %s\n",
                    docker_targets[i], catalog);
            return 1;
        }

        if (rest_dispatch_package_as(".", docker_targets[i],
                                     "synthesis/linux/specs/my_server_api_stack.packaging.json",
                                     docker_targets[i], docker_outputs[i], 1,
                                     resp, sizeof(resp)) != 0) {
            fprintf(stderr, "[FAIL] rest_dispatch_package_as(%s) failed: %s\n",
                    docker_targets[i], resp);
            return 1;
        }

        snprintf(expected_tgt, sizeof(expected_tgt), "\"target\":\"%s\"", docker_targets[i]);
        if (strstr(resp, expected_tgt) == NULL) {
            fprintf(stderr, "[FAIL] unexpected %s dispatch payload: %s\n",
                    docker_targets[i], resp);
            return 1;
        }
    }

    printf("[PASS] All Docker & Docker Compose package-as REST API unit assertions passed.\n");
    return 0;
}
