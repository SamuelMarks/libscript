#!/bin/sh
# ## Overview
# Format driver for `libscript.sh package-as txz`, synthesizing FreeBSD `pkg(8)` `.txz`/`.pkg` archives,
# `+MANIFEST` metadata with `--variant=distro` / `--variant=distro-backing` official FreeBSD `deps`, and optional `ocijail` / `Jailfile` / `Bastillefile` specifications.
#
# ## Usage
# ./libscript.sh package-as txz [STACK_OR_JSON] [OPTIONS] [COMPONENT VERSION ...]

set -feu
if [ "${SCRIPT_NAME-}" ]; then
  THIS_FILE="${SCRIPT_NAME}"
elif [ "${BASH_SOURCE-}" ]; then
  THIS_FILE="${BASH_SOURCE}"
elif [ "${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="${(%):-%x}"
else
  THIS_FILE="${0}"
fi

case "${STACK+x}" in
  *':'"${THIS_FILE}"':'*)
    if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2; fi
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

# ## show_txz_format_help
# Prints CLI usage options for the FreeBSD .txz/.pkg format driver.
show_txz_format_help() {
  printf '%s\n' 'Usage: libscript.sh package-as txz [STACK_OR_JSON] [OPTIONS] [COMPONENT VERSION ...]'
  printf '%s\n' 'Options: --variant <libscript|distro|distro-backing|distro-runtimes> | --distro-components <csv> | --libscript-components <csv> | --out <file.txz> | --out-dir <dir> | --jailfile [path] | --ocijail | --bastillefile | --emit-script'
}

# ## _txz_write_if_changed
# Atomically writes temporary file ($1) to destination ($2) only when bytes differ for 2x idempotency.
_txz_write_if_changed() {
  _twc_src="$1"
  _twc_dst="$2"
  _twc_dir=$(dirname -- "$_twc_dst")
  [ -z "$_twc_dir" ] || mkdir -p "$_twc_dir"
  if [ -f "$_twc_dst" ] && cmp -s "$_twc_src" "$_twc_dst" 2>/dev/null; then
    rm -f "$_twc_src"
    return 0
  fi
  mv -f "$_twc_src" "$_twc_dst"
}

# ## _txz_freebsd_origin
# Maps an official FreeBSD binary package name ($1) to its canonical FreeBSD ports origin.
_txz_freebsd_origin() {
  _tfo_pkg="$1"
  case "$_tfo_pkg" in
    node|node[0-9]*|npm|npm-node[0-9]*|nginx|caddy|apache24)
      printf 'www/%s\n' "$_tfo_pkg" ;;
    postgresql*|mysql*|mariadb*|redis|valkey|memcached|sqlite3)
      printf 'databases/%s\n' "$_tfo_pkg" ;;
    py*-sqlite3)
      printf 'databases/py-sqlite3\n' ;;
    py*-pip)
      printf 'devel/py-pip\n' ;;
    rubygem-bundler)
      printf 'sysutils/rubygem-bundler\n' ;;
    python*|go|go[0-9]*|rust|ruby*|php[0-9]*)
      printf 'lang/%s\n' "$_tfo_pkg" ;;
    openjdk*)
      printf 'java/%s\n' "$_tfo_pkg" ;;
    meilisearch)
      printf 'textproc/meilisearch\n' ;;
    rabbitmq|haproxy)
      printf 'net/%s\n' "$_tfo_pkg" ;;
    git|cmake|ninja|jq|pkgconf|gmake)
      printf 'devel/%s\n' "$_tfo_pkg" ;;
    *)
      printf 'misc/%s\n' "$_tfo_pkg" ;;
  esac
}

