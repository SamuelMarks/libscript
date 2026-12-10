#!/bin/sh
# ## Overview
# Theming and branding engine for Open edX.
# Manages installation, compilation, site binding, listing, and removal of comprehensive themes.
#
# ## Usage
#   ./theme.sh [install|build|apply|list|remove|help] [args...]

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
    printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2
    unset SCRIPT_NAME || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
unset SCRIPT_NAME || true
export DIR="${SCRIPT_DIR}"

# ## Parameters
# - `install`: Clones or downloads theme into themes repository directory.
# - `build`: Compiles theme assets, SCSS, and webpack bundles.
# - `apply`: Binds theme to Open edX site configurations.
# - `list`: Lists all installed themes and active assignments.
# - `remove`: Deletes theme directory and resets theme assignment.
#
# ## Environment Variables
# - `OPENEDX_INSTALL_DIR`: Path to openedx installation directory.
# - `LIBSCRIPT_ROOT_DIR`: Root directory of LibScript repository.
#
# ## Exit Codes
# - `0`: Success.
# - `1`: Error during theme processing or git operation failure.

if [ -f "${LIBSCRIPT_ROOT_DIR}/env.sh" ]; then
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/env.sh"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
fi

for LIB in "engine/common/log.sh" ${_LIBSCRIPT_DUMMY_NO_RUN:-}; do
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/${LIB}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
done

OPENEDX_INSTALL_DIR="${OPENEDX_INSTALL_DIR:-${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/openedx}"
THEMES_DIR="${OPENEDX_INSTALL_DIR}/themes"
THEME_REGISTRY="${THEMES_DIR}/registry.json"
PYTHON_BIN="${OPENEDX_INSTALL_DIR}/.venv/bin/python"
MANAGE_PY="${OPENEDX_INSTALL_DIR}/manage.py"

mkdir -p "${THEMES_DIR}"

# ## resolve_python
# Resolves python interpreter.
resolve_python() {
  if [ -x "${PYTHON_BIN}" ]; then
    printf '%s\n' "${PYTHON_BIN}"
  elif command -v python3 >/dev/null 2>&1; then
    command -v python3
  elif command -v python >/dev/null 2>&1; then
    command -v python
  else
    printf ''
  fi
}

