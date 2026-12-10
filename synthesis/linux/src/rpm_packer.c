/**
 * ## Overview
 * Zero-dependency ISO C11 RPM v4 binary package (.rpm) assembler, SVR4 `070701`
 * (`newc`) CPIO archive builder/extractor, and RPM header/scriptlet inspector
 * operating identically across Linux, macOS, Windows, FreeBSD, and illumos
 * without requiring `rpmbuild` or `cpio`.
 *
 * ## Usage
 * ls-rpm-pack --make-cpio <stage_dir> <out.cpio>
 * ls-rpm-pack --unpack-cpio <in.cpio> <dest_dir>
 * ls-rpm-pack --pack <out.rpm> <manifest.kv> <stage_dir> <payload.cpio.gz>
 * ls-rpm-pack --inspect <in.rpm>
 * ls-rpm-pack --extract-payload <in.rpm> <out.cpio.gz>
 * ls-rpm-pack --extract-scripts <in.rpm> <out_dir>
 */

#if !defined(_WIN32) && !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif

#include <ctype.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if defined(_WIN32)
#include <direct.h>
#include <io.h>
#include <sys/stat.h>
#include <windows.h>
#define MKDIR_ONE(p) _mkdir(p)
#else
#include <dirent.h>
#include <sys/stat.h>
#include <unistd.h>
#define MKDIR_ONE(p) mkdir((p), 0755)
#endif

#define DET_MTIME 1700000000U

/* RPM v4 Constants */
#define RPM_INT16_TYPE 3U
#define RPM_INT32_TYPE 4U
#define RPM_STRING_TYPE 6U
#define RPM_BIN_TYPE 7U
#define RPM_STRING_ARRAY_TYPE 8U
#define RPM_I18NSTRING_TYPE 9U

#define RPMSENSE_LESS 0x02U
#define RPMSENSE_GREATER 0x04U
#define RPMSENSE_EQUAL 0x08U
#define RPMSENSE_RPMLIB 0x01000000U

#define RPMFILE_CONFIG 0x01U
#define RPMFILE_NOREPLACE 0x10U
#define RPMFILE_LICENSE 0x80U

/** @brief Streaming SHA-256 hash accumulator context. */
typedef struct {
  uint32_t s[8];
  uint64_t count;
  uint8_t buf[64];
} sha256_ctx_t;

/** @brief FIPS 180-4 SHA-256 round constants. */
static const uint32_t K256[64] = {
    0x428a2f98U, 0x71374491U, 0xb5c0fbcfU, 0xe9b5dba5U, 0x3956c25bU,
    0x59f111f1U, 0x923f82a4U, 0xab1c5ed5U, 0xd807aa98U, 0x12835b01U,
    0x243185beU, 0x550c7dc3U, 0x72be5d74U, 0x80deb1feU, 0x9bdc06a7U,
    0xc19bf174U, 0xe49b69c1U, 0xefbe4786U, 0x0fc19dc6U, 0x240ca1ccU,
    0x2de92c6fU, 0x4a7484aaU, 0x5cb0a9dcU, 0x76f988daU, 0x983e5152U,
    0xa831c66dU, 0xb00327c8U, 0xbf597fc7U, 0xc6e00bf3U, 0xd5a79147U,
    0x06ca6351U, 0x14292967U, 0x27b70a85U, 0x2e1b2138U, 0x4d2c6dfcU,
    0x53380d13U, 0x650a7354U, 0x766a0abbU, 0x81c2c92eU, 0x92722c85U,
    0xa2bfe8a1U, 0xa81a664bU, 0xc24b8b70U, 0xc76c51a3U, 0xd192e819U,
    0xd6990624U, 0xf40e3585U, 0x106aa070U, 0x19a4c116U, 0x1e376c08U,
    0x2748774cU, 0x34b0bcb5U, 0x391c0cb3U, 0x4ed8aa4aU, 0x5b9cca4fU,
    0x682e6ff3U, 0x748f82eeU, 0x78a5636fU, 0x84c87814U, 0x8cc70208U,
    0x90befffaU, 0xa4506cebU, 0xbef9a3f7U, 0xc67178f2U};

/** @brief Rotates a 32-bit unsigned word right by n bits. */
static uint32_t rotr32(uint32_t x, uint32_t n) {
  return (x >> n) | (x << (32U - n));
}

/**
 * @brief Compresses one 64-byte message block into the SHA-256 state vector.
 */
static void sha256_block(sha256_ctx_t *c, const uint8_t b[64]) {
  uint32_t w[64], a, bb, cc, d, e, f, g, h;
  int i;
  for (i = 0; i < 16; ++i) {
    w[i] = ((uint32_t)b[i * 4] << 24U) | ((uint32_t)b[i * 4 + 1] << 16U) |
           ((uint32_t)b[i * 4 + 2] << 8U) | (uint32_t)b[i * 4 + 3];
  }
  for (i = 16; i < 64; ++i) {
    uint32_t s0 =
        rotr32(w[i - 15], 7U) ^ rotr32(w[i - 15], 18U) ^ (w[i - 15] >> 3U);
    uint32_t s1 =
        rotr32(w[i - 2], 17U) ^ rotr32(w[i - 2], 19U) ^ (w[i - 2] >> 10U);
    w[i] = w[i - 16] + s0 + w[i - 7] + s1;
  }
  a = c->s[0];
  bb = c->s[1];
  cc = c->s[2];
  d = c->s[3];
  e = c->s[4];
  f = c->s[5];
  g = c->s[6];
  h = c->s[7];
  for (i = 0; i < 64; ++i) {
    uint32_t S1 = rotr32(e, 6U) ^ rotr32(e, 11U) ^ rotr32(e, 25U);
    uint32_t ch = (e & f) ^ ((~e) & g);
    uint32_t t1 = h + S1 + ch + K256[i] + w[i];
    uint32_t S0 = rotr32(a, 2U) ^ rotr32(a, 13U) ^ rotr32(a, 22U);
    uint32_t maj = (a & bb) ^ (a & cc) ^ (bb & cc);
    uint32_t t2 = S0 + maj;
    h = g;
    g = f;
    f = e;
    e = d + t1;
    d = cc;
    cc = bb;
    bb = a;
    a = t1 + t2;
  }
  c->s[0] += a;
  c->s[1] += bb;
  c->s[2] += cc;
  c->s[3] += d;
  c->s[4] += e;
  c->s[5] += f;
  c->s[6] += g;
  c->s[7] += h;
}

/**
 * @brief Initializes a streaming SHA-256 state context.
 */
static void sha256_init(sha256_ctx_t *c) {
  c->s[0] = 0x6a09e667U;
  c->s[1] = 0xbb67ae85U;
  c->s[2] = 0x3c6ef372U;
  c->s[3] = 0xa54ff53aU;
  c->s[4] = 0x510e527fU;
  c->s[5] = 0x9b05688cU;
  c->s[6] = 0x1f83d9abU;
  c->s[7] = 0x5be0cd19U;
  c->count = 0ULL;
}

/**
 * @brief Feeds arbitrary bytes into an active SHA-256 state context.
 */
static void sha256_update(sha256_ctx_t *c, const uint8_t *data, size_t len) {
  size_t i = 0U;
  size_t idx = (size_t)(c->count & 63ULL);
  c->count += (uint64_t)len;
  for (i = 0U; i < len; ++i) {
    c->buf[idx++] = data[i];
    if (idx == 64U) {
      sha256_block(c, c->buf);
      idx = 0U;
    }
  }
}

/**
 * @brief Finalizes a SHA-256 digest and formats it as a 64-character lowercase
 * hex string.
 */
static void sha256_final_hex(sha256_ctx_t *c, char hex_out[65]) {
  uint64_t bits = c->count * 8ULL;
  uint8_t pad = 0x80U, zero = 0U, lenb[8];
  int i;
  sha256_update(c, &pad, 1U);
  while ((c->count & 63ULL) != 56ULL) {
    sha256_update(c, &zero, 1U);
  }
  for (i = 0; i < 8; ++i) {
    lenb[i] = (uint8_t)((bits >> ((7 - i) * 8)) & 0xffULL);
  }
  sha256_update(c, lenb, 8U);
  for (i = 0; i < 8; ++i) {
    snprintf(hex_out + i * 8, 9U, "%08x", c->s[i]);
  }
  hex_out[64] = '\0';
}

/**
 * @brief Computes the lowercase hexadecimal SHA-256 digest of a memory buffer.
 */
static void sha256_buf_hex(const uint8_t *buf, size_t len, char hex_out[65]) {
  sha256_ctx_t c;
  sha256_init(&c);
  if (len > 0U) {
    sha256_update(&c, buf, len);
  }
  sha256_final_hex(&c, hex_out);
}

/** @brief Streaming SHA-1 hash accumulator context. */
typedef struct {
  uint32_t s[5];
  uint64_t count;
  uint8_t buf[64];
} sha1_ctx_t;

/** @brief Rotates a 32-bit unsigned word left by n bits. */
static uint32_t rotl32(uint32_t x, uint32_t n) {
  return (x << n) | (x >> (32U - n));
}

/**
 * @brief Compresses one 64-byte message block into the SHA-1 state vector.
 */
