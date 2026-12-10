/**
 * ## Overview
 * ISO C11 unit & dispatch test suite verifying GET /v1/variants inspection,
 * variant/version_policy validation, strict_variant boolean parsing, and
 * /v1/package-as + /v1/synthesis variant overrides.
 *
 * ## Usage
 * Executed via CTest (`ctest --output-on-failure`).
 */
#include "rest_api.h"

#include <stdio.h>
#include <string.h>

/**
 * @brief Executes comprehensive C11 unit assertions for variant taxonomy,
 * inspection, and dispatch.
 * @return 0 on pass, 1 on failure.
 */
int main(int argc, char **argv) {
  char root_dir[1024];
  char resp[2048];
  rest_variant_opts_t vopts;
  int flag_val = -1;
  const char *valid_variants[] = {"libscript",      "distro",
                                  "distro-backing", "distro-runtimes",
                                  "vendor-repo",    "from-source"};
  const char *valid_policies[] = {"exact", "major", "distro-default"};
  const char *new_targets[] = {"deb", "rpm",    "apk",           "pkg",
                               "dmg", "msi",    "txz",           "p5p",
                               "ips", "docker", "docker_compose"};
  size_t i;

  (void)rest_resolve_root_dir((argc > 0) ? argv[0] : NULL, root_dir,
                              sizeof(root_dir));
#ifdef LIBSCRIPT_SOURCE_ROOT
  if (strcmp(root_dir, ".") == 0) {
    snprintf(root_dir, sizeof(root_dir), "%s", LIBSCRIPT_SOURCE_ROOT);
  }
#endif

  for (i = 0U; i < sizeof(valid_variants) / sizeof(valid_variants[0]); ++i) {
    if (!rest_is_valid_variant(valid_variants[i])) {
      fprintf(stderr, "[FAIL] valid variant '%s' rejected\n",
              valid_variants[i]);
      return 1;
    }
  }
  if (rest_is_valid_variant("evil;rm") || rest_is_valid_variant("")) {
    fprintf(stderr, "[FAIL] invalid variant accepted\n");
    return 1;
  }

  for (i = 0U; i < sizeof(valid_policies) / sizeof(valid_policies[0]); ++i) {
    if (!rest_is_valid_version_policy(valid_policies[i])) {
      fprintf(stderr, "[FAIL] valid version_policy '%s' rejected\n",
              valid_policies[i]);
      return 1;
    }
  }
  if (rest_is_valid_version_policy("fuzzy") ||
      rest_is_valid_version_policy("")) {
    fprintf(stderr, "[FAIL] invalid version_policy accepted\n");
    return 1;
  }

  if (rest_json_get_bool("{\"strict_variant\": true}", "strict_variant",
                         &flag_val) != 0 ||
      flag_val != 1) {
    fprintf(stderr, "[FAIL] rest_json_get_bool failed on true\n");
    return 1;
  }
  if (rest_json_get_bool("{\"strict_variant\": false}", "strict_variant",
                         &flag_val) != 0 ||
      flag_val != 0) {
    fprintf(stderr, "[FAIL] rest_json_get_bool failed on false\n");
    return 1;
  }

  /* 1. GET /v1/variants top-level catalog inspection */
  if (rest_inspect_variants(root_dir, NULL, NULL, resp, sizeof(resp)) != 0) {
    fprintf(stderr, "[FAIL] rest_inspect_variants top-level failed: %s\n",
            resp);
    return 1;
  }
  if (strstr(resp, "\"endpoint\":\"/v1/variants\"") == NULL ||
      strstr(resp, "\"omnios\"") == NULL ||
      strstr(resp, "\"freebsd\"") == NULL) {
    fprintf(stderr, "[FAIL] unexpected /v1/variants payload: %s\n", resp);
    return 1;
  }

  /* 2. GET /v1/variants?component=nodejs&os=debian */
  if (rest_inspect_variants(root_dir, "nodejs", "debian", resp, sizeof(resp)) !=
      0) {
    fprintf(stderr, "[FAIL] rest_inspect_variants(nodejs, debian) failed: %s\n",
            resp);
    return 1;
  }
  if (strstr(resp, "\"component\":\"nodejs\"") == NULL ||
      strstr(resp, "\"docker_image_repo\":\"node\"") == NULL) {
    fprintf(
        stderr,
        "[FAIL] unexpected nodejs variant inspection payload (root=%s): %s\n",
        root_dir, resp);
    return 1;
  }

  /* Reject unsafe segment injection on /v1/variants */
  if (rest_inspect_variants(root_dir, "../etc/passwd", "debian", resp,
                            sizeof(resp)) == 0) {
    fprintf(stderr, "[FAIL] unsafe component filter was not rejected\n");
    return 1;
  }

  /* 3. POST /v1/package-as with variant, version_policy, strict_variant,
   * distro_components, libscript_components */
  memset(&vopts, 0, sizeof(vopts));
  vopts.variant = "distro-backing";
  vopts.version_policy = "major";
  vopts.strict_variant = 1;
  vopts.distro_components = "postgres,redis";
  vopts.libscript_components = "nodejs";

  for (i = 0U; i < sizeof(new_targets) / sizeof(new_targets[0]); ++i) {
    if (rest_dispatch_package_as_ex(
            root_dir, new_targets[i],
            "synthesis/linux/specs/my_server_api_stack.packaging.json",
            new_targets[i], "tmp/rest_variants/out", &vopts, 1, resp,
            sizeof(resp)) != 0) {
      fprintf(stderr, "[FAIL] rest_dispatch_package_as_ex(%s) failed: %s\n",
              new_targets[i], resp);
      return 1;
    }
    if (strstr(resp, "\"variant\":\"distro-backing\"") == NULL ||
        strstr(resp, "\"version_policy\":\"major\"") == NULL ||
        strstr(resp, "\"strict_variant\":true") == NULL) {
      fprintf(stderr,
              "[FAIL] missing variant fields in package-as response: %s\n",
              resp);
      return 1;
    }
  }

  /* 4. POST /v1/synthesis with variant options */
  if (rest_dispatch_artifact_ex(root_dir, "linux-glibc", "qcow2",
                                "nodejs,postgres", NULL, &vopts, 1, resp,
                                sizeof(resp)) != 0) {
    fprintf(stderr, "[FAIL] rest_dispatch_artifact_ex failed: %s\n", resp);
    return 1;
  }
  if (strstr(resp, "\"variant\":\"distro-backing\"") == NULL) {
    fprintf(stderr, "[FAIL] missing variant in synthesis response: %s\n", resp);
    return 1;
  }

  /* 5. Reject invalid variant & unsafe distro_components */
  vopts.variant = "nonexistent-mode";
  if (rest_dispatch_package_as_ex(root_dir, "deb", NULL, "deb", NULL, &vopts, 1,
                                  resp, sizeof(resp)) == 0) {
    fprintf(stderr, "[FAIL] invalid variant should have been rejected\n");
    return 1;
  }
  vopts.variant = "distro";
  vopts.distro_components = "../bad";
  if (rest_dispatch_package_as_ex(root_dir, "deb", NULL, "deb", NULL, &vopts, 1,
                                  resp, sizeof(resp)) == 0) {
    fprintf(stderr, "[FAIL] path traversal in distro_components should have "
                    "been rejected\n");
    return 1;
  }

  printf("[PASS] All /v1/variants, /v1/package-as, and /v1/synthesis C11 "
         "variant tests passed.\n");
  return 0;
}
