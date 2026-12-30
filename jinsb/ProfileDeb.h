// Strict, uncompressed profile subset. Never unpack files onto disk.
#pragma once
#include <stddef.h>
typedef const unsigned char *ProfileBytes;

static int profile_field(ProfileBytes p, size_t n, const char *s, int pad) {
    for (size_t i = 0; i < n; i++) if (p[i] != (*s ? *s++ : pad)) return 0;
    return !*s;
}

static size_t profile_size(ProfileBytes p, size_t n, unsigned base, int pad) {
    size_t v = 0, i = 0;
    for (; i < n && p[i] != pad; i++) {
        unsigned d = p[i] - '0';
        if (d >= base) return 0;
        v = v * base + d;
        if (v > 65536) return 0;
    }
    for (; i < n; i++) if (p[i] != pad) return 0;
    return v;
}

static size_t profile_tar(ProfileBytes p, size_t n, const char *path) {
    if (n < 2048 || !profile_field(p, 100, path, 0) || p[156] != '0' ||
        !profile_field(p+257, 6, "ustar", 0) || !profile_field(p+345, 155, "", 0)) return 0;
    unsigned sum = 0;
    for (int i = 0; i < 512; i++) sum += i >= 148 && i < 156 ? 32 : p[i];
    if (sum != profile_size(p+148, 6, 8, 0) || p[154] || p[155] != ' ') return 0;
    size_t len = profile_size(p+124, 12, 8, 0);
    if (!len || len > 8192 || n != 1536 + ((len+511)/512)*512) return 0;
    return profile_field(p+512+len, n-512-len, "", 0) ? len : 0;
}

static size_t profile_json(ProfileBytes p, size_t n, ProfileBytes *json) {
    if (n < 8 || n > 65536 || !profile_field(p, 8, "!<arch>\n", 0)) return 0;
    p += 8; n -= 8;
    const char *names[] = {"debian-binary", "control.tar", "data.tar"};
    for (int i = 0; i < 3; i++) {
        if (n < 60 || !profile_field(p, 16, names[i], ' ') || p[58] != '`' || p[59] != '\n') return 0;
        size_t size = profile_size(p+48, 10, 10, ' ');
        p += 60; n -= 60;
        if (!size || size > n) return 0;
        if (i == 0 && (size != 4 || !profile_field(p, 4, "2.0\n", 0))) return 0;
        if (i == 1 && !profile_tar(p, size, "./control")) return 0;
        if (i == 2) {
            size_t len = profile_tar(p, size, "./usr/share/jinsb/profile.json");
            if (!len || size != n) return 0;
            *json = p+512;
            return len;
        }
        p += size; n -= size;
    }
    return 0;
}