static void sha1_block(sha1_ctx_t *c, const uint8_t b[64]) {
  uint32_t w[80], a, bb, cc, d, e;
  int i;
  for (i = 0; i < 16; ++i) {
    w[i] = ((uint32_t)b[i * 4] << 24U) | ((uint32_t)b[i * 4 + 1] << 16U) |
           ((uint32_t)b[i * 4 + 2] << 8U) | (uint32_t)b[i * 4 + 3];
  }
  for (i = 16; i < 80; ++i) {
    w[i] = rotl32(w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16], 1U);
  }
  a = c->s[0];
  bb = c->s[1];
  cc = c->s[2];
  d = c->s[3];
  e = c->s[4];
  for (i = 0; i < 80; ++i) {
    uint32_t f, k, tmp;
    if (i < 20) {
      f = (bb & cc) | ((~bb) & d);
      k = 0x5a827999U;
    } else if (i < 40) {
      f = bb ^ cc ^ d;
      k = 0x6ed9eba1U;
    } else if (i < 60) {
      f = (bb & cc) | (bb & d) | (cc & d);
      k = 0x8f1bbcdcU;
    } else {
      f = bb ^ cc ^ d;
      k = 0xca62c1d6U;
    }
    tmp = rotl32(a, 5U) + f + e + k + w[i];
    e = d;
    d = cc;
    cc = rotl32(bb, 30U);
    bb = a;
    a = tmp;
  }
  c->s[0] += a;
  c->s[1] += bb;
  c->s[2] += cc;
  c->s[3] += d;
  c->s[4] += e;
}

/**
 * @brief Computes the lowercase hexadecimal SHA-1 digest of a memory buffer.
 */
static void sha1_buf_hex(const uint8_t *data, size_t len, char hex_out[41]) {
  sha1_ctx_t c;
  size_t i, idx = 0U;
  uint64_t bits = (uint64_t)len * 8ULL;
  uint8_t tail[128];
  size_t tlen = 0U;
  c.s[0] = 0x67452301U;
  c.s[1] = 0xefcdab89U;
  c.s[2] = 0x98badcfeU;
  c.s[3] = 0x10325476U;
  c.s[4] = 0xc3d2e1f0U;
  c.count = (uint64_t)len;
  for (i = 0U; i < len; ++i) {
    c.buf[idx++] = data[i];
    if (idx == 64U) {
      sha1_block(&c, c.buf);
      idx = 0U;
    }
  }
  memcpy(tail, c.buf, idx);
  tlen = idx;
  tail[tlen++] = 0x80U;
  while ((tlen & 63U) != 56U) {
    tail[tlen++] = 0U;
  }
  for (i = 0U; i < 8U; ++i) {
    tail[tlen++] = (uint8_t)((bits >> ((7U - i) * 8U)) & 0xffULL);
  }
  for (i = 0U; i < tlen; i += 64U) {
    sha1_block(&c, tail + i);
  }
  for (i = 0U; i < 5U; ++i) {
    snprintf(hex_out + i * 8U, 9U, "%08x", c.s[i]);
  }
  hex_out[40] = '\0';
}

/** @brief Streaming RFC 1321 MD5 hash accumulator context for RPM signature
 * headers. */
typedef struct {
  uint32_t s[4];
  uint64_t count;
  uint8_t buf[64];
} md5_ctx_t;

/** @brief RFC 1321 MD5 sine-derived round constants. */
static const uint32_t KMD5[64] = {
    0xd76aa478U, 0xe8c7b756U, 0x242070dbU, 0xc1bdceeeU, 0xf57c0fafU,
    0x4787c62aU, 0xa8304613U, 0xfd469501U, 0x698098d8U, 0x8b44f7afU,
    0xffff5bb1U, 0x895cd7beU, 0x6b901122U, 0xfd987193U, 0xa679438eU,
    0x49b40821U, 0xf61e2562U, 0xc040b340U, 0x265e5a51U, 0xe9b6c7aaU,
    0xd62f105dU, 0x02441453U, 0xd8a1e681U, 0xe7d3fbc8U, 0x21e1cde6U,
    0xc33707d6U, 0xf4d50d87U, 0x455a14edU, 0xa9e3e905U, 0xfcefa3f8U,
    0x676f02d9U, 0x8d2a4c8aU, 0xfffa3942U, 0x8771f681U, 0x6d9d6122U,
    0xfde5380cU, 0xa4beea44U, 0x4bdecfa9U, 0xf6bb4b60U, 0xbebfbc70U,
    0x289b7ec6U, 0xeaa127faU, 0xd4ef3085U, 0x04881d05U, 0xd9d4d039U,
    0xe6db99e5U, 0x1fa27cf8U, 0xc4ac5665U, 0xf4292244U, 0x432aff97U,
    0xab9423a7U, 0xfc93a039U, 0x655b59c3U, 0x8f0ccc92U, 0xffeff47dU,
    0x85845dd1U, 0x6fa87e4fU, 0xfe2ce6e0U, 0xa3014314U, 0x4e0811a1U,
    0xf7537e82U, 0xbd3af235U, 0x2ad7d2bbU, 0xeb86d391U};
/** @brief RFC 1321 MD5 per-round left-rotation shift amounts. */
static const uint8_t SMD5[64] = {
    7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
    5, 9,  14, 20, 5, 9,  14, 20, 5, 9,  14, 20, 5, 9,  14, 20,
    4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
    6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21};

/**
 * @brief Compresses one 64-byte message block into the MD5 state vector.
 */
static void md5_block(md5_ctx_t *c, const uint8_t b[64]) {
  uint32_t m[16], a = c->s[0], bb = c->s[1], cc = c->s[2], d = c->s[3];
  int i;
  for (i = 0; i < 16; ++i) {
    m[i] = (uint32_t)b[i * 4] | ((uint32_t)b[i * 4 + 1] << 8U) |
           ((uint32_t)b[i * 4 + 2] << 16U) | ((uint32_t)b[i * 4 + 3] << 24U);
  }
  for (i = 0; i < 64; ++i) {
    uint32_t f, g;
    if (i < 16) {
      f = (bb & cc) | ((~bb) & d);
      g = (uint32_t)i;
    } else if (i < 32) {
      f = (d & bb) | ((~d) & cc);
      g = (uint32_t)((5 * i + 1) & 15);
    } else if (i < 48) {
      f = bb ^ cc ^ d;
      g = (uint32_t)((3 * i + 5) & 15);
    } else {
      f = cc ^ (bb | (~d));
      g = (uint32_t)((7 * i) & 15);
    }
    f = f + a + KMD5[i] + m[g];
    a = d;
    d = cc;
    cc = bb;
    bb = bb + rotl32(f, SMD5[i]);
  }
  c->s[0] += a;
  c->s[1] += bb;
  c->s[2] += cc;
  c->s[3] += d;
}

/**
 * @brief Initializes a streaming MD5 state context.
 */
static void md5_init(md5_ctx_t *c) {
  c->s[0] = 0x67452301U;
  c->s[1] = 0xefcdab89U;
  c->s[2] = 0x98badcfeU;
  c->s[3] = 0x10325476U;
  c->count = 0ULL;
}

/**
 * @brief Feeds arbitrary bytes into an active MD5 state context.
 */
static void md5_update(md5_ctx_t *c, const uint8_t *data, size_t len) {
  size_t i, idx = (size_t)(c->count & 63ULL);
  c->count += (uint64_t)len;
  for (i = 0U; i < len; ++i) {
    c->buf[idx++] = data[i];
    if (idx == 64U) {
      md5_block(c, c->buf);
      idx = 0U;
    }
  }
}

/**
 * @brief Finalizes an MD5 digest into a 16-byte raw binary output array.
 */
static void md5_final(md5_ctx_t *c, uint8_t out[16]) {
  uint64_t bits = c->count * 8ULL;
  uint8_t pad = 0x80U, zero = 0U, lenb[8];
  int i;
  md5_update(c, &pad, 1U);
  while ((c->count & 63ULL) != 56ULL) {
    md5_update(c, &zero, 1U);
  }
  for (i = 0; i < 8; ++i) {
    lenb[i] = (uint8_t)((bits >> (i * 8)) & 0xffULL);
  }
  md5_update(c, lenb, 8U);
  for (i = 0; i < 4; ++i) {
    out[i * 4] = (uint8_t)(c->s[i] & 0xffU);
    out[i * 4 + 1] = (uint8_t)((c->s[i] >> 8U) & 0xffU);
    out[i * 4 + 2] = (uint8_t)((c->s[i] >> 16U) & 0xffU);
    out[i * 4 + 3] = (uint8_t)((c->s[i] >> 24U) & 0xffU);
  }
}

/**
 * @brief Extracts the next non-empty CR/LF-delimited line from an in-place
 * mutable text cursor.
 */
static char *next_line(char **cursor) {
  char *s = *cursor;
  char *p;
  if (s == NULL || *s == '\0') {
    return NULL;
  }
  while (*s == '\r' || *s == '\n') {
    s++;
  }
  if (*s == '\0') {
    *cursor = s;
    return NULL;
  }
  p = s;
  while (*p != '\0' && *p != '\r' && *p != '\n') {
    p++;
  }
  if (*p != '\0') {
    *p = '\0';
    p++;
  }
  *cursor = p;
  return s;
}

/** @brief Serializes a 16-bit unsigned integer in big-endian network byte
 * order. */
static void put_be16(uint8_t *p, uint16_t v) {
  p[0] = (uint8_t)(v >> 8U);
  p[1] = (uint8_t)(v & 0xffU);
}
/** @brief Serializes a 32-bit unsigned integer in big-endian network byte
 * order. */
static void put_be32(uint8_t *p, uint32_t v) {
  p[0] = (uint8_t)(v >> 24U);
  p[1] = (uint8_t)((v >> 16U) & 0xffU);
  p[2] = (uint8_t)((v >> 8U) & 0xffU);
  p[3] = (uint8_t)(v & 0xffU);
}
/** @brief Deserializes a 32-bit unsigned integer from big-endian network byte
 * order. */