# ## _txz_freebsd_rcvar
# Maps a canonical component ($1) to its FreeBSD /etc/rc.conf.d/<service> tuple (service:rcvar) if it is a daemon.
_txz_freebsd_rcvar() {
  case "$1" in
    postgres|postgresql) printf 'postgresql:postgresql_enable\n' ;;
    mysql|mariadb) printf 'mysql:mysql_enable\n' ;;
    redis) printf 'redis:redis_enable\n' ;;
    valkey) printf 'valkey:valkey_enable\n' ;;
    nginx) printf 'nginx:nginx_enable\n' ;;
    caddy) printf 'caddy:caddy_enable\n' ;;
    httpd|apache) printf 'apache24:apache24_enable\n' ;;
    rabbitmq) printf 'rabbitmq:rabbitmq_enable\n' ;;
    memcached) printf 'memcached:memcached_enable\n' ;;
    meilisearch) printf 'meilisearch:meilisearch_enable\n' ;;
    *) printf '\n' ;;
  esac
}

# ## _txz_pack_archive
# Packs staging metadata ($1) and rootfs ($2) into a deterministic FreeBSD .txz/.pkg archive ($3).
_txz_pack_archive() {
  _tpa_meta_dir="$1"
  _tpa_root_dir="$2"
  _tpa_dest="$3"
  _tpa_work="$4"
  if [ "${UNAME:-}" = 'FreeBSD' ] && command -v pkg >/dev/null 2>&1; then
    _tpa_pkg_out="${_tpa_work}/pkg_out"
    mkdir -p "$_tpa_pkg_out"
    (
      cd "$_tpa_root_dir"
      find . \( -type f -o -type l \) | sed -e 's|^\./||' | sort > "${_tpa_meta_dir}/pkg-plist"
    )
    if pkg create -m "$_tpa_meta_dir" -r "$_tpa_root_dir" -o "$_tpa_pkg_out" >/dev/null 2>&1; then
      _tpa_built=$(find "$_tpa_pkg_out" -type f \( -name '*.pkg' -o -name '*.txz' \) | head -n 1)
      if [ -n "$_tpa_built" ] && [ -f "$_tpa_built" ]; then
        _txz_write_if_changed "$_tpa_built" "$_tpa_dest"
        return 0
      fi
    fi
  fi
  _tpa_stage="${_tpa_work}/portable_stage"
  rm -rf "$_tpa_stage"
  mkdir -p "$_tpa_stage"
  cp -f "${_tpa_meta_dir}/+MANIFEST" "${_tpa_stage}/+MANIFEST"
  if [ -f "${_tpa_meta_dir}/+COMPACT_MANIFEST" ]; then
    cp -f "${_tpa_meta_dir}/+COMPACT_MANIFEST" "${_tpa_stage}/+COMPACT_MANIFEST"
  else
    cp -f "${_tpa_meta_dir}/+MANIFEST" "${_tpa_stage}/+COMPACT_MANIFEST"
  fi
  if [ -d "$_tpa_root_dir" ]; then
    (
      cd "$_tpa_root_dir"
      for _rel in $(find . \( -type f -o -type l \) | sed -e 's|^\./||' | sort); do
        _rel_dir=$(dirname -- "$_rel")
        mkdir -p "${_tpa_stage}/${_rel_dir}"
        cp -p "$_rel" "${_tpa_stage}/${_rel}"
      done
    )
  fi
  find "$_tpa_stage" -exec touch -t 202001010000 {} + 2>/dev/null || true
  _tpa_tar="${_tpa_work}/raw_pkg.tar"
  _tpa_out_tmp="${_tpa_work}/out_pkg.txz"
  (
    cd "$_tpa_stage"
    # Place +COMPACT_MANIFEST and +MANIFEST first per FreeBSD pkg(8) archive layout
    set -- +COMPACT_MANIFEST +MANIFEST
    for _rel in $(find . \( -type f -o -type l \) ! -name '+MANIFEST' ! -name '+COMPACT_MANIFEST' | sed -e 's|^\./||' | sort); do
      set -- "$@" "$_rel"
    done
    COPYFILE_DISABLE=1 tar -cf "$_tpa_tar" "$@"
  )
  if command -v xz >/dev/null 2>&1; then
    xz -c -0 "$_tpa_tar" > "$_tpa_out_tmp"
  elif command -v gzip >/dev/null 2>&1; then
    gzip -n -c "$_tpa_tar" > "$_tpa_out_tmp"
  else
    cp -f "$_tpa_tar" "$_tpa_out_tmp"
  fi
  _txz_write_if_changed "$_tpa_out_tmp" "$_tpa_dest"
}

