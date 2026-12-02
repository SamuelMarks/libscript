/**
 * ## Overview
 * Zero-dependency ISO C11 Debian binary package (.deb v2.0) ar container assembler,
 * inspector, and member extractor operating identically across Linux, macOS, Windows,
 * FreeBSD, and illumos without requiring binutils `ar` or `dpkg-deb`.
 *
 * ## Usage
 * deb_packer --pack <out.deb> <debian-binary> <control.tar.gz> <data.tar.gz>
 * deb_packer --extract <in.deb> <out_dir>
 * deb_packer --inspect <in.deb>
 */

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if defined(_WIN32)
#include <direct.h>
#define MKDIR_ONE(p) _mkdir(p)
#else
#include <sys/stat.h>
#define MKDIR_ONE(p) mkdir((p), 0755)
#endif

#define AR_MAGIC "!<arch>\n"
#define AR_MAGIC_LEN 8U
#define AR_HDR_LEN 60U
#define DET_MTIME 1700000000UL

/**
 * @brief Reads an entire binary file into a newly allocated buffer.
 */
static uint8_t *slurp_file(const char *path, size_t *out_len) {
    FILE *fp = fopen(path, "rb");
    long sz;
    uint8_t *buf;
    if (fp == NULL) {
        *out_len = 0U;
        return NULL;
    }
    if (fseek(fp, 0, SEEK_END) != 0) {
        fclose(fp);
        *out_len = 0U;
        return NULL;
    }
    sz = ftell(fp);
    if (sz < 0 || fseek(fp, 0, SEEK_SET) != 0) {
        fclose(fp);
        *out_len = 0U;
        return NULL;
    }
    buf = (uint8_t *)calloc(1U, (sz == 0) ? 1U : (size_t)sz);
    if (buf == NULL) {
        fclose(fp);
        *out_len = 0U;
        return NULL;
    }
    if (sz > 0) {
        *out_len = fread(buf, 1U, (size_t)sz, fp);
    } else {
        *out_len = 0U;
    }
    fclose(fp);
    return buf;
}

/**
 * @brief Returns the filename component of a POSIX or Windows path.
 */
static const char *base_name(const char *p) {
    const char *s1 = strrchr(p, '/');
    const char *s2 = strrchr(p, '\\');
    const char *s = (s1 != NULL && s2 != NULL) ? ((s1 > s2) ? s1 : s2) : ((s1 != NULL) ? s1 : s2);
    return (s != NULL) ? (s + 1) : p;
}

/**
 * @brief Appends a single Debian-compliant 60-byte ar member header and payload to fp.
 */
static int write_ar_member(FILE *fp, const char *member_name, const uint8_t *data, size_t len) {
    char hdr[64];
    int n;
    if (strlen(member_name) > 16U) {
        fprintf(stderr, "[ERROR] ar member name exceeds 16 bytes: %s\n", member_name);
        return -1;
    }
    memset(hdr, ' ', sizeof(hdr));
    n = snprintf(hdr, sizeof(hdr), "%-16s%-12lu%-6u%-6u%-8o%-10lu\x60\n",
                 member_name, (unsigned long)DET_MTIME, 0U, 0U, 0100644U, (unsigned long)len);
    if (n != (int)AR_HDR_LEN) {
        fprintf(stderr, "[ERROR] Invalid ar header length (%d) for %s\n", n, member_name);
        return -1;
    }
    if (fwrite(hdr, 1U, AR_HDR_LEN, fp) != AR_HDR_LEN) {
        return -1;
    }
    if (len > 0U && fwrite(data, 1U, len, fp) != len) {
        return -1;
    }
    if ((len & 1U) != 0U) {
        char pad = '\n';
        if (fwrite(&pad, 1U, 1U, fp) != 1U) {
            return -1;
        }
    }
    return 0;
}

/**
 * @brief Packs debian-binary, control.tar.*, and data.tar.* into a strict Debian 2.0 .deb archive.
 */
static int cmd_pack(const char *out_deb, const char *deb_bin_path,
                    const char *ctrl_path, const char *data_path) {
    size_t deb_len = 0U, ctrl_len = 0U, data_len = 0U;
    uint8_t *deb_buf = slurp_file(deb_bin_path, &deb_len);
    uint8_t *ctrl_buf = slurp_file(ctrl_path, &ctrl_len);
    uint8_t *data_buf = slurp_file(data_path, &data_len);
    FILE *out = NULL;
    int rc = 0;

    if (deb_buf == NULL || ctrl_buf == NULL || data_buf == NULL) {
        fprintf(stderr, "[ERROR] Failed reading input members for %s\n", out_deb);
        free(deb_buf);
        free(ctrl_buf);
        free(data_buf);
        return 1;
    }
    out = fopen(out_deb, "wb");
    if (out == NULL) {
        fprintf(stderr, "[ERROR] Cannot open output .deb: %s\n", out_deb);
        free(deb_buf);
        free(ctrl_buf);
        free(data_buf);
        return 1;
    }
    if (fwrite(AR_MAGIC, 1U, AR_MAGIC_LEN, out) != AR_MAGIC_LEN ||
        write_ar_member(out, "debian-binary", deb_buf, deb_len) != 0 ||
        write_ar_member(out, base_name(ctrl_path), ctrl_buf, ctrl_len) != 0 ||
        write_ar_member(out, base_name(data_path), data_buf, data_len) != 0) {
        fprintf(stderr, "[ERROR] Failed writing ar members to %s\n", out_deb);
        rc = 1;
    }
    fclose(out);
    free(deb_buf);
    free(ctrl_buf);
    free(data_buf);
    return rc;
}