static uint32_t get_be32(const uint8_t *p) {
  return ((uint32_t)p[0] << 24U) | ((uint32_t)p[1] << 16U) |
         ((uint32_t)p[2] << 8U) | (uint32_t)p[3];
}

/**
 * @brief Reads an entire binary file from disk into a newly allocated buffer.
 */
static uint8_t *slurp_file(const char *path, size_t *out_len) {
  FILE *fp = fopen(path, "rb");
  long sz;
  uint8_t *buf;
  *out_len = 0U;
  if (fp == NULL) {
    return NULL;
  }
  if (fseek(fp, 0, SEEK_END) != 0) {
    fclose(fp);
    return NULL;
  }
  sz = ftell(fp);
  if (sz < 0 || fseek(fp, 0, SEEK_SET) != 0) {
    fclose(fp);
    return NULL;
  }
  buf = (uint8_t *)calloc(1U, (sz == 0) ? 1U : (size_t)sz);
  if (buf == NULL) {
    fclose(fp);
    return NULL;
  }
  if (sz > 0) {
    *out_len = fread(buf, 1U, (size_t)sz, fp);
  }
  fclose(fp);
  return buf;
}

/**
 * @brief Reads a UTF-8/ASCII text file from disk as a null-terminated heap
 * string.
 */
static char *slurp_text(const char *path) {
  size_t len = 0U;
  uint8_t *b = slurp_file(path, &len);
  char *s;
  if (b == NULL) {
    return NULL;
  }
  s = (char *)calloc(1U, len + 1U);
  if (s != NULL && len > 0U) {
    memcpy(s, b, len);
  }
  free(b);
  return s;
}

/**
 * @brief Creates a directory and all missing parent directories idempotently.
 */
static void mkdir_p(const char *dir_path) {
  char tmp[1024];
  size_t len, i;
  if (dir_path == NULL || dir_path[0] == '\0') {
    return;
  }
  snprintf(tmp, sizeof(tmp), "%s", dir_path);
  len = strlen(tmp);
  for (i = 1U; i < len; ++i) {
    if (tmp[i] == '/' || tmp[i] == '\\') {
      char ch = tmp[i];
      tmp[i] = '\0';
      if (tmp[0] != '\0') {
        (void)MKDIR_ONE(tmp);
      }
      tmp[i] = ch;
    }
  }
  (void)MKDIR_ONE(tmp);
}

/** @brief Metadata and SHA-256 digest for one staged filesystem entry in an RPM
 * payload. */
typedef struct {
  char rel[512]; /* e.g. "/opt/libscript/foo" */
  char full[1024];
  char linkto[512];
  uint16_t mode;
  uint32_t size;
  char sha256[65];
  int is_dir;
  int is_link;
} stage_item_t;

/** @brief Growable collection of `stage_item_t` payload records. */
typedef struct {
  stage_item_t *items;
  size_t count;
  size_t cap;
} stage_list_t;

/**
 * @brief Appends a `stage_item_t` record to a `stage_list_t` array.
 */
static void stage_push(stage_list_t *lst, const stage_item_t *it) {
  if (lst->count == lst->cap) {
    size_t ncap = (lst->cap == 0U) ? 64U : (lst->cap * 2U);
    stage_item_t *n =
        (stage_item_t *)realloc(lst->items, ncap * sizeof(stage_item_t));
    if (n == NULL) {
      return;
    }
    lst->items = n;
    lst->cap = ncap;
  }
  lst->items[lst->count++] = *it;
}

/**
 * @brief Lexicographical comparator sorting `stage_item_t` entries by
 * normalized relative path.
 */
static int cmp_stage_item(const void *a, const void *b) {
  const stage_item_t *ia = (const stage_item_t *)a;
  const stage_item_t *ib = (const stage_item_t *)b;
  return strcmp(ia->rel, ib->rel);
}

/**
 * @brief Recursively walks a payload staging root to populate file metadata and
 * SHA-256 digests.
 */
