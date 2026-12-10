/**
 * ## Overview
 * ISO C11 unit test suite covering RFC 8259 JSON string escaping
 * (`rest_json_escape`), cloud marketplace publication dispatch
 * (`rest_dispatch_marketplace_publish`), Open/Closed experiment plugin
 * discovery (`rest_list_experiments`) and optional parameter defaults,
 * component capability manifest queries (`rest_query_component_capabilities`),
 * and asynchronous job ring-buffer lookup (`rest_query_job`).
 *
 * ## Usage
 * Executed via CTest (`ctest --output-on-failure`).
 */
#include "rest_api.h"

#include <stdio.h>
#include <string.h>

/**
 * @brief Verifies RFC 8259 string escaping, control-character filtering, NULL
 * handling, and buffer bounds.
 * @return 0 on pass, 1 on failure.
 */
static int test_json_escape(void) {
  char out[64];
  char tiny[4];
  char guard[4] = {'X', 'Y', 'Z', '\0'};

  rest_json_escape("hello \"world\"\\slash\nline\rret\ttab\x01"
                   "end",
                   out, sizeof(out));
  if (strcmp(out, "hello \\\"world\\\"\\\\slash\\nline\\rret\\ttabend") != 0) {
    fprintf(stderr, "[FAIL] unexpected rest_json_escape output: '%s'\n", out);
    return 1;
  }

  rest_json_escape(NULL, out, sizeof(out));
  if (out[0] != '\0') {
    fprintf(stderr,
            "[FAIL] rest_json_escape(NULL) expected empty string, got '%s'\n",
            out);
    return 1;
  }

  rest_json_escape("abc", guard, 0U);
  if (guard[0] != 'X') {
    fprintf(stderr,
            "[FAIL] rest_json_escape modified buffer when dst_cap == 0\n");
    return 1;
  }

  /* Tight capacity: '"ab"' needs 2 bytes for '\"', leaving no room for another
   * escaped quote in cap=4 */
  rest_json_escape("\"\"", tiny, sizeof(tiny));
  if (strcmp(tiny, "\\\"") != 0) {
    fprintf(stderr, "[FAIL] rest_json_escape tight truncation failed: '%s'\n",
            tiny);
    return 1;
  }

  return 0;
}

/**
 * @brief Verifies marketplace publish dispatch, default clouds fallback, input
 * sanitization, and job tracking.
 * @param root_dir Resolved LibScript repository root.
 * @return 0 on pass, 1 on failure.
 */