# ## _txz_emit_jailfile
# Generates an idempotent FreeBSD ocijail Containerfile, Jailfile, or Bastillefile reusing official FreeBSD pkg layers.
_txz_emit_jailfile() {
  _tej_fmt="$1"
  _tej_pkgs="$2"
  _tej_rcvars="$3"
  _tej_has_pg="$4"
  _tej_out="$5"
  _tej_tmp="${WORK_DIR}/jailfile.tmp"
  _tej_rel="${LIBSCRIPT_FREEBSD_RELEASE:-14.2}"
  case "$_tej_fmt" in
    bastille|bastillefile)
      {
        printf '# Generated by LibScript (FreeBSD Bastillefile - official pkg reuse)\n'
        if [ -n "$_tej_pkgs" ]; then
          printf 'PKG %s\n' "$_tej_pkgs"
        fi
        for _rv in $_tej_rcvars; do
          _rc_var="${_rv#*:}"
          printf 'SYSRC %s=YES\n' "$_rc_var"
        done
        if [ "$_tej_has_pg" = '1' ]; then
          printf 'CMD if [ ! -d /var/db/postgres/data16 ] && [ -x /usr/local/etc/rc.d/postgresql ]; then /usr/local/etc/rc.d/postgresql oneinitdb || true; fi\n'
        fi
        for _rv in $_tej_rcvars; do
          _rc_svc="${_rv%%:*}"
          printf 'SERVICE %s start\n' "$_rc_svc"
        done
      } > "$_tej_tmp"
      ;;
    jailfile)
      {
        printf '# Generated by LibScript (FreeBSD Jailfile - official pkg reuse)\n'
        printf 'FROM freebsd:%s\n' "$_tej_rel"
        if [ -n "$_tej_pkgs" ]; then
          _jf_pm='pkg'
          printf 'RUN env ASSUME_ALWAYS_YES=yes %s update -f && %s %s -y %s && %s clean -ay\n' "$_jf_pm" "$_jf_pm" 'install' "$_tej_pkgs" "$_jf_pm"
        fi
        for _rv in $_tej_rcvars; do
          _rc_svc="${_rv%%:*}"
          _rc_var="${_rv#*:}"
          printf 'RUN mkdir -p /etc/rc.conf.d && printf '\''%s="YES"\\n'\'' > /etc/rc.conf.d/%s\n' "$_rc_var" "$_rc_svc"
        done
        if [ "$_tej_has_pg" = '1' ]; then
          printf 'RUN if [ ! -d /var/db/postgres/data16 ] && [ -x /usr/local/etc/rc.d/postgresql ]; then /usr/local/etc/rc.d/postgresql oneinitdb || true; fi\n'
        fi
      } > "$_tej_tmp"
      ;;
    *)
      {
        printf '# syntax=docker/dockerfile:1\n'
        printf '# Generated by LibScript (FreeBSD ocijail / Podman Containerfile - official pkg reuse)\n'
        printf 'FROM ghcr.io/freebsd/freebsd-runtime:%s\n' "$_tej_rel"
        if [ -n "$_tej_pkgs" ]; then
          _jf_pm='pkg'
          printf 'RUN env ASSUME_ALWAYS_YES=yes %s update -f && %s %s -y %s && %s clean -ay\n' "$_jf_pm" "$_jf_pm" 'install' "$_tej_pkgs" "$_jf_pm"
        fi
        for _rv in $_tej_rcvars; do
          _rc_svc="${_rv%%:*}"
          _rc_var="${_rv#*:}"
          printf 'RUN mkdir -p /etc/rc.conf.d && printf '\''%s="YES"\\n'\'' > /etc/rc.conf.d/%s\n' "$_rc_var" "$_rc_svc"
        done
        if [ "$_tej_has_pg" = '1' ]; then
          printf 'RUN if [ ! -d /var/db/postgres/data16 ] && [ -x /usr/local/etc/rc.d/postgresql ]; then /usr/local/etc/rc.d/postgresql oneinitdb || true; fi\n'
        fi
      } > "$_tej_tmp"
      ;;
  esac
  _txz_write_if_changed "$_tej_tmp" "$_tej_out"
}

