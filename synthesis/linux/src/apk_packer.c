/**
 * ## Overview
 * Zero-dependency ISO C11 Alpine Linux APKv2 (.apk) multi-stream gzip package
 * builder, POSIX `ustar` tar serializer (supporting `--no-eof` for `abuild-tar
 * --cut` control streams), RFC 1952 + RFC 1951 multi-member gzip stream
 * splitter/inflater, and `.PKGINFO` / `datahash` verifier operating across
 * Linux, macOS, Windows, FreeBSD, and illumos.
 *
 * ## Usage
 * ls-apk-pack --make-tar <src_dir> <out.tar> [--no-eof] [--flat-root]
 * ls-apk-pack --sha256 <file>
 * ls-apk-pack --sha1 <file>
 * ls-apk-pack --concat <out.apk> <stream1.gz> <stream2.gz> [stream3.gz]
 * ls-apk-pack --inspect <in.apk>
 * ls-apk-pack --extract <in.apk> <dest_dir> [--keep-meta]
 */

#if !defined(_WIN32) && !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if defined(_WIN32)
#include <direct.h>
#include <windows.h>
#define MKDIR_ONE(p) _mkdir(p)
#else
#include <dirent.h>
#include <sys/stat.h>
#include <unistd.h>
#define MKDIR_ONE(p) mkdir((p), 0755)
#endif