/**
 * @brief Inspects or extracts a Debian .deb ar archive.
 */
static int parse_deb(const char *in_deb, const char *out_dir, int do_extract) {
    size_t total_len = 0U;
    uint8_t *buf = slurp_file(in_deb, &total_len);
    size_t off = AR_MAGIC_LEN;
    int saw_deb_bin = 0, saw_ctrl = 0, saw_data = 0;
    char ctrl_name[32] = "";
    char data_name[32] = "";

    if (buf == NULL || total_len < AR_MAGIC_LEN + AR_HDR_LEN) {
        fprintf(stderr, "[ERROR] Cannot read or truncated .deb archive: %s\n", in_deb);
        free(buf);
        return 1;
    }
    if (memcmp(buf, AR_MAGIC, AR_MAGIC_LEN) != 0) {
        fprintf(stderr, "[ERROR] Invalid .deb ar magic header in %s\n", in_deb);
        free(buf);
        return 1;
    }
    if (do_extract && out_dir != NULL) {
        (void)MKDIR_ONE(out_dir);
    }

    while (off + AR_HDR_LEN <= total_len) {
        const uint8_t *hdr = buf + off;
        char name[17];
        char sz_str[11];
        unsigned long msize = 0UL;
        size_t i;

        if (hdr[58] != 0x60U || hdr[59] != 0x0aU) {
            fprintf(stderr, "[ERROR] Corrupt ar header terminator at offset %lu\n", (unsigned long)off);
            free(buf);
            return 1;
        }
        memcpy(name, hdr, 16U);
        name[16] = '\0';
        for (i = 16U; i > 0U; --i) {
            if (name[i - 1U] == ' ' || name[i - 1U] == '/') {
                name[i - 1U] = '\0';
            } else {
                break;
            }
        }
        memcpy(sz_str, hdr + 48U, 10U);
        sz_str[10] = '\0';
        msize = strtoul(sz_str, NULL, 10);
        off += AR_HDR_LEN;
        if (off + msize > total_len) {
            fprintf(stderr, "[ERROR] Truncated ar member %s in %s\n", name, in_deb);
            free(buf);
            return 1;
        }
        if (strcmp(name, "debian-binary") == 0) {
            saw_deb_bin = 1;
        } else if (strncmp(name, "control.tar", 11U) == 0) {
            saw_ctrl = 1;
            snprintf(ctrl_name, sizeof(ctrl_name), "%s", name);
        } else if (strncmp(name, "data.tar", 8U) == 0) {
            saw_data = 1;
            snprintf(data_name, sizeof(data_name), "%s", name);
        }

        if (do_extract && out_dir != NULL && name[0] != '\0' && strchr(name, '/') == NULL && strchr(name, '\\') == NULL) {
            char dst[1024];
            FILE *fp;
            snprintf(dst, sizeof(dst), "%s/%s", out_dir, name);
            fp = fopen(dst, "wb");
            if (fp == NULL) {
                fprintf(stderr, "[ERROR] Cannot write extracted member: %s\n", dst);
                free(buf);
                return 1;
            }
            if (msize > 0UL && fwrite(buf + off, 1U, (size_t)msize, fp) != (size_t)msize) {
                fclose(fp);
                free(buf);
                return 1;
            }
            fclose(fp);
        }

        off += (size_t)msize;
        if ((msize & 1UL) != 0UL && off < total_len) {
            off += 1U;
        }
    }

    free(buf);
    if (!saw_deb_bin || !saw_ctrl || !saw_data) {
        fprintf(stderr, "[ERROR] Incomplete .deb archive %s (debian-binary=%d control=%d data=%d)\n",
                in_deb, saw_deb_bin, saw_ctrl, saw_data);
        return 1;
    }
    if (!do_extract) {
        printf("FORMAT=deb\nDEBIAN_BINARY=2.0\nCONTROL_MEMBER=%s\nDATA_MEMBER=%s\nSIZE=%lu\n",
               ctrl_name, data_name, (unsigned long)total_len);
    }
    return 0;
}

/**
 * @brief CLI entrypoint for deb_packer.
 */
int main(int argc, char **argv) {
    if (argc < 2 || strcmp(argv[1], "--help") == 0 || strcmp(argv[1], "-h") == 0) {
        printf("Usage:\n"
               "  %s --pack <out.deb> <debian-binary> <control.tar.*> <data.tar.*>\n"
               "  %s --extract <in.deb> <out_dir>\n"
               "  %s --inspect <in.deb>\n",
               argv[0], argv[0], argv[0]);
        return (argc >= 2 && (strcmp(argv[1], "--help") == 0 || strcmp(argv[1], "-h") == 0)) ? 0 : 1;
    }
    if (strcmp(argv[1], "--pack") == 0 && argc == 6) {
        return cmd_pack(argv[2], argv[3], argv[4], argv[5]);
    }
    if (strcmp(argv[1], "--extract") == 0 && argc == 4) {
        return parse_deb(argv[2], argv[3], 1);
    }
    if (strcmp(argv[1], "--inspect") == 0 && argc == 3) {
        return parse_deb(argv[2], NULL, 0);
    }
    fprintf(stderr, "[ERROR] Invalid arguments to deb_packer (try --help)\n");
    return 1;
}