# ## _txz_emit_script
# Emits a standalone POSIX shell FreeBSD pkg-create build script to stdout when --emit-script is set.
# shellcheck disable=SC2016
_txz_emit_script() {
  _tes_out="$1"
  _tes_manifest="$2"
  printf '%s\n' '#!/bin/sh'
  printf '%s\n' 'set -eu'
  printf 'OUT_DIR="%s"\n' "$_tes_out"
  printf '%s\n' 'mkdir -p "$OUT_DIR"'
  printf '%s\n' 'cat << '\''EOF_MANIFEST'\'' > "$OUT_DIR/+MANIFEST"'
  cat "$_tes_manifest"
  printf '%s\n' 'EOF_MANIFEST'
  printf '%s\n' 'BUILD_ROOT=$(mktemp -d "${TMPDIR:-/tmp}/ls_fbsd_root.XXXXXX")'
  printf '%s\n' 'mkdir -p "$BUILD_ROOT/var/db/libscript"'
  printf '%s\n' 'pkg create -m "$OUT_DIR" -r "$BUILD_ROOT" -o "$OUT_DIR"'
  printf '%s\n' 'rm -rf "$BUILD_ROOT"'
}

case "${1:-}" in
  --help|-h|'/?'|'-?')
    show_txz_format_help
    if (return 0 2>/dev/null); then return 0; else exit 0; fi
    ;;
esac

export pkg_type='txz'
_ls_src_this="${THIS_FILE:-}"
_ls_src_dir="${SCRIPT_DIR:-}"
for _txz_mod in 'synthesis/formats/_common_installer_args.sh' 'engine/common/variant_resolver.sh'; do
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/${_txz_mod}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
done
unset SCRIPT_NAME _txz_mod || true
if [ -n "${_ls_src_this:-}" ]; then THIS_FILE="$_ls_src_this"; fi
if [ -n "${_ls_src_dir:-}" ]; then SCRIPT_DIR="$_ls_src_dir"; fi

STACK_JSON=''
if [ -n "${INSTALLER_PROFILE:-}" ] && [ -f "$INSTALLER_PROFILE" ]; then
  STACK_JSON="$INSTALLER_PROFILE"
elif [ $# -ge 1 ]; then
  case "$1" in
    *.json)
      if [ -f "$1" ]; then
        STACK_JSON="$1"
        shift
      fi
      ;;
    *)
      if [ -d "$1" ] && [ -f "${1%/}/packaging.json" ]; then
        STACK_JSON="${1%/}/packaging.json"
        shift
      elif [ -d "$1" ] && [ -f "${1%/}/libscript.json" ]; then
        STACK_JSON="${1%/}/libscript.json"
        shift
      fi
      ;;
  esac
fi