static int test_marketplace_and_jobs(const char *root_dir) {
  char resp[2048];
  char job_json[1024];
  char job_id[64];

  if (rest_dispatch_marketplace_publish(
          root_dir, "infrastructure/marketplace/offer.json", "aws,gcp", 1, resp,
          sizeof(resp)) != 0) {
    fprintf(
        stderr,
        "[FAIL] rest_dispatch_marketplace_publish explicit clouds failed: %s\n",
        resp);
    return 1;
  }
  if (strstr(resp, "\"endpoint\":\"/api/v1/marketplace/publish\"") == NULL ||
      strstr(resp, "\"offer\":\"infrastructure/marketplace/offer.json\"") ==
          NULL ||
      strstr(resp, "\"clouds\":\"aws,gcp\"") == NULL) {
    fprintf(stderr, "[FAIL] unexpected marketplace response payload: %s\n",
            resp);
    return 1;
  }
  if (rest_json_get_string(resp, "job_id", job_id, sizeof(job_id)) != 0 ||
      strlen(job_id) != 36U) {
    fprintf(stderr, "[FAIL] invalid job_id in marketplace response: %s\n",
            resp);
    return 1;
  }

  /* Verify rest_query_job locates the dispatched marketplace job */
  if (rest_query_job(job_id, job_json, sizeof(job_json)) != 0) {
    fprintf(stderr, "[FAIL] rest_query_job failed for dispatched job %s\n",
            job_id);
    return 1;
  }
  if (strstr(job_json, "\"endpoint\":\"/api/v1/marketplace/publish\"") ==
          NULL ||
      strstr(job_json, "\"status\":\"succeeded\"") == NULL ||
      strstr(job_json, "\"exit_code\":0") == NULL) {
    fprintf(stderr, "[FAIL] unexpected rest_query_job payload: %s\n", job_json);
    return 1;
  }

  /* Default clouds list when NULL/empty */
  if (rest_dispatch_marketplace_publish(root_dir, "offer.json", NULL, 1, resp,
                                        sizeof(resp)) != 0 ||
      strstr(resp, "\"clouds\":\"aws,azure,gcp\"") == NULL) {
    fprintf(stderr,
            "[FAIL] default clouds list failed in marketplace publish: %s\n",
            resp);
    return 1;
  }

  /* Reject path traversal and shell metacharacters */
  if (rest_dispatch_marketplace_publish(root_dir, "../etc/passwd", "aws", 1,
                                        resp, sizeof(resp)) == 0 ||
      rest_dispatch_marketplace_publish(root_dir, "-badflag", "aws", 1, resp,
                                        sizeof(resp)) == 0 ||
      rest_dispatch_marketplace_publish(root_dir, "offer.json", "aws;whoami", 1,
                                        resp, sizeof(resp)) == 0) {
    fprintf(stderr, "[FAIL] unsafe marketplace parameters were not rejected\n");
    return 1;
  }

  /* Verify rest_dispatch_experiment defaults optional step ("all") and
   * host_arch ("linux_x64") */
  if (rest_dispatch_experiment(root_dir, "win-port", NULL, NULL, 1, resp,
                               sizeof(resp)) != 0 ||
      strstr(resp, "\"step\":\"all\"") == NULL ||
      strstr(resp, "\"host_arch\":\"linux_x64\"") == NULL) {
    fprintf(stderr,
            "[FAIL] rest_dispatch_experiment optional defaults failed: %s\n",
            resp);
    return 1;
  }
  if (rest_json_get_string(resp, "job_id", job_id, sizeof(job_id)) != 0 ||
      rest_query_job(job_id, job_json, sizeof(job_json)) != 0 ||
      strstr(job_json, "\"endpoint\":\"/api/v1/experiments\"") == NULL) {
    fprintf(stderr, "[FAIL] rest_query_job failed for experiment job: %s\n",
            job_json);
    return 1;
  }

  /* Unknown and malformed job IDs must return -1 */
  if (rest_query_job("00000000-0000-4000-8000-000000000000", job_json,
                     sizeof(job_json)) == 0 ||
      rest_query_job("not-a-uuid", job_json, sizeof(job_json)) == 0 ||
      rest_query_job("", job_json, sizeof(job_json)) == 0 ||
      rest_query_job(NULL, job_json, sizeof(job_json)) == 0) {
    fprintf(stderr,
            "[FAIL] rest_query_job accepted unknown or malformed job_id\n");
    return 1;
  }

  return 0;
}

/**
 * @brief Verifies auto-discovery of experiment suites containing `suite.json`.
 * @param root_dir Resolved LibScript repository root.
 * @return 0 on pass, 1 on failure.
 */
static int test_list_experiments(const char *root_dir) {
  char resp[2048];
  size_t len;

  if (rest_list_experiments(root_dir, resp, sizeof(resp)) != 0) {
    fprintf(stderr, "[FAIL] rest_list_experiments returned non-zero\n");
    return 1;
  }
  len = strlen(resp);
  if (strncmp(resp, "{\"suites\":[", 11U) != 0 || len < 13U ||
      strcmp(resp + len - 2U, "]}") != 0) {
    fprintf(stderr, "[FAIL] malformed rest_list_experiments JSON: %s\n", resp);
    return 1;
  }
  if (strstr(resp, "\"win-port\"") == NULL) {
    fprintf(stderr,
            "[FAIL] expected 'win-port' suite in rest_list_experiments: %s\n",
            resp);
    return 1;
  }
  if (strstr(resp, "\"README.md\"") != NULL) {
    fprintf(stderr,
            "[FAIL] non-suite entry leaked into rest_list_experiments: %s\n",
            resp);
    return 1;
  }

  /* Nonexistent root gracefully yields empty suites array */
  if (rest_list_experiments("/nonexistent_libscript_root_xyz", resp,
                            sizeof(resp)) != 0 ||
      strcmp(resp, "{\"suites\":[]}") != 0) {
    fprintf(stderr,
            "[FAIL] expected empty suites array for missing root, got: %s\n",
            resp);
    return 1;
  }

  return 0;
}