#define DET_MTIME 1700000000UL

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
/** @brief Rotates a 32-bit unsigned word left by n bits. */
static uint32_t rotl32(uint32_t x, uint32_t n) {
  return (x << n) | (x >> (32U - n));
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
 * @brief Computes the lowercase hexadecimal SHA-256 digest of a byte buffer.
 */
static void sha256_buf_hex(const uint8_t *data, size_t len, char hex_out[65]) {
  sha256_ctx_t c;
  size_t i, idx = 0U;
  uint64_t bits = (uint64_t)len * 8ULL;
  uint8_t tail[128];
  size_t tlen = 0U;
  c.s[0] = 0x6a09e667U;
  c.s[1] = 0xbb67ae85U;
  c.s[2] = 0x3c6ef372U;
  c.s[3] = 0xa54ff53aU;
  c.s[4] = 0x510e527fU;
  c.s[5] = 0x9b05688cU;
  c.s[6] = 0x1f83d9abU;
  c.s[7] = 0x5be0cd19U;
  c.count = (uint64_t)len;
  for (i = 0U; i < len; ++i) {
    c.buf[idx++] = data[i];
    if (idx == 64U) {
      sha256_block(&c, c.buf);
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
    sha256_block(&c, tail + i);
  }
  for (i = 0U; i < 8U; ++i) {
    snprintf(hex_out + i * 8U, 9U, "%08x", c.s[i]);
  }
  hex_out[64] = '\0';
}

/**
 * @brief Computes the lowercase hexadecimal SHA-1 digest of a byte buffer.
 */
static void sha1_buf_hex(const uint8_t *data, size_t len, char hex_out[41]) {
  uint32_t s[5] = {0x67452301U, 0xefcdab89U, 0x98badcfeU, 0x10325476U,
                   0xc3d2e1f0U};
  size_t nblocks, bi;
  uint64_t bits = (uint64_t)len * 8ULL;
  size_t pad_len = ((len + 9U + 63U) & ~63U);
  uint8_t *msg = (uint8_t *)calloc(1U, pad_len);
  int i;
  if (msg == NULL) {
    hex_out[0] = '\0';
    return;
  }
  if (len > 0U) {
    memcpy(msg, data, len);
  }
  msg[len] = 0x80U;
  for (i = 0; i < 8; ++i) {
    msg[pad_len - 8U + (size_t)i] =
        (uint8_t)((bits >> ((7 - i) * 8)) & 0xffULL);
  }
  nblocks = pad_len / 64U;
  for (bi = 0U; bi < nblocks; ++bi) {
    const uint8_t *b = msg + bi * 64U;
    uint32_t w[80], a = s[0], bb = s[1], cc = s[2], d = s[3], e = s[4];
    for (i = 0; i < 16; ++i) {
      w[i] = ((uint32_t)b[i * 4] << 24U) | ((uint32_t)b[i * 4 + 1] << 16U) |
             ((uint32_t)b[i * 4 + 2] << 8U) | (uint32_t)b[i * 4 + 3];
    }
    for (i = 16; i < 80; ++i) {
      w[i] = rotl32(w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16], 1U);
    }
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
    s[0] += a;
    s[1] += bb;
    s[2] += cc;
    s[3] += d;
    s[4] += e;
  }
  free(msg);
  for (i = 0; i < 5; ++i) {
    snprintf(hex_out + i * 8, 9U, "%08x", s[i]);
  }
  hex_out[40] = '\0';
}

/**
 * @brief Computes the IEEE 802.3 CRC-32 checksum over a byte buffer.
 */
static uint32_t crc32_calc(const uint8_t *buf, size_t len) {
  uint32_t crc = 0xffffffffU;
  size_t i;
  int bit;
  for (i = 0U; i < len; ++i) {
    crc ^= (uint32_t)buf[i];
    for (bit = 0; bit < 8; ++bit) {
      crc = (crc >> 1U) ^ ((crc & 1U) ? 0xedb88320U : 0U);
    }
  }
  return ~crc;
}

/**
 * @brief Reads an entire file from disk into a newly allocated buffer.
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

/** @brief LSB-first bitstream reader for RFC 1951 DEFLATE decompression. */
typedef struct {
  const uint8_t *src;
  size_t len;
  size_t byte_pos;
  uint32_t bitbuf;
  int bitcnt;
  int err;
} bit_reader_t;

/** @brief Canonical prefix-code lookup table for DEFLATE literal/length and
 * distance alphabets. */
typedef struct {
  uint16_t counts[16];
  uint16_t symbols[288];
} huff_t;

/**
 * @brief Consumes n LSB-first bits from the DEFLATE input bitstream.
 */
static uint32_t br_bits(bit_reader_t *br, int n) {
  uint32_t val;
  while (br->bitcnt < n) {
    if (br->byte_pos >= br->len) {
      br->err = 1;
      return 0U;
    }
    br->bitbuf |= ((uint32_t)br->src[br->byte_pos++]) << br->bitcnt;
    br->bitcnt += 8;
  }
  val = br->bitbuf & ((1U << n) - 1U);
  br->bitbuf >>= n;
  br->bitcnt -= n;
  return val;
}

/**
 * @brief Builds a canonical Huffman decoding table from per-symbol bit lengths.
 */
static void huff_build(huff_t *h, const uint8_t *lengths, int num) {
  uint16_t offs[16];
  int i, sum = 0;
  memset(h, 0, sizeof(*h));
  for (i = 0; i < num; ++i) {
    if (lengths[i] > 0U && lengths[i] < 16U) {
      h->counts[lengths[i]]++;
    }
  }
  offs[0] = 0U;
  for (i = 1; i < 16; ++i) {
    offs[i] = (uint16_t)sum;
    sum += h->counts[i];
  }
  for (i = 0; i < num; ++i) {
    if (lengths[i] > 0U && lengths[i] < 16U) {
      h->symbols[offs[lengths[i]]++] = (uint16_t)i;
    }
  }
}

/**
 * @brief Decodes the next canonical Huffman symbol from the bitstream.
 */
static int huff_decode(bit_reader_t *br, const huff_t *h) {
  int code = 0, first = 0, index = 0, len;
  for (len = 1; len < 16; ++len) {
    int cnt;
    code |= (int)br_bits(br, 1);
    if (br->err) {
      return -1;
    }
    cnt = h->counts[len];
    if (code - cnt < first) {
      return h->symbols[index + (code - first)];
    }
    index += cnt;
    first += cnt;
    first <<= 1;
    code <<= 1;
  }
  br->err = 1;
  return -1;
}

/** @brief Dynamically growing byte buffer receiving decompressed DEFLATE
 * output. */
typedef struct {
  uint8_t *data;
  size_t len;
  size_t cap;
} out_buf_t;

/**
 * @brief Appends a single byte to a dynamically resizing output buffer.
 */
static int ob_put(out_buf_t *ob, uint8_t b) {
  if (ob->len == ob->cap) {
    size_t nc = (ob->cap == 0U) ? 8192U : (ob->cap * 2U);
    uint8_t *nd = (uint8_t *)realloc(ob->data, nc);
    if (nd == NULL) {
      return -1;
    }
    ob->data = nd;
    ob->cap = nc;
  }
  ob->data[ob->len++] = b;
  return 0;
}

/**
 * @brief Inflates a fixed- or dynamic-Huffman compressed DEFLATE block into
 * `ob`.
 */
static int inflate_huff_block(bit_reader_t *br, const huff_t *litlen,
                              const huff_t *dist, out_buf_t *ob) {
  static const uint16_t lbase[29] = {
      3,  4,  5,  6,  7,  8,  9,  10, 11,  13,  15,  17,  19,  23, 27,
      31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258};
  static const uint8_t lext[29] = {0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2,
                                   2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0};
  static const uint16_t dbase[30] = {
      1,    2,    3,    4,    5,    7,    9,    13,    17,    25,
      33,   49,   65,   97,   129,  193,  257,  385,   513,   769,
      1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577};
  static const uint8_t dext[30] = {0, 0, 0,  0,  1,  1,  2,  2,  3,  3,
                                   4, 4, 5,  5,  6,  6,  7,  7,  8,  8,
                                   9, 9, 10, 10, 11, 11, 12, 12, 13, 13};
  for (;;) {
    int sym = huff_decode(br, litlen);
    if (sym < 0) {
      return -1;
    }
    if (sym < 256) {
      if (ob_put(ob, (uint8_t)sym) != 0) {
        return -1;
      }
    } else if (sym == 256) {
      return 0;
    } else {
      uint32_t length, distance, i;
      int dsym;
      sym -= 257;
      if (sym >= 29) {
        return -1;
      }
      length = lbase[sym] + br_bits(br, lext[sym]);
      dsym = huff_decode(br, dist);
      if (dsym < 0 || dsym >= 30) {
        return -1;
      }
      distance = dbase[dsym] + br_bits(br, dext[dsym]);
      if (br->err || distance == 0U || distance > ob->len) {
        return -1;
      }
      for (i = 0U; i < length; ++i) {
        uint8_t c = ob->data[ob->len - distance];
        if (ob_put(ob, c) != 0) {
          return -1;
        }
      }
    }
  }
}

/**
 * @brief Decodes one RFC 1952 gzip member starting at `src + *pos_io` and
 * advances `*pos_io` to the next member.
 */
static int gunzip_one_member(const uint8_t *src, size_t src_len, size_t *pos_io,
                             out_buf_t *ob) {
  size_t p = *pos_io;
  uint8_t flg;
  bit_reader_t br;
  int bfinal = 0;
  uint32_t exp_crc, exp_isize, got_crc;

  memset(ob, 0, sizeof(*ob));
  if (p + 18U > src_len || src[p] != 0x1fU || src[p + 1U] != 0x8bU ||
      src[p + 2U] != 0x08U) {
    return -1;
  }
  flg = src[p + 3U];
  p += 10U;
  if ((flg & 0x04U) != 0U) { /* FEXTRA */
    uint16_t xlen;
    if (p + 2U > src_len) {
      return -1;
    }
    xlen = (uint16_t)src[p] | ((uint16_t)src[p + 1U] << 8U);
    p += 2U + xlen;
  }
  if ((flg & 0x08U) != 0U) { /* FNAME */
    while (p < src_len && src[p] != 0U) {
      p++;
    }
    p++;
  }
  if ((flg & 0x10U) != 0U) { /* FCOMMENT */
    while (p < src_len && src[p] != 0U) {
      p++;
    }
    p++;
  }
  if ((flg & 0x02U) != 0U) {
    p += 2U;
  } /* FHCRC */
  if (p > src_len) {
    return -1;
  }

  memset(&br, 0, sizeof(br));
  br.src = src;
  br.len = src_len;
  br.byte_pos = p;

  while (!bfinal) {
    uint32_t btype;
    bfinal = (int)br_bits(&br, 1);
    btype = br_bits(&br, 2);
    if (br.err) {
      free(ob->data);
      return -1;
    }

    if (btype == 0U) { /* Stored block */
      uint16_t blen, nlen;
      size_t bi;
      br.bitbuf = 0U;
      br.bitcnt = 0;
      if (br.byte_pos + 4U > br.len) {
        free(ob->data);
        return -1;
      }
      blen =
          (uint16_t)src[br.byte_pos] | ((uint16_t)src[br.byte_pos + 1U] << 8U);
      nlen = (uint16_t)src[br.byte_pos + 2U] |
             ((uint16_t)src[br.byte_pos + 3U] << 8U);
      br.byte_pos += 4U;
      if ((uint16_t)(~blen) != nlen || br.byte_pos + blen > br.len) {
        free(ob->data);
        return -1;
      }
      for (bi = 0U; bi < blen; ++bi) {
        if (ob_put(ob, src[br.byte_pos++]) != 0) {
          free(ob->data);
          return -1;
        }
      }
    } else if (btype == 1U) { /* Fixed Huffman */
      uint8_t ll[288], dl[32];
      huff_t hl, hd;
      int i;
      for (i = 0; i <= 143; ++i) {
        ll[i] = 8U;
      }
      for (i = 144; i <= 255; ++i) {
        ll[i] = 9U;
      }
      for (i = 256; i <= 279; ++i) {
        ll[i] = 7U;
      }
      for (i = 280; i <= 287; ++i) {
        ll[i] = 8U;
      }
      for (i = 0; i < 32; ++i) {
        dl[i] = 5U;
      }
      huff_build(&hl, ll, 288);
      huff_build(&hd, dl, 32);
      if (inflate_huff_block(&br, &hl, &hd, ob) != 0) {
        free(ob->data);
        return -1;
      }
    } else if (btype == 2U) { /* Dynamic Huffman */
      static const uint8_t cl_order[19] = {16, 17, 18, 0, 8,  7, 9,  6, 10, 5,
                                           11, 4,  12, 3, 13, 2, 14, 1, 15};
      int hlit = (int)br_bits(&br, 5) + 257;
      int hdist = (int)br_bits(&br, 5) + 1;
      int hclen = (int)br_bits(&br, 4) + 4;
      uint8_t cl_len[19], lengths[320];
      huff_t hcl, hl, hd;
      int i = 0;
      memset(cl_len, 0, sizeof(cl_len));
      for (i = 0; i < hclen; ++i) {
        cl_len[cl_order[i]] = (uint8_t)br_bits(&br, 3);
      }
      huff_build(&hcl, cl_len, 19);
      memset(lengths, 0, sizeof(lengths));
      i = 0;
      while (i < hlit + hdist) {
        int sym = huff_decode(&br, &hcl);
        if (sym < 0) {
          free(ob->data);
          return -1;
        }
        if (sym < 16) {
          lengths[i++] = (uint8_t)sym;
        } else {
          int rep = 0;
          uint8_t prev = 0U;
          if (sym == 16) {
            if (i == 0) {
              free(ob->data);
              return -1;
            }
            prev = lengths[i - 1];
            rep = (int)br_bits(&br, 2) + 3;
          } else if (sym == 17) {
            rep = (int)br_bits(&br, 3) + 3;
          } else {
            rep = (int)br_bits(&br, 7) + 11;
          }
          if (i + rep > hlit + hdist) {
            free(ob->data);
            return -1;
          }
          while (rep-- > 0) {
            lengths[i++] = prev;
          }
        }
      }
      huff_build(&hl, lengths, hlit);
      huff_build(&hd, lengths + hlit, hdist);
      if (inflate_huff_block(&br, &hl, &hd, ob) != 0) {
        free(ob->data);
        return -1;
      }
    } else {
      free(ob->data);
      return -1;
    }
  }

  p = br.byte_pos;
  if (p + 8U > src_len) {
    free(ob->data);
    return -1;
  }
  exp_crc = (uint32_t)src[p] | ((uint32_t)src[p + 1U] << 8U) |
            ((uint32_t)src[p + 2U] << 16U) | ((uint32_t)src[p + 3U] << 24U);
  exp_isize = (uint32_t)src[p + 4U] | ((uint32_t)src[p + 5U] << 8U) |
              ((uint32_t)src[p + 6U] << 16U) | ((uint32_t)src[p + 7U] << 24U);
  got_crc = crc32_calc(ob->data ? ob->data : (const uint8_t *)"", ob->len);
  if (got_crc != exp_crc || ((uint32_t)ob->len) != exp_isize) {
    free(ob->data);
    return -1;
  }
  *pos_io = p + 8U;
  return 0;
}

/** @brief Metadata for a single filesystem entry staged for POSIX ustar
 * serialization. */
typedef struct {
  char rel[512];
  char full[1024];
  char linkto[100];
  uint32_t mode;
  uint32_t size;
  char typeflag;
} tar_item_t;

/** @brief Growable array of `tar_item_t` entries collected from a directory
 * tree. */
typedef struct {
  tar_item_t *items;
  size_t count;
  size_t cap;
} tar_list_t;

/**
 * @brief Appends a `tar_item_t` descriptor to a `tar_list_t` collection.
 */
static void tar_push(tar_list_t *lst, const tar_item_t *it) {
  if (lst->count == lst->cap) {
    size_t nc = (lst->cap == 0U) ? 64U : (lst->cap * 2U);
    tar_item_t *ni = (tar_item_t *)realloc(lst->items, nc * sizeof(tar_item_t));
    if (ni == NULL) {
      return;
    }
    lst->items = ni;
    lst->cap = nc;
  }
  lst->items[lst->count++] = *it;
}

/**
 * @brief Comparator ordering `.PKGINFO` first followed by lexicographical
 * relative paths.
 */
static int cmp_tar_item(const void *a, const void *b) {
  const tar_item_t *ta = (const tar_item_t *)a;
  const tar_item_t *tb = (const tar_item_t *)b;
  /* Ensure .PKGINFO is always first in control archives */
  if (strcmp(ta->rel, ".PKGINFO") == 0) {
    return -1;
  }
  if (strcmp(tb->rel, ".PKGINFO") == 0) {
    return 1;
  }
  return strcmp(ta->rel, tb->rel);
}

/**
 * @brief Recursively traverses a host directory tree to collect entries for
 * ustar archiving.
 */
static void walk_tar_dir(const char *root, const char *rel_prefix,
                         tar_list_t *lst) {
  char cur_dir[1024];
  if (rel_prefix[0] == '\0') {
    snprintf(cur_dir, sizeof(cur_dir), "%s", root);
  } else {
    snprintf(cur_dir, sizeof(cur_dir), "%s/%s", root, rel_prefix);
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
      tar_item_t it;
      if (strcmp(fd.cFileName, ".") == 0 || strcmp(fd.cFileName, "..") == 0) {
        continue;
      }
      memset(&it, 0, sizeof(it));
      if (rel_prefix[0] == '\0') {
        snprintf(it.rel, sizeof(it.rel), "%s", fd.cFileName);
      } else {
        snprintf(it.rel, sizeof(it.rel), "%s/%s", rel_prefix, fd.cFileName);
      }
      snprintf(it.full, sizeof(it.full), "%s\\%s", cur_dir, fd.cFileName);
      if ((fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0) {
        size_t rl = strlen(it.rel);
        char sub[512];
        snprintf(sub, sizeof(sub), "%s", it.rel);
        if (rl + 1U < sizeof(it.rel)) {
          it.rel[rl] = '/';
          it.rel[rl + 1U] = '\0';
        }
        it.mode = 0755U;
        it.typeflag = '5';
        tar_push(lst, &it);
        walk_tar_dir(root, sub, lst);
      } else {
        size_t fl = 0U;
        uint8_t *fb = slurp_file(it.full, &fl);
        free(fb);
        it.size = (uint32_t)fl;
        it.typeflag = '0';
        it.mode = (strncmp(fd.cFileName, ".pre-", 5U) == 0 ||
                   strncmp(fd.cFileName, ".post-", 6U) == 0 ||
                   strstr(it.rel, "bin/") != NULL ||
                   strstr(it.rel, "init.d/") != NULL)
                      ? 0755U
                      : 0644U;
        tar_push(lst, &it);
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
      tar_item_t it;
      char sub[512];
      if (strcmp(de->d_name, ".") == 0 || strcmp(de->d_name, "..") == 0) {
        continue;
      }
      memset(&it, 0, sizeof(it));
      if (rel_prefix[0] == '\0') {
        snprintf(it.rel, sizeof(it.rel), "%s", de->d_name);
      } else {
        snprintf(it.rel, sizeof(it.rel), "%s/%s", rel_prefix, de->d_name);
      }
      snprintf(sub, sizeof(sub), "%s", it.rel);
      snprintf(it.full, sizeof(it.full), "%s/%s", cur_dir, de->d_name);
      if (lstat(it.full, &st) != 0) {
        continue;
      }
      if (S_ISLNK(st.st_mode)) {
        ssize_t ll = readlink(it.full, it.linkto, sizeof(it.linkto) - 1U);
        if (ll < 0) {
          continue;
        }
        it.linkto[ll] = '\0';
        it.mode = 0777U;
        it.typeflag = '2';
        tar_push(lst, &it);
      } else if (S_ISDIR(st.st_mode)) {
        size_t rl = strlen(it.rel);
        if (rl + 1U < sizeof(it.rel)) {
          it.rel[rl] = '/';
          it.rel[rl + 1U] = '\0';
        }
        it.mode = (uint32_t)(st.st_mode & 07777U);
        it.typeflag = '5';
        tar_push(lst, &it);
        walk_tar_dir(root, sub, lst);
      } else if (S_ISREG(st.st_mode)) {
        it.mode = (uint32_t)(st.st_mode & 07777U);
        it.size = (uint32_t)st.st_size;
        it.typeflag = '0';
        tar_push(lst, &it);
      }
    }
    closedir(dp);
  }
#endif
}

/**
 * @brief Writes a 512-byte POSIX ustar header and padded payload for one
 * archive entry.
 */
static int write_ustar_entry(FILE *fp, const tar_item_t *it) {
  uint8_t blk[512];
  size_t nlen = strlen(it->rel), i;
  uint32_t chksum = 0U;

  memset(blk, 0, sizeof(blk));
  if (nlen <= 100U) {
    memcpy(blk, it->rel, nlen);
  } else {
    const char *sl = strrchr(it->rel, '/');
    if (sl == NULL || (size_t)(sl - it->rel) > 155U || strlen(sl + 1) > 100U) {
      fprintf(stderr, "[ERROR] Tar path too long for ustar: %s\n", it->rel);
      return -1;
    }
    memcpy(blk + 345U, it->rel, (size_t)(sl - it->rel));
    memcpy(blk, sl + 1, strlen(sl + 1));
  }
  snprintf((char *)(blk + 100U), 8U, "%07o", it->mode);
  snprintf((char *)(blk + 108U), 8U, "%07o", 0U);
  snprintf((char *)(blk + 116U), 8U, "%07o", 0U);
  snprintf((char *)(blk + 124U), 12U, "%011lo",
           (unsigned long)((it->typeflag == '0') ? it->size : 0U));
  snprintf((char *)(blk + 136U), 12U, "%011lo", DET_MTIME);
  memset(blk + 148U, ' ', 8U);
  blk[156] = (uint8_t)it->typeflag;
  if (it->typeflag == '2') {
    snprintf((char *)(blk + 157U), 100U, "%s", it->linkto);
  }
  memcpy(blk + 257U, "ustar\00000", 8U);
  snprintf((char *)(blk + 265U), 32U, "root");
  snprintf((char *)(blk + 297U), 32U, "root");

  for (i = 0U; i < 512U; ++i) {
    chksum += blk[i];
  }
  snprintf((char *)(blk + 148U), 7U, "%06o", chksum);
  blk[154] = '\0';
  blk[155] = ' ';

  if (fwrite(blk, 1U, 512U, fp) != 512U) {
    return -1;
  }
  if (it->typeflag == '0' && it->size > 0U) {
    size_t fl = 0U, pad;
    uint8_t *fb = slurp_file(it->full, &fl);
    uint8_t zpad[512];
    if (fb == NULL) {
      return -1;
    }
    if (fwrite(fb, 1U, fl, fp) != fl) {
      free(fb);
      return -1;
    }
    free(fb);
    pad = (512U - (fl & 511U)) & 511U;
    if (pad > 0U) {
      memset(zpad, 0, pad);
      if (fwrite(zpad, 1U, pad, fp) != pad) {
        return -1;
      }
    }
  }
  return 0;
}

/**
 * @brief Builds a deterministic POSIX ustar archive from `src_dir`, optionally
 * omitting EOF zero blocks.
 */
static int cmd_make_tar(const char *src_dir, const char *out_tar, int no_eof) {
  tar_list_t lst;
  FILE *fp;
  size_t i;
  memset(&lst, 0, sizeof(lst));
  walk_tar_dir(src_dir, "", &lst);
  if (lst.count > 1U) {
    qsort(lst.items, lst.count, sizeof(tar_item_t), cmp_tar_item);
  }
  fp = fopen(out_tar, "wb");
  if (fp == NULL) {
    free(lst.items);
    return 1;
  }
  for (i = 0U; i < lst.count; ++i) {
    if (write_ustar_entry(fp, &lst.items[i]) != 0) {
      fclose(fp);
      free(lst.items);
      return 1;
    }
  }
  if (!no_eof) {
    uint8_t eof_blk[1024];
    memset(eof_blk, 0, sizeof(eof_blk));
    if (fwrite(eof_blk, 1U, 1024U, fp) != 1024U) {
      fclose(fp);
      free(lst.items);
      return 1;
    }
  }
  fclose(fp);
  free(lst.items);
  return 0;
}

/**
 * @brief Unpacks an in-memory POSIX ustar byte stream into destination/metadata
 * directories and captures `.PKGINFO`.
 */
static void unpack_ustar_mem(const uint8_t *tar_buf, size_t tar_len,
                             const char *dest_dir, const char *meta_dir,
                             char **pkginfo_out) {
  size_t off = 0U;
  while (off + 512U <= tar_len) {
    const uint8_t *blk = tar_buf + off;
    char full_name[260], sz_str[13], mode_str[9];
    unsigned long fsize, fmode;
    char typeflag;
    int all_zero = 1;
    size_t zi;

    for (zi = 0U; zi < 512U; ++zi) {
      if (blk[zi] != 0U) {
        all_zero = 0;
        break;
      }
    }
    if (all_zero) {
      off += 512U;
      continue;
    }

    if (blk[345] != 0U) {
      snprintf(full_name, sizeof(full_name), "%.155s/%.100s",
               (const char *)(blk + 345U), (const char *)blk);
    } else {
      snprintf(full_name, sizeof(full_name), "%.100s", (const char *)blk);
    }
    memcpy(sz_str, blk + 124U, 12U);
    sz_str[12] = '\0';
    memcpy(mode_str, blk + 100U, 8U);
    mode_str[8] = '\0';
    fsize = strtoul(sz_str, NULL, 8);
    fmode = strtoul(mode_str, NULL, 8);
    typeflag = (char)blk[156];
    off += 512U;
    if (off + fsize > tar_len) {
      break;
    }

    {
      const char *clean = full_name;
      while (clean[0] == '.' && clean[1] == '/') {
        clean += 2;
      }
      while (clean[0] == '/') {
        clean += 1;
      }

      if (strcmp(clean, ".PKGINFO") == 0 && pkginfo_out != NULL &&
          *pkginfo_out == NULL) {
        *pkginfo_out = (char *)calloc(1U, fsize + 1U);
        if (*pkginfo_out != NULL && fsize > 0UL) {
          memcpy(*pkginfo_out, tar_buf + off, fsize);
        }
      }

      if (clean[0] != '\0' && strstr(clean, "..") == NULL) {
        int is_meta = (clean[0] == '.' && strchr(clean, '/') == NULL);
        const char *base_out = is_meta ? meta_dir : dest_dir;
        if (base_out != NULL) {
          char dst[1024];
          snprintf(dst, sizeof(dst), "%s/%s", base_out, clean);
          if (typeflag == '5') {
            mkdir_p(dst);
          } else if (typeflag == '2') {
            char ltarget[101], parent[1024], *sl;
            memcpy(ltarget, blk + 157U, 100U);
            ltarget[100] = '\0';
            snprintf(parent, sizeof(parent), "%s", dst);
            sl = strrchr(parent, '/');
            if (sl != NULL) {
              *sl = '\0';
              mkdir_p(parent);
            }
#if !defined(_WIN32)
            unlink(dst);
            (void)symlink(ltarget, dst);
#endif
          } else if (typeflag == '0' || typeflag == '\0') {
            char parent[1024], *sl;
            FILE *fp;
            snprintf(parent, sizeof(parent), "%s", dst);
            sl = strrchr(parent, '/');
            if (sl != NULL) {
              *sl = '\0';
              mkdir_p(parent);
            }
            fp = fopen(dst, "wb");
            if (fp != NULL) {
              if (fsize > 0UL) {
                (void)fwrite(tar_buf + off, 1U, fsize, fp);
              }
              fclose(fp);
#if !defined(_WIN32)
              chmod(dst, (mode_t)(fmode & 07777UL));
#endif
            }
          }
        }
      }
    }
    off += (fsize + 511UL) & ~511UL;
  }
}

/**
 * @brief Inspects or extracts a multi-stream APKv2 archive and validates its
 * `.PKGINFO` SHA-256 `datahash`.
 */
static int process_apk(const char *in_apk, const char *dest_dir, int keep_meta,
                       int inspect_only) {
  size_t total_len = 0U, pos = 0U;
  uint8_t *buf = slurp_file(in_apk, &total_len);
  size_t m_starts[4], m_lens[4];
  out_buf_t members[4];
  size_t m_count = 0U, ctrl_idx = 0U, data_idx = 1U;
  int signed_apk = 0;
  char *pkginfo = NULL;
  char actual_datahash[65] = "";
  char apk_sha1[41] = "";

  if (buf == NULL || total_len < 36U) {
    fprintf(stderr, "[ERROR] Cannot read or truncated .apk archive: %s\n",
            in_apk);
    free(buf);
    return 1;
  }
  sha1_buf_hex(buf, total_len, apk_sha1);

  while (pos < total_len && m_count < 4U) {
    m_starts[m_count] = pos;
    if (gunzip_one_member(buf, total_len, &pos, &members[m_count]) != 0) {
      size_t j;
      fprintf(stderr, "[ERROR] Invalid gzip stream %lu inside %s\n",
              (unsigned long)m_count, in_apk);
      for (j = 0U; j < m_count; ++j) {
        free(members[j].data);
      }
      free(buf);
      return 1;
    }
    m_lens[m_count] = pos - m_starts[m_count];
    m_count++;
  }

  if (m_count < 2U) {
    size_t j;
    fprintf(stderr,
            "[ERROR] Invalid APKv2 archive %s: expected >= 2 concatenated gzip "
            "streams, got %lu\n",
            in_apk, (unsigned long)m_count);
    for (j = 0U; j < m_count; ++j) {
      free(members[j].data);
    }
    free(buf);
    return 1;
  }

  if (members[0].len >= 10U &&
      strncmp((const char *)members[0].data, ".SIGN.", 6U) == 0) {
    signed_apk = 1;
    ctrl_idx = 1U;
    data_idx = 2U;
    if (m_count < 3U) {
      size_t j;
      fprintf(stderr, "[ERROR] Signed APKv2 archive %s missing data stream\n",
              in_apk);
      for (j = 0U; j < m_count; ++j) {
        free(members[j].data);
      }
      free(buf);
      return 1;
    }
  }

  sha256_buf_hex(buf + m_starts[data_idx], m_lens[data_idx], actual_datahash);

  {
    char meta_sub[1024];
    const char *meta_out = NULL;
    if (!inspect_only && dest_dir != NULL) {
      mkdir_p(dest_dir);
      if (keep_meta) {
        snprintf(meta_sub, sizeof(meta_sub), "%s/.apk_meta", dest_dir);
        mkdir_p(meta_sub);
        meta_out = meta_sub;
      }
    }
    if (signed_apk && meta_out != NULL) {
      unpack_ustar_mem(members[0].data, members[0].len, NULL, meta_out, NULL);
    }
    unpack_ustar_mem(members[ctrl_idx].data, members[ctrl_idx].len, NULL,
                     meta_out, &pkginfo);
    if (!inspect_only && dest_dir != NULL) {
      unpack_ustar_mem(members[data_idx].data, members[data_idx].len, dest_dir,
                       meta_out, NULL);
    }
  }

  {
    size_t j;
    for (j = 0U; j < m_count; ++j) {
      free(members[j].data);
    }
  }
  free(buf);

  if (pkginfo == NULL) {
    fprintf(stderr, "[ERROR] APKv2 control stream missing .PKGINFO in %s\n",
            in_apk);
    return 1;
  }

  /* Verify datahash if present in .PKGINFO */
  {
    const char *dh = strstr(pkginfo, "datahash = ");
    if (dh != NULL) {
      dh += 11;
      if (strncmp(dh, actual_datahash, 64U) != 0) {
        fprintf(stderr,
                "[ERROR] APKv2 datahash mismatch in %s (expected %.64s, actual "
                "%s)\n",
                in_apk, dh, actual_datahash);
        free(pkginfo);
        return 1;
      }
    }
  }

  if (inspect_only) {
    printf("FORMAT=apk\nSTREAMS=%lu\nSIGNED=%d\nFILE_SIZE=%lu\nSHA1=%s\nACTUAL_"
           "DATAHASH=%s\n%s",
           (unsigned long)m_count, signed_apk, (unsigned long)total_len,
           apk_sha1, actual_datahash, pkginfo);
  }
  free(pkginfo);
  return 0;
}

/**
 * @brief Concatenates verified RFC 1952 gzip streams into a single multi-stream
 * APKv2 archive.
 */
static int cmd_concat(const char *out_apk, int nfiles, char **files) {
  FILE *out = fopen(out_apk, "wb");
  int i;
  if (out == NULL) {
    return 1;
  }
  for (i = 0; i < nfiles; ++i) {
    size_t l = 0U;
    uint8_t *b = slurp_file(files[i], &l);
    if (b == NULL || l < 18U || b[0] != 0x1fU || b[1] != 0x8bU) {
      fprintf(stderr, "[ERROR] Invalid gzip stream input: %s\n", files[i]);
      free(b);
      fclose(out);
      return 1;
    }
    if (fwrite(b, 1U, l, out) != l) {
      free(b);
      fclose(out);
      return 1;
    }
    free(b);
  }
  fclose(out);
  return 0;
}

/**
 * @brief CLI entry point dispatching APKv2 tar creation, hashing, stream
 * concatenation, inspection, and extraction.
 */
int main(int argc, char **argv) {
  if (argc < 2 || strcmp(argv[1], "--help") == 0 ||
      strcmp(argv[1], "-h") == 0) {
    printf("Usage:\n"
           "  %s --make-tar <src_dir> <out.tar> [--no-eof]\n"
           "  %s --sha256 <file>\n"
           "  %s --sha1 <file>\n"
           "  %s --concat <out.apk> <part1.gz> <part2.gz> [part3.gz]\n"
           "  %s --inspect <in.apk>\n"
           "  %s --extract <in.apk> <dest_dir> [--keep-meta]\n",
           argv[0], argv[0], argv[0], argv[0], argv[0], argv[0]);
    return (argc >= 2 &&
            (strcmp(argv[1], "--help") == 0 || strcmp(argv[1], "-h") == 0))
               ? 0
               : 1;
  }
  if (strcmp(argv[1], "--make-tar") == 0 && (argc == 4 || argc == 5)) {
    int no_eof = (argc == 5 && strcmp(argv[4], "--no-eof") == 0) ? 1 : 0;
    return cmd_make_tar(argv[2], argv[3], no_eof);
  }
  if (strcmp(argv[1], "--sha256") == 0 && argc == 3) {
    size_t l = 0U;
    uint8_t *b = slurp_file(argv[2], &l);
    char hex[65];
    if (b == NULL) {
      return 1;
    }
    sha256_buf_hex(b, l, hex);
    free(b);
    printf("%s\n", hex);
    return 0;
  }
  if (strcmp(argv[1], "--sha1") == 0 && argc == 3) {
    size_t l = 0U;
    uint8_t *b = slurp_file(argv[2], &l);
    char hex[41];
    if (b == NULL) {
      return 1;
    }
    sha1_buf_hex(b, l, hex);
    free(b);
    printf("%s\n", hex);
    return 0;
  }
  if (strcmp(argv[1], "--concat") == 0 && argc >= 5) {
    return cmd_concat(argv[2], argc - 3, argv + 3);
  }
  if (strcmp(argv[1], "--inspect") == 0 && argc == 3) {
    return process_apk(argv[2], NULL, 0, 1);
  }
  if (strcmp(argv[1], "--extract") == 0 && (argc == 4 || argc == 5)) {
    int keep_meta = (argc == 5 && strcmp(argv[4], "--keep-meta") == 0) ? 1 : 0;
    return process_apk(argv[2], argv[3], keep_meta, 0);
  }
  fprintf(stderr, "[ERROR] Invalid arguments to ls-apk-pack (try --help)\n");
  return 1;
}