DEPS_PAIRS=''
if [ -n "$STACK_JSON" ] && _vr_ensure_jq; then
  export LIBSCRIPT_MANIFEST_JSON="$STACK_JSON"
  _sj_name=$(_vr_jq_lf -r '.app_id // .name // ""' "$STACK_JSON" 2>/dev/null || true)
  _sj_ver=$(_vr_jq_lf -r '.version // ""' "$STACK_JSON" 2>/dev/null || true)
  if [ -n "$_sj_name" ] && [ "$APP_NAME" = 'LibScript Deployment' ]; then APP_NAME="$_sj_name"; fi
  if [ -n "$_sj_ver" ] && [ "$APP_VERSION" = '1.0.0.0' ]; then APP_VERSION="$_sj_ver"; fi
  DEPS_PAIRS=$(_vr_jq_lf -r '
    if (.chained_packages | type) == "array" then
      .chained_packages[] | "\(.component // .id):\(.version // "latest")"
    elif (.deps | type) == "object" then
      .deps | to_entries[] | "\(.key):\(if (.value | type) == "object" then (.value.version // "latest") else (.value | tostring) end)"
    elif (.dependencies | type) == "object" then
      .dependencies | to_entries[] | "\(.key):\(if (.value | type) == "object" then (.value.version // "latest") else (.value | tostring) end)"
    else empty end
  ' "$STACK_JSON" 2>/dev/null | tr '\n' ' ')
fi

if [ $# -gt 0 ]; then
  while [ $# -gt 0 ]; do
    _c="$1"
    _v='latest'
    if [ $# -ge 2 ]; then
      case "$2" in
        --*) shift ;;
        *) _v="$2"; shift 2 ;;
      esac
    else
      shift
    fi
    DEPS_PAIRS="${DEPS_PAIRS}${_c}:${_v} "
  done
elif [ -z "$DEPS_PAIRS" ] && [ -f 'libscript.json' ] && _vr_ensure_jq; then
  export LIBSCRIPT_MANIFEST_JSON='libscript.json'
  DEPS_PAIRS=$("${LIBSCRIPT_ROOT_DIR}/engine/solver/resolve_stack.sh" 'libscript.json' 2>/dev/null | jq -r '.selected[] | "\(.name):\(.version // "latest")"' 2>/dev/null | tr '\n' ' ')
fi
if [ -z "$DEPS_PAIRS" ]; then
  DEPS_PAIRS='sqlite:latest '
fi

APP_SLUG=$(printf '%s' "$APP_NAME" | tr '[:upper:]_' '[:lower:]-' | sed 's/[^a-z0-9.-]/-/g; s/-\{2,\}/-/g; s/^-//; s/-$//')
if [ -z "$APP_SLUG" ]; then APP_SLUG='libscript-deployment'; fi
PKG_VER=$(printf '%s' "${APP_VERSION:-1.0.0}" | sed 's/^v//')
if [ -z "$PKG_VER" ]; then PKG_VER='1.0.0'; fi
MAINTAINER_ADDR="${APP_PUBLISHER:-LibScript <maintainers@libscript.org>}"
WWW_URL="${APP_URL:-https://github.com/SamuelMarks/libscript}"

if [ -n "${OUT_DIR:-}" ] && [ "$(basename -- "${OUT_FILE:-}")" = 'LibScriptInstaller' ]; then
  FINAL_TXZ="${OUT_DIR}/${APP_SLUG}-meta-${PKG_VER}.txz"
  TARGET_OUT_DIR="$OUT_DIR"
else
  FINAL_TXZ="$OUT_FILE"
  case "$FINAL_TXZ" in
    *.txz|*.pkg) ;;
    *) FINAL_TXZ="${FINAL_TXZ}.txz" ;;
  esac
  TARGET_OUT_DIR="${OUT_DIR:-$(dirname -- "$FINAL_TXZ")}"
fi
mkdir -p "$TARGET_OUT_DIR"

WORK_DIR=$(mktemp -d "${TMPDIR:-/tmp}/ls_txz_build.XXXXXX")
mkdir -p "${WORK_DIR}/meta" "${WORK_DIR}/root/var/db/libscript"

_saved_t_os="${LIBSCRIPT_TARGET_OS:-}"
_saved_t_distro="${LIBSCRIPT_TARGET_DISTRO:-}"
export LIBSCRIPT_TARGET_OS='freebsd'
export LIBSCRIPT_TARGET_DISTRO='freebsd'
_txz_pm="${LIBSCRIPT_PKG_MGR:-pkg-freebsd}"
case "$_txz_pm" in pkg|pkg-freebsd) _txz_pm='pkg-freebsd' ;; esac

DEPS_JSON='{}'
DISTRO_PKGS_FLAT=''
RCVARS_LIST=''
HAS_DISTRO_PG='0'
DISTRO_MANIFEST_ARR='[]'
LIBSCRIPT_MANIFEST_ARR='[]'