/**
 * @brief Verifies component capability manifest lookup and segment
 * sanitization.
 * @param root_dir Resolved LibScript repository root.
 * @return 0 on pass, 1 on failure.
 */
static int test_query_component_capabilities(const char *root_dir) {
  char resp[2048];

  if (rest_query_component_capabilities(root_dir, "jq", resp, sizeof(resp)) !=
      0) {
    fprintf(stderr, "[FAIL] rest_query_component_capabilities(jq) failed\n");
    return 1;
  }
  if (strstr(resp, "\"component\":\"jq\"") == NULL ||
      strstr(resp, "\"tier\":\"T1\"") == NULL ||
      strstr(resp, "\"userland-package\"") == NULL) {
    fprintf(stderr, "[FAIL] unexpected jq capabilities JSON: %s\n", resp);
    return 1;
  }

  if (rest_query_component_capabilities(root_dir, "postgres", resp,
                                        sizeof(resp)) != 0) {
    fprintf(stderr,
            "[FAIL] rest_query_component_capabilities(postgres) failed\n");
    return 1;
  }
  if (strstr(resp, "\"component\":\"postgres\"") == NULL ||
      strstr(resp, "\"service-daemon\"") == NULL) {
    fprintf(stderr, "[FAIL] unexpected postgres capabilities JSON: %s\n", resp);
    return 1;
  }

  if (rest_query_component_capabilities(root_dir, "unknown_component_xyz999",
                                        resp, sizeof(resp)) == 0) {
    fprintf(stderr, "[FAIL] unknown component should return -1\n");
    return 1;
  }
  if (rest_query_component_capabilities(root_dir, "../jq", resp,
                                        sizeof(resp)) == 0 ||
      rest_query_component_capabilities(root_dir, "utilities/jq", resp,
                                        sizeof(resp)) == 0 ||
      rest_query_component_capabilities(root_dir, "-jq", resp, sizeof(resp)) ==
          0 ||
      rest_query_component_capabilities(root_dir, "", resp, sizeof(resp)) ==
          0 ||
      rest_query_component_capabilities(root_dir, NULL, resp, sizeof(resp)) ==
          0) {
    fprintf(stderr, "[FAIL] unsafe component segment was not rejected\n");
    return 1;
  }

  return 0;
}

/**
 * @brief Runs all C11 core dispatch, JSON escaping, discovery, capability, and
 * job query unit tests.
 * @param argc Argument count.
 * @param argv Argument vector.
 * @return 0 on pass, 1 on failure.
 */
int main(int argc, char **argv) {
  char root_dir[1024];
  int failures = 0;

  (void)rest_resolve_root_dir((argc > 0) ? argv[0] : NULL, root_dir,
                              sizeof(root_dir));
#ifdef LIBSCRIPT_SOURCE_ROOT
  if (strcmp(root_dir, ".") == 0) {
    snprintf(root_dir, sizeof(root_dir), "%s", LIBSCRIPT_SOURCE_ROOT);
  }
#endif

  failures += test_json_escape();
  failures += test_marketplace_and_jobs(root_dir);
  failures += test_list_experiments(root_dir);
  failures += test_query_component_capabilities(root_dir);

  if (failures == 0) {
    printf("[PASS] All core REST API C11 unit tests (escape, marketplace, "
           "experiments, capabilities, jobs) passed.\n");
    return 0;
  }
  return 1;
}
