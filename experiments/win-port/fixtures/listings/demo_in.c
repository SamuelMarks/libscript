/**
 * ## Overview
 * C99/GNU input listing fixture for the win-port cdd-c-transform C89 lowering
 * gate.
 *
 * ## Usage
 * Lowered and validated via `cdd-c-transform` and `clang -std=c89
 * -fsyntax-only` in Suite E0.
 */

/**
 * ## demo
 * @brief Computes a deterministic tag-length plus prefix-sum checksum and
 * copies tag initial to dst.
 */
int demo(int n, const char *src, char *dst) {
  int i;
  int acc = 0;
  char tag[16];
  if (n <= 0 || n > 64)
    return -1;
  strcpy(tag, "ok");
  acc = (int)sizeof(tag) + (src ? (int)strlen(src) : 0);
  for (i = 0; i < n; ++i) {
    acc += i;
  }
  if (dst != (char *)0) {
    dst[0] = tag[0];
    dst[1] = '\0';
  }
  return acc;
}