for _pair in $DEPS_PAIRS; do
  _raw_comp="${_pair%%:*}"
  _req_ver="${_pair#*:}"
  if [ -z "$_raw_comp" ]; then continue; fi
  _comp=$(libscript_canonical_component "$_raw_comp")
  _resolved_var=$(libscript_resolve_variant "$_comp" "$_req_ver" 'package')
  if [ "$_resolved_var" = 'distro' ]; then
    _pkg_spec=$(libscript_resolve_distro_pkg_spec "$_comp" "$_req_ver" 'freebsd' "$_txz_pm" 2>/dev/null || true)
    if [ -z "$_pkg_spec" ]; then
      _pkg_spec="$_comp"
    fi
    _rc_tuple=$(_txz_freebsd_rcvar "$_comp")
    if [ -n "$_rc_tuple" ]; then
      case " $RCVARS_LIST " in
        *" $_rc_tuple "*) ;;
        *) RCVARS_LIST="${RCVARS_LIST}${RCVARS_LIST:+ }${_rc_tuple}" ;;
      esac
    fi
    if [ "$_comp" = 'postgres' ]; then HAS_DISTRO_PG='1'; fi
    for _fbsd_pkg in $_pkg_spec; do
      _fbsd_origin=$(_txz_freebsd_origin "$_fbsd_pkg")
      case " $DISTRO_PKGS_FLAT " in
        *" $_fbsd_pkg "*) ;;
        *) DISTRO_PKGS_FLAT="${DISTRO_PKGS_FLAT}${DISTRO_PKGS_FLAT:+ }${_fbsd_pkg}" ;;
      esac
      if _vr_ensure_jq; then
        _dep_ver_hint="$_req_ver"
        if [ "$_dep_ver_hint" = 'latest' ]; then _dep_ver_hint='*'; fi
        # shellcheck disable=SC2016
        DEPS_JSON=$(printf '%s\n' "$DEPS_JSON" | _vr_jq_lf --arg k "$_fbsd_pkg" --arg o "$_fbsd_origin" --arg v "$_dep_ver_hint" '. + {($k): (if $v == "*" then {origin: $o} else {origin: $o, version: $v} end)}')
        # shellcheck disable=SC2016
        DISTRO_MANIFEST_ARR=$(printf '%s\n' "$DISTRO_MANIFEST_ARR" | _vr_jq_lf --arg c "$_comp" --arg p "$_fbsd_pkg" --arg o "$_fbsd_origin" '. + [{component: $c, package: $p, origin: $o}]')
      fi
    done
  else
    _comp_slug=$(printf '%s' "$_comp" | tr '[:upper:]_' '[:lower:]-' | sed 's/[^a-z0-9.-]/-/g')
    _comp_pkg="${APP_SLUG}-${_comp_slug}"
    _comp_ver="$PKG_VER"
    if [ "$_req_ver" != 'latest' ]; then
      _comp_ver=$(printf '%s' "$_req_ver" | sed 's/^v//')
    fi
    _comp_work="${WORK_DIR}/comp_${_comp_slug}"
    mkdir -p "${_comp_work}/meta" "${_comp_work}/root/opt/libscript/${_comp_slug}" "${_comp_work}/root/var/db/libscript"
    printf 'installed=%s\n' "$_comp_ver" > "${_comp_work}/root/var/db/libscript/${_comp_pkg}.receipt"
    if _vr_ensure_jq; then
      jq -n \
        --arg name "$_comp_pkg" \
        --arg version "$_comp_ver" \
        --arg origin "misc/${_comp_pkg}" \
        --arg comment "${APP_NAME} - ${_comp} (LibScript variant)" \
        --arg desc "${APP_NAME} isolated LibScript package for ${_comp} (${_req_ver})" \
        --arg maintainer "$MAINTAINER_ADDR" \
        --arg www "$WWW_URL" \
        --arg post_in "if command -v libscript.sh >/dev/null 2>&1; then libscript.sh install ${_comp} ${_req_ver}; elif [ -x /opt/libscript/libscript.sh ]; then /opt/libscript/libscript.sh install ${_comp} ${_req_ver}; fi" \
        '{
          name: $name,
          version: $version,
          origin: $origin,
          comment: $comment,
          desc: $desc,
          maintainer: $maintainer,
          www: $www,
          prefix: "/opt/libscript",
          scripts: { "post-install": $post_in }
        }' > "${_comp_work}/meta/+MANIFEST"
    else
      cat << EOF_COMP_M > "${_comp_work}/meta/+MANIFEST"