static void walk_stage_dir(const char *root, const char *rel_prefix,
                           stage_list_t *lst) {
  char cur_dir[1024];
  if (rel_prefix[0] == '\0') {
    snprintf(cur_dir, sizeof(cur_dir), "%s", root);
  } else {
    snprintf(cur_dir, sizeof(cur_dir), "%s%s", root, rel_prefix);
  }
#if defined(_WIN32)
  {
    char pat[1040];
    WIN32_FIND_DATAA fd;
    HANDLE h;
    snprintf(pat, sizeof(pat), "%s\\*", cur_dir);
    h = FindFirstFileA(pat, &fd);
    if (h == INVALID_HANDLE_VALUE) {
      return;
    }
    do {
      stage_item_t it;
      if (strcmp(fd.cFileName, ".") == 0 || strcmp(fd.cFileName, "..") == 0) {
        continue;
      }
      memset(&it, 0, sizeof(it));
      snprintf(it.rel, sizeof(it.rel), "%s/%s", rel_prefix, fd.cFileName);
      snprintf(it.full, sizeof(it.full), "%s\\%s", cur_dir, fd.cFileName);
      if ((fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0) {
        it.is_dir = 1;
        it.mode = (uint16_t)0040755U;
        stage_push(lst, &it);
        walk_stage_dir(root, it.rel, lst);
      } else {
        size_t flen = 0U;
        uint8_t *fbuf = slurp_file(it.full, &flen);
        size_t nlen = strlen(fd.cFileName);
        it.mode = (uint16_t)0100644U;
        if ((nlen > 3U && strcmp(fd.cFileName + nlen - 3U, ".sh") == 0) ||
            strstr(it.rel, "/bin/") != NULL ||
            strstr(it.rel, "/sbin/") != NULL ||
            strstr(it.rel, "/init.d/") != NULL) {
          it.mode = (uint16_t)0100755U;
        }
        it.size = (uint32_t)flen;
        if (fbuf != NULL) {
          sha256_buf_hex(fbuf, flen, it.sha256);
          free(fbuf);
        }
        stage_push(lst, &it);
      }
    } while (FindNextFileA(h, &fd) != 0);
    FindClose(h);
  }
#else
  {
    DIR *dp = opendir(cur_dir);
    struct dirent *de;
    if (dp == NULL) {
      return;
    }
    while ((de = readdir(dp)) != NULL) {
      struct stat st;
      stage_item_t it;
      if (strcmp(de->d_name, ".") == 0 || strcmp(de->d_name, "..") == 0) {
        continue;
      }
      memset(&it, 0, sizeof(it));
      snprintf(it.rel, sizeof(it.rel), "%s/%s", rel_prefix, de->d_name);
      snprintf(it.full, sizeof(it.full), "%s/%s", cur_dir, de->d_name);
      if (lstat(it.full, &st) != 0) {
        continue;
      }
      if (S_ISLNK(st.st_mode)) {
        ssize_t llen = readlink(it.full, it.linkto, sizeof(it.linkto) - 1U);
        if (llen < 0) {
          continue;
        }
        it.linkto[llen] = '\0';
        it.is_link = 1;
        it.mode = (uint16_t)0120777U;
        it.size = 0U;
        stage_push(lst, &it);
      } else if (S_ISDIR(st.st_mode)) {
        it.is_dir = 1;
        it.mode = (uint16_t)(0040000U | (st.st_mode & 07777U));
        stage_push(lst, &it);
        walk_stage_dir(root, it.rel, lst);
      } else if (S_ISREG(st.st_mode)) {
        size_t flen = 0U;
        uint8_t *fbuf = slurp_file(it.full, &flen);
        it.mode = (uint16_t)(0100000U | (st.st_mode & 07777U));
        it.size = (uint32_t)flen;
        if (fbuf != NULL) {
          sha256_buf_hex(fbuf, flen, it.sha256);
          free(fbuf);
        }
        stage_push(lst, &it);
      }
    }
    closedir(dp);
  }
#endif
}

/**
 * @brief Writes a single 4-byte-aligned SVR4 `070701` (`newc`) CPIO header and
 * entry payload.
 */
static int write_cpio_entry(FILE *fp, uint32_t ino, uint16_t mode,
                            uint32_t nlink, const char *cpio_name,
                            const uint8_t *payload, uint32_t payload_len) {
  char hdr[112];
  uint32_t namesize = (uint32_t)strlen(cpio_name) + 1U;
  uint32_t hpad, dpad;
  static const uint8_t zeros[4] = {0, 0, 0, 0};

  snprintf(hdr, sizeof(hdr),
           "070701%08X%08X%08X%08X%08X%08X%08X%08X%08X%08X%08X%08X%08X", ino,
           (unsigned int)mode, 0U, 0U, nlink, DET_MTIME, payload_len, 0U, 0U,
           0U, 0U, namesize, 0U);
  if (fwrite(hdr, 1U, 110U, fp) != 110U) {
    return -1;
  }
  if (fwrite(cpio_name, 1U, namesize, fp) != namesize) {
    return -1;
  }
  hpad = (4U - ((110U + namesize) & 3U)) & 3U;
  if (hpad > 0U && fwrite(zeros, 1U, hpad, fp) != hpad) {
    return -1;
  }
  if (payload_len > 0U && fwrite(payload, 1U, payload_len, fp) != payload_len) {
    return -1;
  }
  dpad = (4U - (payload_len & 3U)) & 3U;
  if (dpad > 0U && fwrite(zeros, 1U, dpad, fp) != dpad) {
    return -1;
  }
  return 0;
}

/**
 * @brief Serializes a directory tree into a deterministic SVR4 `070701`
 * (`newc`) CPIO archive.
 */
static int cmd_make_cpio(const char *stage_dir, const char *out_cpio) {
  stage_list_t lst;
  FILE *fp;
  size_t i;
  memset(&lst, 0, sizeof(lst));
  walk_stage_dir(stage_dir, "", &lst);
  if (lst.count > 1U) {
    qsort(lst.items, lst.count, sizeof(stage_item_t), cmp_stage_item);
  }
  fp = fopen(out_cpio, "wb");
  if (fp == NULL) {
    free(lst.items);
    return 1;
  }
  if (write_cpio_entry(fp, 1U, 0040755U, 2U, ".", NULL, 0U) != 0) {
    fclose(fp);
    free(lst.items);
    return 1;
  }
  for (i = 0U; i < lst.count; ++i) {
    const stage_item_t *it = &lst.items[i];
    char cname[520];
    snprintf(cname, sizeof(cname), ".%s", it->rel);
    if (it->is_dir) {
      if (write_cpio_entry(fp, (uint32_t)(i + 2U), it->mode, 2U, cname, NULL,
                           0U) != 0) {
        fclose(fp);
        free(lst.items);
        return 1;
      }
    } else if (it->is_link) {
      if (write_cpio_entry(fp, (uint32_t)(i + 2U), it->mode, 1U, cname,
                           (const uint8_t *)it->linkto,
                           (uint32_t)strlen(it->linkto)) != 0) {
        fclose(fp);
        free(lst.items);
        return 1;
      }
    } else {
      size_t flen = 0U;
      uint8_t *fbuf = slurp_file(it->full, &flen);
      int rc = write_cpio_entry(fp, (uint32_t)(i + 2U), it->mode, 1U, cname,
                                (fbuf != NULL) ? fbuf : (const uint8_t *)"",
                                (uint32_t)flen);
      free(fbuf);
      if (rc != 0) {
        fclose(fp);
        free(lst.items);
        return 1;
      }
    }
  }
  if (write_cpio_entry(fp, 0U, 0U, 1U, "TRAILER!!!", NULL, 0U) != 0) {
    fclose(fp);
    free(lst.items);
    return 1;
  }
  fclose(fp);
  free(lst.items);
  return 0;
}

/**
 * @brief Parses an 8-character ASCII hexadecimal field from a `newc` CPIO
 * header.
 */
static uint32_t parse_hex8(const uint8_t *p) {
  char tmp[9];
  memcpy(tmp, p, 8U);
  tmp[8] = '\0';
  return (uint32_t)strtoul(tmp, NULL, 16);
}

/**
 * @brief Parses an n-character ASCII octal field from an `odc` (`070707`) CPIO
 * header.
 */
static uint32_t parse_oct(const uint8_t *p, size_t n) {
  char tmp[16];
  memcpy(tmp, p, n);
  tmp[n] = '\0';
  return (uint32_t)strtoul(tmp, NULL, 8);
}

/**
 * @brief Extracts a `070701`/`070702`/`070707` CPIO archive safely into
 * `dest_dir`.
 */
static int cmd_unpack_cpio(const char *in_cpio, const char *dest_dir) {
  size_t len = 0U, off = 0U;
  uint8_t *buf = slurp_file(in_cpio, &len);
  if (buf == NULL) {
    return 1;
  }
  mkdir_p(dest_dir);

  while (off + 76U <= len) {
    uint32_t mode = 0U, namesize = 0U, filesize = 0U;
    const char *name = NULL;
    const uint8_t *fdata = NULL;

    if (off + 110U <= len && (memcmp(buf + off, "070701", 6U) == 0 ||
                              memcmp(buf + off, "070702", 6U) == 0)) {
      mode = parse_hex8(buf + off + 14U);
      filesize = parse_hex8(buf + off + 54U);
      namesize = parse_hex8(buf + off + 94U);
      off += 110U;
      if (off + namesize > len) {
        break;
      }
      name = (const char *)(buf + off);
      off += namesize;
      off = (off + 3U) & ~3U;
      if (off + filesize > len) {
        break;
      }
      fdata = buf + off;
      off += filesize;
      off = (off + 3U) & ~3U;
    } else if (memcmp(buf + off, "070707", 6U) == 0) {
      mode = parse_oct(buf + off + 18U, 6U);
      namesize = parse_oct(buf + off + 59U, 6U);
      filesize = parse_oct(buf + off + 65U, 11U);
      off += 76U;
      if (off + namesize > len) {
        break;
      }
      name = (const char *)(buf + off);
      off += namesize;
      if (off + filesize > len) {
        break;
      }
      fdata = buf + off;
      off += filesize;
    } else {
      break;
    }

    if (strcmp(name, "TRAILER!!!") == 0) {
      break;
    }
    while (name[0] == '.' && name[1] == '/') {
      name += 2;
    }
    while (name[0] == '/') {
      name += 1;
    }
    if (name[0] == '\0' || strcmp(name, ".") == 0 ||
        strstr(name, "..") != NULL) {
      continue;
    }

    {
      char dst[1024];
      uint32_t ftype = mode & 0170000U;
      snprintf(dst, sizeof(dst), "%s/%s", dest_dir, name);
      if (ftype == 0040000U) {
        mkdir_p(dst);
      } else if (ftype == 0120000U) {
        char ltarget[512];
        char parent[1024], *sl;
        size_t clen = (filesize < sizeof(ltarget) - 1U)
                          ? filesize
                          : (sizeof(ltarget) - 1U);
        memcpy(ltarget, fdata, clen);
        ltarget[clen] = '\0';
        snprintf(parent, sizeof(parent), "%s", dst);
        sl = strrchr(parent, '/');
        if (sl != NULL) {
          *sl = '\0';
          mkdir_p(parent);
        }
#if !defined(_WIN32)
        unlink(dst);
        (void)symlink(ltarget, dst);
#else
        {
          FILE *outf = fopen(dst, "wb");
          if (outf != NULL) {
            fwrite(ltarget, 1U, clen, outf);
            fclose(outf);
          }
        }
#endif
      } else {
        char parent[1024], *sl;
        FILE *outf;
        snprintf(parent, sizeof(parent), "%s", dst);
        sl = strrchr(parent, '/');
        if (sl != NULL) {
          *sl = '\0';
          mkdir_p(parent);
        }
        outf = fopen(dst, "wb");
        if (outf != NULL) {
          if (filesize > 0U) {
            (void)fwrite(fdata, 1U, filesize, outf);
          }
          fclose(outf);
#if !defined(_WIN32)
          chmod(dst, (mode_t)(mode & 07777U));
#endif
        }
      }
    }
  }
  free(buf);
  return 0;
}

/** @brief One tagged RPM v4 header index entry and its associated raw data
 * payload. */
typedef struct {
  uint32_t tag;
  uint32_t type;
  uint32_t offset;
  uint32_t count;
  uint8_t *raw;
  size_t raw_len;
} rpm_entry_t;

/** @brief Accumulator for building sorted RPM v4 signature and metadata header
 * sections. */
typedef struct {
  rpm_entry_t *entries;
  size_t count;
  size_t cap;
} rpm_hdr_builder_t;

/**
 * @brief Appends an arbitrary typed tag entry and byte payload to an RPM header
 * builder.
 */
static void hdr_add_raw(rpm_hdr_builder_t *hb, uint32_t tag, uint32_t type,
                        uint32_t item_count, const void *bytes,
                        size_t byte_len) {
  rpm_entry_t e;
  if (hb->count == hb->cap) {
    size_t ncap = (hb->cap == 0U) ? 32U : (hb->cap * 2U);
    rpm_entry_t *ne =
        (rpm_entry_t *)realloc(hb->entries, ncap * sizeof(rpm_entry_t));
    if (ne == NULL) {
      return;
    }
    hb->entries = ne;
    hb->cap = ncap;
  }
  memset(&e, 0, sizeof(e));
  e.tag = tag;
  e.type = type;
  e.count = item_count;
  e.raw_len = byte_len;
  e.raw = (uint8_t *)calloc(1U, (byte_len == 0U) ? 1U : byte_len);
  if (e.raw != NULL && byte_len > 0U) {
    memcpy(e.raw, bytes, byte_len);
  }
  hb->entries[hb->count++] = e;
}

/**
 * @brief Appends a null-terminated string or i18n-string tag to an RPM header
 * builder.
 */
static void hdr_add_str(rpm_hdr_builder_t *hb, uint32_t tag, uint32_t type,
                        const char *s) {
  const char *v = (s != NULL) ? s : "";
  hdr_add_raw(hb, tag, type, 1U, v, strlen(v) + 1U);
}

/**
 * @brief Appends a big-endian 32-bit integer array tag to an RPM header
 * builder.
 */
static void hdr_add_int32(rpm_hdr_builder_t *hb, uint32_t tag,
                          const uint32_t *vals, size_t n) {
  uint8_t *b = (uint8_t *)calloc((n == 0U) ? 1U : n, 4U);
  size_t i;
  if (b == NULL) {
    return;
  }
  for (i = 0U; i < n; ++i) {
    put_be32(b + i * 4U, vals[i]);
  }
  hdr_add_raw(hb, tag, RPM_INT32_TYPE, (uint32_t)n, b, n * 4U);
  free(b);
}

/**
 * @brief Appends a big-endian 16-bit integer array tag to an RPM header
 * builder.
 */
static void hdr_add_int16(rpm_hdr_builder_t *hb, uint32_t tag,
                          const uint16_t *vals, size_t n) {
  uint8_t *b = (uint8_t *)calloc((n == 0U) ? 1U : n, 2U);
  size_t i;
  if (b == NULL) {
    return;
  }
  for (i = 0U; i < n; ++i) {
    put_be16(b + i * 2U, vals[i]);
  }
  hdr_add_raw(hb, tag, RPM_INT16_TYPE, (uint32_t)n, b, n * 2U);
  free(b);
}

/**
 * @brief Appends a packed null-delimited string array tag to an RPM header
 * builder.
 */
static void hdr_add_str_array(rpm_hdr_builder_t *hb, uint32_t tag, char **strs,
                              size_t n) {
  size_t tot = 0U, i, pos = 0U;
  uint8_t *b;
  if (n == 0U) {
    return;
  }
  for (i = 0U; i < n; ++i) {
    tot += strlen(strs[i] ? strs[i] : "") + 1U;
  }
  b = (uint8_t *)calloc(1U, tot);
  if (b == NULL) {
    return;
  }
  for (i = 0U; i < n; ++i) {
    const char *s = strs[i] ? strs[i] : "";
    size_t sl = strlen(s) + 1U;
    memcpy(b + pos, s, sl);
    pos += sl;
  }
  hdr_add_raw(hb, tag, RPM_STRING_ARRAY_TYPE, (uint32_t)n, b, tot);
  free(b);
}

/**
 * @brief Comparator ordering `rpm_entry_t` records by ascending RPM tag number.
 */
static int cmp_rpm_entry(const void *a, const void *b) {
  const rpm_entry_t *ea = (const rpm_entry_t *)a;
  const rpm_entry_t *eb = (const rpm_entry_t *)b;
  return (ea->tag < eb->tag) ? -1 : ((ea->tag > eb->tag) ? 1 : 0);
}

/**
 * @brief Serializes an RPM v4 header structure with an immutable region trailer
 * (`62` or `63`).
 */
static uint8_t *hdr_serialize(rpm_hdr_builder_t *hb, uint32_t region_tag,
                              int pad_8, size_t *out_len) {
  size_t store_cap = 256U, store_len = 0U, i, nindex, total_len, padded_len;
  uint8_t *store, *out;
  uint8_t trailer[16];
  uint32_t region_off;

  if (hb->count > 1U) {
    qsort(hb->entries, hb->count, sizeof(rpm_entry_t), cmp_rpm_entry);
  }
  for (i = 0U; i < hb->count; ++i) {
    store_cap += hb->entries[i].raw_len + 8U;
  }
  store = (uint8_t *)calloc(1U, store_cap);
  if (store == NULL) {
    *out_len = 0U;
    return NULL;
  }

  for (i = 0U; i < hb->count; ++i) {
    size_t align = 1U;
    if (hb->entries[i].type == RPM_INT16_TYPE) {
      align = 2U;
    } else if (hb->entries[i].type == RPM_INT32_TYPE) {
      align = 4U;
    }
    while ((store_len % align) != 0U) {
      store[store_len++] = 0U;
    }
    hb->entries[i].offset = (uint32_t)store_len;
    if (hb->entries[i].raw_len > 0U) {
      memcpy(store + store_len, hb->entries[i].raw, hb->entries[i].raw_len);
      store_len += hb->entries[i].raw_len;
    }
  }

  nindex = hb->count + 1U;
  region_off = (uint32_t)store_len;
  put_be32(trailer + 0U, region_tag);
  put_be32(trailer + 4U, RPM_BIN_TYPE);
  put_be32(trailer + 8U, (uint32_t)(-(int32_t)(nindex * 16U)));
  put_be32(trailer + 12U, 16U);
  memcpy(store + store_len, trailer, 16U);
  store_len += 16U;

  total_len = 16U + nindex * 16U + store_len;
  padded_len = pad_8 ? ((total_len + 7U) & ~7U) : total_len;
  out = (uint8_t *)calloc(1U, padded_len);
  if (out == NULL) {
    free(store);
    *out_len = 0U;
    return NULL;
  }

  out[0] = 0x8eU;
  out[1] = 0xadU;
  out[2] = 0xe8U;
  out[3] = 0x01U;
  put_be32(out + 8U, (uint32_t)nindex);
  put_be32(out + 12U, (uint32_t)store_len);

  /* Index 0: Region tag (62 or 63) */
  put_be32(out + 16U, region_tag);
  put_be32(out + 20U, RPM_BIN_TYPE);
  put_be32(out + 24U, region_off);
  put_be32(out + 28U, 16U);

  for (i = 0U; i < hb->count; ++i) {
    uint8_t *ix = out + 16U + (i + 1U) * 16U;
    put_be32(ix + 0U, hb->entries[i].tag);
    put_be32(ix + 4U, hb->entries[i].type);
    put_be32(ix + 8U, hb->entries[i].offset);
    put_be32(ix + 12U, hb->entries[i].count);
  }
  memcpy(out + 16U + nindex * 16U, store, store_len);
  free(store);
  *out_len = padded_len;
  return out;
}

/**
 * @brief Releases all heap allocations owned by an `rpm_hdr_builder_t`.
 */
static void hdr_free(rpm_hdr_builder_t *hb) {
  size_t i;
  for (i = 0U; i < hb->count; ++i) {
    free(hb->entries[i].raw);
  }
  free(hb->entries);
  memset(hb, 0, sizeof(*hb));
}

/** @brief Parallel arrays of dependency capability names, RPMSENSE flags, and
 * EVR strings. */
typedef struct {
  char **names;
  uint32_t *flags;
  char **vers;
  size_t count;
  size_t cap;
} dep_vec_t;

/**
 * @brief Duplicates a C string onto the heap using ISO C11 `calloc`.
 */
static char *dup_cstr(const char *s) {
  size_t l = strlen(s ? s : "");
  char *d = (char *)calloc(1U, l + 1U);
  if (d != NULL) {
    memcpy(d, s ? s : "", l);
  }
  return d;
}

/**
 * @brief Appends a `(name, sense_flags, version)` tuple to a `dep_vec_t`.
 */
static void dep_push(dep_vec_t *dv, const char *n, uint32_t f, const char *v) {
  if (dv->count == dv->cap) {
    size_t nc = (dv->cap == 0U) ? 16U : (dv->cap * 2U);
    dv->names = (char **)realloc(dv->names, nc * sizeof(char *));
    dv->flags = (uint32_t *)realloc(dv->flags, nc * sizeof(uint32_t));
    dv->vers = (char **)realloc(dv->vers, nc * sizeof(char *));
    dv->cap = nc;
  }
  dv->names[dv->count] = dup_cstr(n);
  dv->flags[dv->count] = f;
  dv->vers[dv->count] = dup_cstr(v);
  dv->count++;
}

/**
 * @brief Releases all strings and arrays owned by a `dep_vec_t`.
 */
static void dep_free(dep_vec_t *dv) {
  size_t i;
  for (i = 0U; i < dv->count; ++i) {
    free(dv->names[i]);
    free(dv->vers[i]);
  }
  free(dv->names);
  free(dv->flags);
  free(dv->vers);
}

/**
 * @brief Parses pipe-delimited `name|sense|version` dependency lines from a
 * text file.
 */
static void load_dep_file(dep_vec_t *dv, const char *path) {
  char *txt;
  char *cur, *line;
  if (path == NULL || path[0] == '\0') {
    return;
  }
  txt = slurp_text(path);
  if (txt == NULL) {
    return;
  }
  cur = txt;
  while ((line = next_line(&cur)) != NULL) {
    char *p1, *p2;
    uint32_t fl = 0U;
    if (line[0] == '\0' || line[0] == '#') {
      continue;
    }
    p1 = strchr(line, '|');
    if (p1 == NULL) {
      dep_push(dv, line, 0U, "");
      continue;
    }
    *p1++ = '\0';
    p2 = strchr(p1, '|');
    if (p2 != NULL) {
      *p2++ = '\0';
    } else {
      p2 = "";
    }
    if (strstr(p1, "<") != NULL) {
      fl |= RPMSENSE_LESS;
    }
    if (strstr(p1, ">") != NULL) {
      fl |= RPMSENSE_GREATER;
    }
    if (strstr(p1, "=") != NULL) {
      fl |= RPMSENSE_EQUAL;
    }
    dep_push(dv, line, fl, p2);
  }
  free(txt);
}

/** @brief Parsed key-value package metadata and scriptlet/dependency file paths
 * for RPM assembly. */
typedef struct {
  char name[128];
  char version[64];
  char release[64];
  char summary[256];
  char license[128];
  char vendor[128];
  char group[128];
  char url[256];
  char arch[32];
  uint32_t payload_uncomp_size;
  char desc_file[512];
  char prein_file[512];
  char postin_file[512];
  char preun_file[512];
  char postun_file[512];
  char requires_file[512];
  char provides_file[512];
  char recommends_file[512];
  char conflicts_file[512];
} rpm_manifest_t;

/**
 * @brief Populates an `rpm_manifest_t` with defaults and overrides from a
 * `KEY=VALUE` manifest file.
 */
static void parse_manifest_kv(const char *path, rpm_manifest_t *m) {
  char *txt = slurp_text(path);
  char *line;
  memset(m, 0, sizeof(*m));
  snprintf(m->name, sizeof(m->name), "libscript-pkg");
  snprintf(m->version, sizeof(m->version), "1.0.0");
  snprintf(m->release, sizeof(m->release), "1");
  snprintf(m->summary, sizeof(m->summary), "LibScript Package");
  snprintf(m->license, sizeof(m->license), "MIT");
  snprintf(m->vendor, sizeof(m->vendor), "LibScript");
  snprintf(m->group, sizeof(m->group), "Applications/System");
  snprintf(m->url, sizeof(m->url), "https://github.com/SamuelMarks/libscript");
  snprintf(m->arch, sizeof(m->arch), "x86_64");
  if (txt == NULL) {
    return;
  }
  {
    char *cur = txt;
    while ((line = next_line(&cur)) != NULL) {
      char *eq = strchr(line, '=');
      if (eq == NULL || line[0] == '#') {
        continue;
      }
      *eq++ = '\0';
      if (strcmp(line, "NAME") == 0) {
        snprintf(m->name, sizeof(m->name), "%s", eq);
      } else if (strcmp(line, "VERSION") == 0) {
        snprintf(m->version, sizeof(m->version), "%s", eq);
      } else if (strcmp(line, "RELEASE") == 0) {
        snprintf(m->release, sizeof(m->release), "%s", eq);
      } else if (strcmp(line, "SUMMARY") == 0) {
        snprintf(m->summary, sizeof(m->summary), "%s", eq);
      } else if (strcmp(line, "LICENSE") == 0) {
        snprintf(m->license, sizeof(m->license), "%s", eq);
      } else if (strcmp(line, "VENDOR") == 0) {
        snprintf(m->vendor, sizeof(m->vendor), "%s", eq);
      } else if (strcmp(line, "GROUP") == 0) {
        snprintf(m->group, sizeof(m->group), "%s", eq);
      } else if (strcmp(line, "URL") == 0) {
        snprintf(m->url, sizeof(m->url), "%s", eq);
      } else if (strcmp(line, "ARCH") == 0) {
        snprintf(m->arch, sizeof(m->arch), "%s", eq);
      } else if (strcmp(line, "UNCOMPRESSED_SIZE") == 0) {
        m->payload_uncomp_size = (uint32_t)strtoul(eq, NULL, 10);
      } else if (strcmp(line, "DESCRIPTION_FILE") == 0) {
        snprintf(m->desc_file, sizeof(m->desc_file), "%s", eq);
      } else if (strcmp(line, "PREIN_FILE") == 0) {
        snprintf(m->prein_file, sizeof(m->prein_file), "%s", eq);
      } else if (strcmp(line, "POSTIN_FILE") == 0) {
        snprintf(m->postin_file, sizeof(m->postin_file), "%s", eq);
      } else if (strcmp(line, "PREUN_FILE") == 0) {
        snprintf(m->preun_file, sizeof(m->preun_file), "%s", eq);
      } else if (strcmp(line, "POSTUN_FILE") == 0) {
        snprintf(m->postun_file, sizeof(m->postun_file), "%s", eq);
      } else if (strcmp(line, "REQUIRES_FILE") == 0) {
        snprintf(m->requires_file, sizeof(m->requires_file), "%s", eq);
      } else if (strcmp(line, "PROVIDES_FILE") == 0) {
        snprintf(m->provides_file, sizeof(m->provides_file), "%s", eq);
      } else if (strcmp(line, "RECOMMENDS_FILE") == 0) {
        snprintf(m->recommends_file, sizeof(m->recommends_file), "%s", eq);
      } else if (strcmp(line, "CONFLICTS_FILE") == 0) {
        snprintf(m->conflicts_file, sizeof(m->conflicts_file), "%s", eq);
      }
    }
  }
  free(txt);
}

/**
 * @brief Assembles a complete RPM v4 binary package (lead, SHA-256/SHA-1/MD5
 * signature header, metadata header, and compressed CPIO payload).
 */
static int cmd_pack_rpm(const char *out_rpm, const char *kv_path,
                        const char *stage_dir, const char *payload_gz_path) {
  rpm_manifest_t m;
  stage_list_t st;
  size_t pay_len = 0U, meta_len = 0U, sig_len = 0U, i;
  uint8_t *pay_buf = slurp_file(payload_gz_path, &pay_len);
  rpm_hdr_builder_t meta_hb, sig_hb;
  uint8_t *meta_hdr, *sig_hdr;
  uint8_t lead[96];
  uint32_t buildtime = DET_MTIME, total_installed = 0U, digest_algo = 8U;
  char *desc_txt = NULL, *prein = NULL, *postin = NULL, *preun = NULL,
       *postun = NULL;
  char *i18n_arr[1] = {"C"};
  dep_vec_t reqs, provs, recs, confs;
  char sha256_hex[65], sha1_hex[41];
  uint8_t md5_raw[16];
  md5_ctx_t md5c;
  uint32_t sig_size, sig_paysize;
  FILE *outf;

  if (pay_buf == NULL) {
    fprintf(stderr, "[ERROR] Cannot read compressed payload: %s\n",
            payload_gz_path);
    return 1;
  }
  parse_manifest_kv(kv_path, &m);
  memset(&st, 0, sizeof(st));
  walk_stage_dir(stage_dir, "", &st);
  if (st.count > 1U) {
    qsort(st.items, st.count, sizeof(stage_item_t), cmp_stage_item);
  }

  memset(&meta_hb, 0, sizeof(meta_hb));
  hdr_add_str_array(&meta_hb, 100U, i18n_arr, 1U);
  hdr_add_str(&meta_hb, 1000U, RPM_STRING_TYPE, m.name);
  hdr_add_str(&meta_hb, 1001U, RPM_STRING_TYPE, m.version);
  hdr_add_str(&meta_hb, 1002U, RPM_STRING_TYPE, m.release);
  hdr_add_str(&meta_hb, 1004U, RPM_I18NSTRING_TYPE, m.summary);
  if (m.desc_file[0] != '\0') {
    desc_txt = slurp_text(m.desc_file);
  }
  hdr_add_str(&meta_hb, 1005U, RPM_I18NSTRING_TYPE,
              desc_txt ? desc_txt : m.summary);
  hdr_add_int32(&meta_hb, 1006U, &buildtime, 1U);
  for (i = 0U; i < st.count; ++i) {
    total_installed += st.items[i].size;
  }
  hdr_add_int32(&meta_hb, 1009U, &total_installed, 1U);
  hdr_add_str(&meta_hb, 1011U, RPM_STRING_TYPE, m.vendor);
  hdr_add_str(&meta_hb, 1014U, RPM_STRING_TYPE, m.license);
  hdr_add_str(&meta_hb, 1016U, RPM_I18NSTRING_TYPE, m.group);
  hdr_add_str(&meta_hb, 1020U, RPM_STRING_TYPE, m.url);
  hdr_add_str(&meta_hb, 1021U, RPM_STRING_TYPE, "linux");
  hdr_add_str(&meta_hb, 1022U, RPM_STRING_TYPE, m.arch);

  if (m.prein_file[0] != '\0') {
    prein = slurp_text(m.prein_file);
  }
  if (m.postin_file[0] != '\0') {
    postin = slurp_text(m.postin_file);
  }
  if (m.preun_file[0] != '\0') {
    preun = slurp_text(m.preun_file);
  }
  if (m.postun_file[0] != '\0') {
    postun = slurp_text(m.postun_file);
  }
  if (prein && prein[0]) {
    hdr_add_str(&meta_hb, 1023U, RPM_STRING_TYPE, prein);
    hdr_add_str(&meta_hb, 1085U, RPM_STRING_TYPE, "/bin/sh");
  }
  if (postin && postin[0]) {
    hdr_add_str(&meta_hb, 1024U, RPM_STRING_TYPE, postin);
    hdr_add_str(&meta_hb, 1086U, RPM_STRING_TYPE, "/bin/sh");
  }
  if (preun && preun[0]) {
    hdr_add_str(&meta_hb, 1025U, RPM_STRING_TYPE, preun);
    hdr_add_str(&meta_hb, 1087U, RPM_STRING_TYPE, "/bin/sh");
  }
  if (postun && postun[0]) {
    hdr_add_str(&meta_hb, 1026U, RPM_STRING_TYPE, postun);
    hdr_add_str(&meta_hb, 1088U, RPM_STRING_TYPE, "/bin/sh");
  }

  /* File arrays */
  if (st.count > 0U) {
    uint32_t *fsizes = (uint32_t *)calloc(st.count, 4U);
    uint16_t *fmodes = (uint16_t *)calloc(st.count, 2U);
    uint16_t *frdevs = (uint16_t *)calloc(st.count, 2U);
    uint32_t *fmtimes = (uint32_t *)calloc(st.count, 4U);
    uint32_t *fflags = (uint32_t *)calloc(st.count, 4U);
    uint32_t *diridx = (uint32_t *)calloc(st.count, 4U);
    char **fdigests = (char **)calloc(st.count, sizeof(char *));
    char **flinktos = (char **)calloc(st.count, sizeof(char *));
    char **fusers = (char **)calloc(st.count, sizeof(char *));
    char **fgroups = (char **)calloc(st.count, sizeof(char *));
    char **basenames = (char **)calloc(st.count, sizeof(char *));
    char **dirnames = (char **)calloc(st.count, sizeof(char *));
    size_t ndirs = 0U;

    for (i = 0U; i < st.count; ++i) {
      char dpart[512];
      const char *sl = strrchr(st.items[i].rel, '/');
      size_t di, found = (size_t)-1;
      fsizes[i] = st.items[i].size;
      fmodes[i] = st.items[i].mode;
      fmtimes[i] = DET_MTIME;
      fdigests[i] = st.items[i].sha256;
      flinktos[i] = st.items[i].linkto;
      fusers[i] = "root";
      fgroups[i] = "root";
      if (strncmp(st.items[i].rel, "/etc/", 5U) == 0 && !st.items[i].is_dir) {
        fflags[i] = RPMFILE_CONFIG | RPMFILE_NOREPLACE;
      } else if (strncmp(st.items[i].rel, "/usr/share/licenses/", 20U) == 0 &&
                 !st.items[i].is_dir) {
        fflags[i] = RPMFILE_LICENSE;
      }
      if (sl != NULL) {
        size_t dlen = (size_t)(sl - st.items[i].rel) + 1U;
        memcpy(dpart, st.items[i].rel, dlen);
        dpart[dlen] = '\0';
        basenames[i] = dup_cstr(sl + 1);
      } else {
        snprintf(dpart, sizeof(dpart), "/");
        basenames[i] = dup_cstr(st.items[i].rel);
      }
      for (di = 0U; di < ndirs; ++di) {
        if (strcmp(dirnames[di], dpart) == 0) {
          found = di;
          break;
        }
      }
      if (found == (size_t)-1) {
        found = ndirs;
        dirnames[ndirs++] = dup_cstr(dpart);
      }
      diridx[i] = (uint32_t)found;
    }

    hdr_add_int32(&meta_hb, 1028U, fsizes, st.count);
    hdr_add_int16(&meta_hb, 1030U, fmodes, st.count);
    hdr_add_int16(&meta_hb, 1033U, frdevs, st.count);
    hdr_add_int32(&meta_hb, 1034U, fmtimes, st.count);
    hdr_add_str_array(&meta_hb, 1035U, fdigests, st.count);
    hdr_add_str_array(&meta_hb, 1036U, flinktos, st.count);
    hdr_add_int32(&meta_hb, 1037U, fflags, st.count);
    hdr_add_str_array(&meta_hb, 1039U, fusers, st.count);
    hdr_add_str_array(&meta_hb, 1040U, fgroups, st.count);
    hdr_add_int32(&meta_hb, 1116U, diridx, st.count);
    hdr_add_str_array(&meta_hb, 1117U, basenames, st.count);
    hdr_add_str_array(&meta_hb, 1118U, dirnames, ndirs);
    hdr_add_int32(&meta_hb, 5011U, &digest_algo, 1U);

    for (i = 0U; i < st.count; ++i) {
      free(basenames[i]);
    }
    for (i = 0U; i < ndirs; ++i) {
      free(dirnames[i]);
    }
    free(fsizes);
    free(fmodes);
    free(frdevs);
    free(fmtimes);
    free(fflags);
    free(diridx);
    free(fdigests);
    free(flinktos);
    free(fusers);
    free(fgroups);
    free(basenames);
    free(dirnames);
  }

  /* Provides, Requires, Recommends, Conflicts */
  memset(&reqs, 0, sizeof(reqs));
  memset(&provs, 0, sizeof(provs));
  memset(&recs, 0, sizeof(recs));
  memset(&confs, 0, sizeof(confs));

  {
    char evr[140];
    snprintf(evr, sizeof(evr), "%s-%s", m.version, m.release);
    dep_push(&provs, m.name, RPMSENSE_EQUAL, evr);
  }
  load_dep_file(&provs, m.provides_file);

  dep_push(&reqs, "rpmlib(CompressedFileNames)",
           RPMSENSE_RPMLIB | RPMSENSE_LESS | RPMSENSE_EQUAL, "3.0.4-1");
  dep_push(&reqs, "rpmlib(FileDigests)",
           RPMSENSE_RPMLIB | RPMSENSE_LESS | RPMSENSE_EQUAL, "4.6.0-1");
  dep_push(&reqs, "rpmlib(PayloadFilesHavePrefix)",
           RPMSENSE_RPMLIB | RPMSENSE_LESS | RPMSENSE_EQUAL, "4.0-1");
  if ((prein && prein[0]) || (postin && postin[0]) || (preun && preun[0]) ||
      (postun && postun[0])) {
    dep_push(&reqs, "/bin/sh", 0U, "");
  }
  load_dep_file(&reqs, m.requires_file);
  load_dep_file(&recs, m.recommends_file);
  load_dep_file(&confs, m.conflicts_file);

  if (provs.count > 0U) {
    hdr_add_str_array(&meta_hb, 1047U, provs.names, provs.count);
    hdr_add_int32(&meta_hb, 1112U, provs.flags, provs.count);
    hdr_add_str_array(&meta_hb, 1113U, provs.vers, provs.count);
  }
  if (reqs.count > 0U) {
    hdr_add_int32(&meta_hb, 1048U, reqs.flags, reqs.count);
    hdr_add_str_array(&meta_hb, 1049U, reqs.names, reqs.count);
    hdr_add_str_array(&meta_hb, 1050U, reqs.vers, reqs.count);
  }
  if (confs.count > 0U) {
    hdr_add_int32(&meta_hb, 1053U, confs.flags, confs.count);
    hdr_add_str_array(&meta_hb, 1054U, confs.names, confs.count);
    hdr_add_str_array(&meta_hb, 1055U, confs.vers, confs.count);
  }
  if (recs.count > 0U) {
    hdr_add_str_array(&meta_hb, 5046U, recs.names, recs.count);
    hdr_add_str_array(&meta_hb, 5047U, recs.vers, recs.count);
    hdr_add_int32(&meta_hb, 5048U, recs.flags, recs.count);
  }

  hdr_add_str(&meta_hb, 1124U, RPM_STRING_TYPE, "cpio");
  hdr_add_str(&meta_hb, 1125U, RPM_STRING_TYPE, "gzip");
  hdr_add_str(&meta_hb, 1126U, RPM_STRING_TYPE, "9");

  meta_hdr = hdr_serialize(&meta_hb, 63U, 0, &meta_len);
  hdr_free(&meta_hb);
  dep_free(&reqs);
  dep_free(&provs);
  dep_free(&recs);
  dep_free(&confs);
  free(desc_txt);
  free(prein);
  free(postin);
  free(preun);
  free(postun);
  free(st.items);

  if (meta_hdr == NULL) {
    free(pay_buf);
    return 1;
  }

  /* Signature Header */
  sha256_buf_hex(meta_hdr, meta_len, sha256_hex);
  sha1_buf_hex(meta_hdr, meta_len, sha1_hex);
  md5_init(&md5c);
  md5_update(&md5c, meta_hdr, meta_len);
  md5_update(&md5c, pay_buf, pay_len);
  md5_final(&md5c, md5_raw);

  sig_size = (uint32_t)(meta_len + pay_len);
  sig_paysize =
      (m.payload_uncomp_size > 0U) ? m.payload_uncomp_size : (uint32_t)pay_len;

  memset(&sig_hb, 0, sizeof(sig_hb));
  hdr_add_str(&sig_hb, 269U, RPM_STRING_TYPE, sha1_hex);
  hdr_add_str(&sig_hb, 273U, RPM_STRING_TYPE, sha256_hex);
  hdr_add_int32(&sig_hb, 1000U, &sig_size, 1U);
  hdr_add_raw(&sig_hb, 1004U, RPM_BIN_TYPE, 16U, md5_raw, 16U);
  hdr_add_int32(&sig_hb, 1007U, &sig_paysize, 1U);
  sig_hdr = hdr_serialize(&sig_hb, 62U, 1, &sig_len);
  hdr_free(&sig_hb);
  if (sig_hdr == NULL) {
    free(meta_hdr);
    free(pay_buf);
    return 1;
  }

  /* 96-byte RPM Lead */
  memset(lead, 0, sizeof(lead));
  lead[0] = 0xedU;
  lead[1] = 0xabU;
  lead[2] = 0xeeU;
  lead[3] = 0xdbU;
  lead[4] = 3U;
  lead[5] = 0U;
  put_be16(lead + 6U, 0U); /* binary package */
  if (strcmp(m.arch, "aarch64") == 0 || strcmp(m.arch, "arm64") == 0) {
    put_be16(lead + 8U, 16U);
  } else if (strcmp(m.arch, "noarch") == 0) {
    put_be16(lead + 8U, 255U);
  } else {
    put_be16(lead + 8U, 1U);
  }
  snprintf((char *)(lead + 10U), 66U, "%s-%s-%s", m.name, m.version, m.release);
  put_be16(lead + 76U, 1U); /* Linux */
  put_be16(lead + 78U, 5U); /* RPMSIGTYPE_HEADERSIG */

  outf = fopen(out_rpm, "wb");
  if (outf == NULL) {
    free(sig_hdr);
    free(meta_hdr);
    free(pay_buf);
    return 1;
  }
  if (fwrite(lead, 1U, 96U, outf) != 96U ||
      fwrite(sig_hdr, 1U, sig_len, outf) != sig_len ||
      fwrite(meta_hdr, 1U, meta_len, outf) != meta_len ||
      fwrite(pay_buf, 1U, pay_len, outf) != pay_len) {
    fclose(outf);
    free(sig_hdr);
    free(meta_hdr);
    free(pay_buf);
    return 1;
  }
  fclose(outf);
  free(sig_hdr);
  free(meta_hdr);
  free(pay_buf);
  return 0;
}

/**
 * @brief Validates RPM v4 lead/header magic bytes and computes offsets to the
 * metadata header and compressed payload.
 */
static int locate_rpm_sections(const uint8_t *buf, size_t len,
                               size_t *meta_off_out, size_t *meta_total_out,
                               size_t *pay_off_out) {
  uint32_t sig_ni, sig_hs, meta_ni, meta_hs;
  size_t sig_raw, sig_padded, meta_off, meta_total;
  if (len < 128U || buf[0] != 0xedU || buf[1] != 0xabU || buf[2] != 0xeeU ||
      buf[3] != 0xdbU) {
    return -1;
  }
  if (buf[96] != 0x8eU || buf[97] != 0xadU || buf[98] != 0xe8U ||
      buf[99] != 0x01U) {
    return -1;
  }
  sig_ni = get_be32(buf + 104U);
  sig_hs = get_be32(buf + 108U);
  sig_raw = 16U + (size_t)sig_ni * 16U + (size_t)sig_hs;
  sig_padded = (sig_raw + 7U) & ~7U;
  meta_off = 96U + sig_padded;
  if (meta_off + 16U > len || buf[meta_off] != 0x8eU ||
      buf[meta_off + 1U] != 0xadU || buf[meta_off + 2U] != 0xe8U ||
      buf[meta_off + 3U] != 0x01U) {
    meta_off = 96U + sig_raw;
    if (meta_off + 16U > len || buf[meta_off] != 0x8eU ||
        buf[meta_off + 1U] != 0xadU) {
      return -1;
    }
  }
  meta_ni = get_be32(buf + meta_off + 8U);
  meta_hs = get_be32(buf + meta_off + 12U);
  meta_total = 16U + (size_t)meta_ni * 16U + (size_t)meta_hs;
  if (meta_off + meta_total > len) {
    return -1;
  }
  *meta_off_out = meta_off;
  *meta_total_out = meta_total;
  *pay_off_out = meta_off + meta_total;
  return 0;
}

/**
 * @brief Prints a comma-separated RPM string-array tag (`PROVIDES`, `REQUIRES`,
 * `CONFLICTS`, `RECOMMENDS`) excluding internal `rpmlib(...)` capabilities.
 */
static void print_str_array_csv(const char *key, const uint8_t *store,
                                size_t store_len, uint32_t off, uint32_t cnt) {
  uint32_t i;
  size_t p = off;
  int first = 1;
  printf("%s=", key);
  for (i = 0U; i < cnt && p < store_len; ++i) {
    const char *s = (const char *)(store + p);
    size_t sl = strlen(s);
    if (strncmp(s, "rpmlib(", 7U) != 0 && strcmp(s, "/bin/sh") != 0) {
      printf("%s%s", first ? "" : ",", s);
      first = 0;
    }
    p += sl + 1U;
  }
  printf("\n");
}

/**
 * @brief Inspects RPM v4 metadata tags or extracts embedded
 * `prein`/`postin`/`preun`/`postun` scriptlets.
 */
static int cmd_inspect_rpm(const char *in_rpm, const char *scripts_dir) {
  size_t len = 0U, meta_off = 0U, meta_total = 0U, pay_off = 0U;
  uint8_t *buf = slurp_file(in_rpm, &len);
  uint32_t ni, hs, i;
  const uint8_t *ix_base, *store;
  char file_sha[65];
  int has_prein = 0, has_postin = 0, has_preun = 0, has_postun = 0;

  if (buf == NULL ||
      locate_rpm_sections(buf, len, &meta_off, &meta_total, &pay_off) != 0) {
    fprintf(stderr, "[ERROR] Invalid or corrupt RPM v4 binary: %s\n", in_rpm);
    free(buf);
    return 1;
  }
  sha256_buf_hex(buf, len, file_sha);
  ni = get_be32(buf + meta_off + 8U);
  hs = get_be32(buf + meta_off + 12U);
  ix_base = buf + meta_off + 16U;
  store = ix_base + (size_t)ni * 16U;

  if (scripts_dir != NULL) {
    mkdir_p(scripts_dir);
  } else {
    printf("FORMAT=rpm\nFILE_SIZE=%lu\nPAYLOAD_SIZE=%lu\nSHA256=%s\n",
           (unsigned long)len, (unsigned long)(len - pay_off), file_sha);
  }

  for (i = 0U; i < ni; ++i) {
    const uint8_t *ix = ix_base + (size_t)i * 16U;
    uint32_t tag = get_be32(ix + 0U);
    uint32_t type = get_be32(ix + 4U);
    uint32_t off = get_be32(ix + 8U);
    uint32_t cnt = get_be32(ix + 12U);
    if (off >= hs) {
      continue;
    }

    if (scripts_dir != NULL) {
      const char *sname = NULL;
      if (tag == 1023U) {
        sname = "prein";
      } else if (tag == 1024U) {
        sname = "postin";
      } else if (tag == 1025U) {
        sname = "preun";
      } else if (tag == 1026U) {
        sname = "postun";
      }
      if (sname != NULL &&
          (type == RPM_STRING_TYPE || type == RPM_I18NSTRING_TYPE)) {
        char spath[1024];
        const char *sc = (const char *)(store + off);
        FILE *sfp;
        snprintf(spath, sizeof(spath), "%s/%s", scripts_dir, sname);
        sfp = fopen(spath, "wb");
        if (sfp != NULL) {
          if (strncmp(sc, "#!", 2U) != 0) {
            fprintf(sfp, "#!/bin/sh\n");
          }
          fwrite(sc, 1U, strlen(sc), sfp);
          fclose(sfp);
        }
      }
      continue;
    }

    if (tag == 1000U) {
      printf("NAME=%s\n", (const char *)(store + off));
    } else if (tag == 1001U) {
      printf("VERSION=%s\n", (const char *)(store + off));
    } else if (tag == 1002U) {
      printf("RELEASE=%s\n", (const char *)(store + off));
    } else if (tag == 1004U) {
      printf("SUMMARY=%s\n", (const char *)(store + off));
    } else if (tag == 1009U && off + 4U <= hs) {
      printf("INSTALLED_SIZE=%u\n", get_be32(store + off));
    } else if (tag == 1014U) {
      printf("LICENSE=%s\n", (const char *)(store + off));
    } else if (tag == 1020U) {
      printf("URL=%s\n", (const char *)(store + off));
    } else if (tag == 1022U) {
      printf("ARCH=%s\n", (const char *)(store + off));
    } else if (tag == 1023U) {
      has_prein = 1;
    } else if (tag == 1024U) {
      has_postin = 1;
    } else if (tag == 1025U) {
      has_preun = 1;
    } else if (tag == 1026U) {
      has_postun = 1;
    } else if (tag == 1047U && type == RPM_STRING_ARRAY_TYPE) {
      print_str_array_csv("PROVIDES", store, hs, off, cnt);
    } else if (tag == 1049U && type == RPM_STRING_ARRAY_TYPE) {
      print_str_array_csv("REQUIRES", store, hs, off, cnt);
    } else if (tag == 1054U && type == RPM_STRING_ARRAY_TYPE) {
      print_str_array_csv("CONFLICTS", store, hs, off, cnt);
    } else if (tag == 5046U && type == RPM_STRING_ARRAY_TYPE) {
      print_str_array_csv("RECOMMENDS", store, hs, off, cnt);
    }
  }
  if (scripts_dir == NULL) {
    printf("HAS_PREIN=%d\nHAS_POSTIN=%d\nHAS_PREUN=%d\nHAS_POSTUN=%d\n",
           has_prein, has_postin, has_preun, has_postun);
  }
  free(buf);
  return 0;
}

/**
 * @brief Extracts the raw gzip-compressed SVR4 CPIO payload stream from an RPM
 * v4 binary archive.
 */
static int cmd_extract_payload(const char *in_rpm, const char *out_gz) {
  size_t len = 0U, meta_off = 0U, meta_total = 0U, pay_off = 0U;
  uint8_t *buf = slurp_file(in_rpm, &len);
  FILE *fp;
  if (buf == NULL ||
      locate_rpm_sections(buf, len, &meta_off, &meta_total, &pay_off) != 0) {
    fprintf(stderr, "[ERROR] Invalid RPM v4 archive: %s\n", in_rpm);
    free(buf);
    return 1;
  }
  fp = fopen(out_gz, "wb");
  if (fp == NULL) {
    free(buf);
    return 1;
  }
  if (len > pay_off &&
      fwrite(buf + pay_off, 1U, len - pay_off, fp) != (len - pay_off)) {
    fclose(fp);
    free(buf);
    return 1;
  }
  fclose(fp);
  free(buf);
  return 0;
}

/**
 * @brief CLI entry point dispatching CPIO creation/extraction and RPM v4
 * packing/inspection.
 */
int main(int argc, char **argv) {
  if (argc < 2 || strcmp(argv[1], "--help") == 0 ||
      strcmp(argv[1], "-h") == 0) {
    printf("Usage:\n"
           "  %s --make-cpio <stage_dir> <out.cpio>\n"
           "  %s --unpack-cpio <in.cpio> <dest_dir>\n"
           "  %s --pack <out.rpm> <manifest.kv> <stage_dir> <payload.cpio.gz>\n"
           "  %s --inspect <in.rpm>\n"
           "  %s --extract-payload <in.rpm> <out.cpio.gz>\n"
           "  %s --extract-scripts <in.rpm> <out_dir>\n",
           argv[0], argv[0], argv[0], argv[0], argv[0], argv[0]);
    return (argc >= 2 &&
            (strcmp(argv[1], "--help") == 0 || strcmp(argv[1], "-h") == 0))
               ? 0
               : 1;
  }
  if (strcmp(argv[1], "--make-cpio") == 0 && argc == 4) {
    return cmd_make_cpio(argv[2], argv[3]);
  }
  if (strcmp(argv[1], "--unpack-cpio") == 0 && argc == 4) {
    return cmd_unpack_cpio(argv[2], argv[3]);
  }
  if (strcmp(argv[1], "--pack") == 0 && argc == 6) {
    return cmd_pack_rpm(argv[2], argv[3], argv[4], argv[5]);
  }
  if (strcmp(argv[1], "--inspect") == 0 && argc == 3) {
    return cmd_inspect_rpm(argv[2], NULL);
  }
  if (strcmp(argv[1], "--extract-payload") == 0 && argc == 4) {
    return cmd_extract_payload(argv[2], argv[3]);
  }
  if (strcmp(argv[1], "--extract-scripts") == 0 && argc == 4) {
    return cmd_inspect_rpm(argv[2], argv[3]);
  }
  fprintf(stderr, "[ERROR] Invalid arguments to ls-rpm-pack (try --help)\n");
  return 1;
}