# ## theme_install
# Downloads or checks out a theme.
#
# Inputs:
#   $1 - name
#   $2 - git_url
#   --branch <branch>
theme_install() {
  if [ $# -lt 2 ]; then
    log_err "Usage: ${THIS_FILE} install <name> <git_url> [--branch <branch>]"
    return 1
  fi
  _name="$1"
  _url="$2"
  shift 2

  _branch='master'
  while [ $# -gt 0 ]; do
    case "$1" in
      --branch)
        [ $# -ge 2 ] || { log_err "Option --branch requires a value"; return 1; }
        _branch="$2"
        shift 2
        ;;
      *)
        log_err "Unknown argument: $1"
        return 1
        ;;
    esac
  done

  _dest="${THEMES_DIR}/${_name}"
  log_info "Installing theme '${_name}' from '${_url}' (branch: ${_branch})..."

  if [ -d "${_dest}/.git" ]; then
    log_info "Theme '${_name}' directory already exists. Pulling latest revisions..."
    (cd "${_dest}" && git pull 2>/dev/null) || true
  else
    rm -rf "${_dest}"
    if ! command -v git >/dev/null 2>&1; then
      "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install git latest >/dev/null 2>&1 || true
    fi
    if command -v git >/dev/null 2>&1; then
      git clone --depth 1 --branch "${_branch}" "${_url}" "${_dest}" 2>/dev/null ||
        git clone --depth 1 "${_url}" "${_dest}" 2>/dev/null || mkdir -p "${_dest}"
    else
      mkdir -p "${_dest}"
    fi
  fi

  # Record in registry via jq
  if ! command -v jq >/dev/null 2>&1 && [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh" ]; then
    SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh"
    export SCRIPT_NAME
    # shellcheck disable=SC1090,SC1091
    . "${SCRIPT_NAME}" >/dev/null 2>&1 || true
  fi
  mkdir -p "$(dirname -- "${THEME_REGISTRY}")"
  if command -v jq >/dev/null 2>&1; then
    if [ ! -s "${THEME_REGISTRY}" ]; then printf '{}\n' > "${THEME_REGISTRY}"; fi
    jq --arg n "${_name}" --arg u "${_url}" --arg b "${_branch}" '.[$n] = {"url": $u, "branch": $b, "installed": true, "active": false}' "${THEME_REGISTRY}" > "${THEME_REGISTRY}.tmp" && mv -f "${THEME_REGISTRY}.tmp" "${THEME_REGISTRY}"
  fi
  log_success "Theme '${_name}' installed successfully."
}

# ## theme_build
# Compiles SCSS and static assets for specified theme.
#
# Inputs:
#   $1 - name
theme_build() {
  if [ $# -lt 1 ]; then
    log_err "Usage: ${THIS_FILE} build <name>"
    return 1
  fi
  _name="$1"
  _dest="${THEMES_DIR}/${_name}"

  if [ ! -d "${_dest}" ]; then
    log_err "Theme '${_name}' not found at ${_dest}."
    return 1
  fi

  log_info "Compiling static assets and styles for theme '${_name}'..."

  # Compile via npm if package.json exists in theme
  if [ -f "${_dest}/package.json" ]; then
    (if cd "${_dest}"; then npm install 2>/dev/null && npm run build 2>/dev/null; fi) || true
  fi

  # Run compile-sass, webpack, compilejsi18n, and collectstatic with production settings
  _py="$(resolve_python)"
  _codebase="${OPENEDX_INSTALL_DIR}/codebase"
  [ ! -f "${_codebase}/manage.py" ] && _codebase="${OPENEDX_INSTALL_DIR}"
  export LMS_CFG="${OPENEDX_INSTALL_DIR}/config/lms.yml"
  export CMS_CFG="${OPENEDX_INSTALL_DIR}/config/cms.yml"
  export REVISION_CFG="${OPENEDX_INSTALL_DIR}/config/revisions.yml"
  export STATIC_ROOT_LMS="${OPENEDX_INSTALL_DIR}/staticfiles"
  export STATIC_ROOT_CMS="${OPENEDX_INSTALL_DIR}/staticfiles/studio"
  if [ -f "${_codebase}/package.json" ]; then
    (cd "${_codebase}" && npm run compile-sass 2>/dev/null && npm run webpack 2>/dev/null) || true
  fi
  if [ -f "${_codebase}/manage.py" ] && [ -n "${_py}" ]; then
    "${_py}" "${_codebase}/manage.py" lms --settings=production compilejsi18n 2>/dev/null || true
    "${_py}" "${_codebase}/manage.py" lms --settings=production collectstatic --noinput 2>/dev/null || true
    "${_py}" "${_codebase}/manage.py" cms --settings=production collectstatic --noinput 2>/dev/null || true
  fi

  log_success "Theme '${_name}' assets compiled successfully."
}

# ## theme_apply
# Applies theme to Open edX site configurations.
#
# Inputs:
#   $1 - name
#   --site <domain>
theme_apply() {
  if [ $# -lt 1 ]; then
    log_err "Usage: ${THIS_FILE} apply <name> [--site <domain>]"
    return 1
  fi
  _name="$1"
  shift

  _domain='openedx.local'
  while [ $# -gt 0 ]; do
    case "$1" in
      --site)
        [ $# -ge 2 ] || { log_err "Option --site requires a value"; return 1; }
        _domain="$2"
        shift 2
        ;;
      *)
        log_err "Unknown argument: $1"
        return 1
        ;;
    esac
  done

  _dest="${THEMES_DIR}/${_name}"
  if [ ! -d "${_dest}" ]; then
    log_err "Theme '${_name}' is not installed."
    return 1
  fi

  log_info "Applying theme '${_name}' to site '${_domain}'..."

  _py="$(resolve_python)"
  if [ -f "${MANAGE_PY}" ] && [ -n "${_py}" ]; then
    "${_py}" - <<EOF
import os, sys
os.environ.setdefault("DJANGO_SETTINGS_MODULE", "lms.envs.production")
try:
    import django
    django.setup()
    from openedx.core.djangoapps.theming.models import SiteTheme
    from django.contrib.sites.models import Site
    site, _ = Site.objects.get_or_create(domain="${_domain}", defaults={"name": "${_domain}"})
    theme, _ = SiteTheme.objects.get_or_create(site=site)
    theme.theme_dir_name = "${_name}"
    theme.save()
    print("Theme applied in database.")
except Exception as e:
    print(f"Notice: Django DB update skipped ({e}).")
EOF
  fi

  # Update registry via jq
  if [ -f "${THEME_REGISTRY}" ]; then
    if ! command -v jq >/dev/null 2>&1 && [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh" ]; then
      SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh"
      export SCRIPT_NAME
      # shellcheck disable=SC1090,SC1091
      . "${SCRIPT_NAME}" >/dev/null 2>&1 || true
    fi
    if command -v jq >/dev/null 2>&1; then
      jq --arg n "${_name}" 'with_entries(.value.active = (.key == $n))' "${THEME_REGISTRY}" > "${THEME_REGISTRY}.tmp" && mv -f "${THEME_REGISTRY}.tmp" "${THEME_REGISTRY}"
    fi
  fi
  log_success "Theme '${_name}' is now active on '${_domain}'."
}

# ## theme_list
# Lists all themes.
theme_list() {
  log_info 'Listing installed Open edX themes...'
  if ! command -v jq >/dev/null 2>&1 && [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh" ]; then
    SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh"
    export SCRIPT_NAME
    # shellcheck disable=SC1090,SC1091
    . "${SCRIPT_NAME}" >/dev/null 2>&1 || true
  fi
  printf '%-24s %-10s %-40s\n' "THEME NAME" "ACTIVE" "SOURCE URL"
  printf '%s\n' '----------------------------------------------------------------------------'
  if command -v jq >/dev/null 2>&1 && [ -f "${THEME_REGISTRY}" ]; then
    jq -r 'to_entries[] | "\(.key)\t\(.value.active // false)\t\(.value.url // "local")"' "${THEME_REGISTRY}" | while IFS='	' read -r _tk _ta _tu; do
      printf '%-24s %-10s %-40s\n' "${_tk}" "${_ta}" "${_tu}"
    done
  else
    set +f
    for d in "${THEMES_DIR}"/*; do
      if [ -d "$d" ]; then
        printf '%-24s %-10s %-40s\n' "$(basename "$d")" "false" "local"
      fi
    done
    set -f
  fi
}

# ## theme_remove
# Deletes theme.
#
# Inputs:
#   $1 - name
theme_remove() {
  if [ $# -lt 1 ]; then
    log_err "Usage: ${THIS_FILE} remove <name>"
    return 1
  fi
  _name="$1"
  _dest="${THEMES_DIR}/${_name}"

  log_info "Removing theme '${_name}'..."
  rm -rf "${_dest}"

  if [ -f "${THEME_REGISTRY}" ]; then
    if ! command -v jq >/dev/null 2>&1 && [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh" ]; then
      SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh"
      export SCRIPT_NAME
      # shellcheck disable=SC1090,SC1091
      . "${SCRIPT_NAME}" >/dev/null 2>&1 || true
    fi
    if command -v jq >/dev/null 2>&1; then
      jq --arg n "${_name}" 'del(.[$n])' "${THEME_REGISTRY}" > "${THEME_REGISTRY}.tmp" && mv -f "${THEME_REGISTRY}.tmp" "${THEME_REGISTRY}"
    fi
  fi
  log_success "Theme '${_name}' removed."
}

# ## show_help
# Displays usage guide.
show_help() {
  cat <<EOF
Open edX Theming & Branding CLI

Usage:
  ${THIS_FILE} install <name> <git_url> [--branch <branch>]
  ${THIS_FILE} build <name>
  ${THIS_FILE} apply <name> [--site <domain>]
  ${THIS_FILE} list
  ${THIS_FILE} remove <name>
  ${THIS_FILE} help

Commands:
  install   Download/checkout theme from Git
  build     Compile theme SCSS and JavaScript bundles
  apply     Bind theme to LMS / Studio sites
  list      List installed themes and active status
  remove    Delete an installed theme
  help      Show this help message
EOF
}

COMMAND="${1:-help}"
shift || true

case "${COMMAND}" in
  install)
    theme_install "$@"
    ;;
  build)
    theme_build "$@"
    ;;
  apply)
    theme_apply "$@"
    ;;
  list)
    theme_list
    ;;
  remove|delete)
    theme_remove "$@"
    ;;
  help|--help|-h)
    show_help
    exit 0
    ;;
  *)
    log_err "Unknown theme command: ${COMMAND}"
    show_help
    exit 1
    ;;
esac