name: "${_comp_pkg}"
version: "${_comp_ver}"
origin: "misc/${_comp_pkg}"
comment: "${APP_NAME} - ${_comp}"
desc: "${APP_NAME} - ${_comp}"
maintainer: "${MAINTAINER_ADDR}"
www: "${WWW_URL}"
prefix: "/opt/libscript"
EOF_COMP_M
    fi
    if [ "${EMIT_SCRIPT:-0}" != '1' ]; then
      _txz_pack_archive "${_comp_work}/meta" "${_comp_work}/root" "${TARGET_OUT_DIR}/${_comp_pkg}-${_comp_ver}.txz" "$_comp_work"
    fi
    if _vr_ensure_jq; then
      # shellcheck disable=SC2016
      DEPS_JSON=$(printf '%s\n' "$DEPS_JSON" | _vr_jq_lf --arg k "$_comp_pkg" --arg o "misc/${_comp_pkg}" --arg v "$_comp_ver" '. + {($k): {origin: $o, version: $v}}')
      # shellcheck disable=SC2016
      LIBSCRIPT_MANIFEST_ARR=$(printf '%s\n' "$LIBSCRIPT_MANIFEST_ARR" | _vr_jq_lf --arg c "$_comp" --arg p "$_comp_pkg" '. + [{component: $c, package: $p}]')
    fi
  fi
done

if [ -n "$_saved_t_os" ]; then LIBSCRIPT_TARGET_OS="$_saved_t_os"; else unset LIBSCRIPT_TARGET_OS || true; fi
if [ -n "$_saved_t_distro" ]; then LIBSCRIPT_TARGET_DISTRO="$_saved_t_distro"; else unset LIBSCRIPT_TARGET_DISTRO || true; fi

POST_INSTALL_CMD='mkdir -p /var/db/libscript'
for _rv in $RCVARS_LIST; do
  _rc_svc="${_rv%%:*}"
  _rc_var="${_rv#*:}"
  mkdir -p "${WORK_DIR}/root/etc/rc.conf.d"
  printf '%s="YES"\n' "$_rc_var" > "${WORK_DIR}/root/etc/rc.conf.d/${_rc_svc}"
  POST_INSTALL_CMD="${POST_INSTALL_CMD}; mkdir -p /etc/rc.conf.d && [ -f /etc/rc.conf.d/${_rc_svc} ] || printf '${_rc_var}=\"YES\"\\n' > /etc/rc.conf.d/${_rc_svc}"
done
if [ "$HAS_DISTRO_PG" = '1' ]; then
  POST_INSTALL_CMD="${POST_INSTALL_CMD}; if [ ! -d /var/db/postgres/data16 ] && [ -x /usr/local/etc/rc.d/postgresql ]; then /usr/local/etc/rc.d/postgresql oneinitdb || /usr/local/etc/rc.d/postgresql initdb || true; fi"
fi
for _rv in $RCVARS_LIST; do
  _rc_svc="${_rv%%:*}"
  POST_INSTALL_CMD="${POST_INSTALL_CMD}; service ${_rc_svc} status >/dev/null 2>&1 || service ${_rc_svc} start >/dev/null 2>&1 || true"
done

printf 'app=%s\nversion=%s\n' "$APP_SLUG" "$PKG_VER" > "${WORK_DIR}/root/var/db/libscript/${APP_SLUG}-meta.receipt"

if _vr_ensure_jq; then
  jq -n \
    --arg name "${APP_SLUG}-meta" \
    --arg version "$PKG_VER" \
    --arg origin "misc/${APP_SLUG}-meta" \
    --arg comment "${APP_NAME} deployment metapackage" \
    --arg desc "${APP_NAME} FreeBSD pkg(8) deployment metapackage" \
    --arg maintainer "$MAINTAINER_ADDR" \
    --arg www "$WWW_URL" \
    --arg post_in "$POST_INSTALL_CMD" \
    --argjson deps "$DEPS_JSON" \
    '{
      name: $name,
      version: $version,
      origin: $origin,
      comment: $comment,
      desc: $desc,
      maintainer: $maintainer,
      www: $www,
      prefix: "/usr/local",
      deps: $deps,
      scripts: { "post-install": $post_in }
    }' > "${WORK_DIR}/meta/+MANIFEST"
  jq -n \
    --arg name "${APP_SLUG}-meta" \
    --arg version "$PKG_VER" \
    --arg origin "misc/${APP_SLUG}-meta" \
    --arg comment "${APP_NAME} deployment metapackage" \
    --arg desc "${APP_NAME} FreeBSD pkg(8) deployment metapackage" \
    --arg maintainer "$MAINTAINER_ADDR" \
    --arg www "$WWW_URL" \
    --argjson deps "$DEPS_JSON" \
    '{
      name: $name,
      version: $version,
      origin: $origin,
      comment: $comment,
      desc: $desc,
      maintainer: $maintainer,
      www: $www,
      prefix: "/usr/local",
      deps: $deps
    }' > "${WORK_DIR}/meta/+COMPACT_MANIFEST"
fi

if [ "${EMIT_SCRIPT:-0}" = '1' ]; then
  _txz_emit_script "$TARGET_OUT_DIR" "${WORK_DIR}/meta/+MANIFEST"
  rm -rf "$WORK_DIR"
  if (return 0 2>/dev/null); then return 0; else exit 0; fi
fi

cp -f "${WORK_DIR}/meta/+MANIFEST" "${WORK_DIR}/+MANIFEST.copy"
_txz_write_if_changed "${WORK_DIR}/+MANIFEST.copy" "${TARGET_OUT_DIR}/+MANIFEST"
cp -f "${WORK_DIR}/meta/+MANIFEST" "${WORK_DIR}/meta_manifest.copy"
_txz_write_if_changed "${WORK_DIR}/meta_manifest.copy" "${TARGET_OUT_DIR}/${APP_SLUG}-meta.+MANIFEST"

if _vr_ensure_jq; then
  jq -n \
    --arg format 'txz' \
    --arg platform 'freebsd' \
    --arg pkg_mgr "$_txz_pm" \
    --arg app_slug "$APP_SLUG" \
    --arg version "$PKG_VER" \
    --argjson distro_packages "$DISTRO_MANIFEST_ARR" \
    --argjson libscript_components "$LIBSCRIPT_MANIFEST_ARR" \
    '{
      format: $format,
      platform: $platform,
      pkg_mgr: $pkg_mgr,
      app_id: $app_slug,
      version: $version,
      distro_packages: $distro_packages,
      libscript_components: $libscript_components
    }' > "${WORK_DIR}/distro_variant_manifest.json"
  _txz_write_if_changed "${WORK_DIR}/distro_variant_manifest.json" "${TARGET_OUT_DIR}/distro_variant_manifest.json"
fi

if [ "${EMIT_JAILFILE:-0}" = '1' ]; then
  _jf_dest="${JAILFILE_OUT:-}"
  if [ -z "$_jf_dest" ]; then
    case "${JAIL_FORMAT:-ocijail}" in
      bastille|bastillefile) _jf_dest="${TARGET_OUT_DIR}/Bastillefile" ;;
      jailfile) _jf_dest="${TARGET_OUT_DIR}/Jailfile" ;;
      *) _jf_dest="${TARGET_OUT_DIR}/Containerfile.freebsd" ;;
    esac
  fi
  _txz_emit_jailfile "${JAIL_FORMAT:-ocijail}" "$DISTRO_PKGS_FLAT" "$RCVARS_LIST" "$HAS_DISTRO_PG" "$_jf_dest"
fi

_txz_pack_archive "${WORK_DIR}/meta" "${WORK_DIR}/root" "$FINAL_TXZ" "$WORK_DIR"
rm -rf "$WORK_DIR"
printf '[OK]       FreeBSD pkg archive ready: %s\n' "$FINAL_TXZ"
if (return 0 2>/dev/null); then return 0; else exit 0; fi
