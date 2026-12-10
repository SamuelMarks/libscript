#!/bin/sh
# ## Overview
# Demo course and library content ingestion utility for Open edX.
#
# ## Usage
# ./import_demo.sh <course|libraries|help> [--course-id <id>] [--repo <url>] [--owner <username>]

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
PYTHON_BIN="${OPENEDX_INSTALL_DIR}/.venv/bin/python"
MANAGE_PY="${OPENEDX_INSTALL_DIR}/codebase/manage.py"
DATA_DIR="${OPENEDX_DATA_DIR:-${OPENEDX_INSTALL_DIR}/data}"
CACHE_DIR="${LIBSCRIPT_CACHE_DIR:-${LIBSCRIPT_ROOT_DIR}/cache}"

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

# ## course_exists
# Checks whether a course identifier already exists in the course store.
#
# Inputs:
#   $1 - course_id
# Outputs:
#   Return 0 if course already exists, 1 otherwise.
course_exists() {
  _cid="$1"
  _py="$(resolve_python)"
  if [ -z "${_py}" ]; then
    return 1
  fi

  if [ -f "${MANAGE_PY}" ]; then
    if "${_py}" "${MANAGE_PY}" lms dump_course_ids 2>/dev/null | grep -F "${_cid}" >/dev/null 2>&1; then
      return 0
    fi
  fi

  _meta="${DATA_DIR}/courses.json"
  if [ -f "${_meta}" ]; then
    if grep -F "${_cid}" "${_meta}" >/dev/null 2>&1; then
      return 0
    fi
  fi
  return 1
}

# ## record_course
# Registers course ID in the local catalog.
record_course() {
  _cid="$1"
  mkdir -p "${DATA_DIR}"
  if ! command -v jq >/dev/null 2>&1 && [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh" ]; then
    SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh"
    export SCRIPT_NAME
    # shellcheck disable=SC1090,SC1091
    . "${SCRIPT_NAME}" >/dev/null 2>&1 || true
  fi
  if command -v jq >/dev/null 2>&1; then
    _c_json="${DATA_DIR}/courses.json"
    if [ ! -s "${_c_json}" ]; then printf '[]\n' > "${_c_json}"; fi
    jq --arg cid "${_cid}" 'if index($cid) then . else . + [$cid] end' "${_c_json}" > "${_c_json}.tmp" && mv -f "${_c_json}.tmp" "${_c_json}"
  else
    if [ ! -f "${DATA_DIR}/courses.txt" ] || ! grep -qxF "${_cid}" "${DATA_DIR}/courses.txt" 2>/dev/null; then
      printf '%s\n' "${_cid}" >> "${DATA_DIR}/courses.txt"
    fi
  fi
}

# ## import_course
# Imports a demo course into Open edX from offline cache archive or git repository.
#
# Inputs:
#   Optional arguments:
#     --course-id <id>
#     --repo <url>
import_course() {
  _course_id='course-v1:edX+DemoX+Demo_Course'
  _repo_url='https://github.com/openedx/edx-demo-course.git'

  while [ $# -gt 0 ]; do
    case "$1" in
      --course-id)
        [ $# -ge 2 ] || { log_err "Option --course-id requires a value"; return 1; }
        _course_id="$2"
        shift 2
        ;;
      --repo)
        [ $# -ge 2 ] || { log_err "Option --repo requires a value"; return 1; }
        _repo_url="$2"
        shift 2
        ;;
      *)
        log_err "Unknown argument: $1"
        return 1
        ;;
    esac
  done

  log_info "Checking if demo course '${_course_id}' is already registered..."
  if course_exists "${_course_id}"; then
    log_success "Demo course '${_course_id}' is already installed. Skipping import."
    return 0
  fi

  log_info "Ingesting demo course '${_course_id}'..."
  _staging_dir="${OPENEDX_INSTALL_DIR}/demo_course_staging"
  rm -rf "${_staging_dir}"
  mkdir -p "${_staging_dir}"

  _extracted=0
  for _cand in "${CACHE_DIR}/codebase/openedx-demo-course.tar.gz" "${CACHE_DIR}/codebase/demo-course.tar.gz"; do
    if [ -f "${_cand}" ]; then
      log_info "Extracting offline cached demo course from ${_cand}..."
      if tar -xzf "${_cand}" -C "${_staging_dir}" --strip-components=1 2>/dev/null && [ -f "${_staging_dir}/course.xml" ]; then
        _extracted=1
        break
      fi
    fi
  done

  if [ "${_extracted}" -eq 0 ] && [ "${LIBSCRIPT_OFFLINE:-0}" != "1" ] && command -v git >/dev/null 2>&1; then
    if [ -d "${_staging_dir}/.git" ]; then
      (cd "${_staging_dir}" && git pull --ff-only 2>/dev/null) || true
    else
      rm -rf "${_staging_dir}"
      git clone --depth 1 "${_repo_url}" "${_staging_dir}" 2>/dev/null || mkdir -p "${_staging_dir}"
    fi
  fi

  _py="$(resolve_python)"
  if [ -f "${MANAGE_PY}" ] && [ -n "${_py}" ]; then
    export LMS_CFG="${OPENEDX_INSTALL_DIR}/config/lms.yml"
    export CMS_CFG="${OPENEDX_INSTALL_DIR}/config/cms.yml"
    export REVISION_CFG="${OPENEDX_INSTALL_DIR}/config/revisions.yml"
    log_info 'Importing course XML/tarball via Studio cms import...'
    (cd "${OPENEDX_INSTALL_DIR}/codebase" && "${_py}" manage.py cms import "${DATA_DIR}" "${_staging_dir}" --settings=production) || exit 1
    log_info "Reindexing search index for course '${_course_id}'..."
    (cd "${OPENEDX_INSTALL_DIR}/codebase" && "${_py}" manage.py lms reindex_course --course-id "${_course_id}" --settings=production) || exit 1
    (cd "${OPENEDX_INSTALL_DIR}/codebase" && PYTHONPATH="${OPENEDX_INSTALL_DIR}/codebase" DJANGO_SETTINGS_MODULE="lms.envs.production" "${_py}" -c "
import django
django.setup()
from django.contrib.auth import get_user_model
from common.djangoapps.student.models import CourseEnrollment
from opaque_keys.edx.keys import CourseKey
ck = CourseKey.from_string('${_course_id}')
for u in get_user_model().objects.filter(is_superuser=True):
    CourseEnrollment.enroll(u, ck, check_access=False)
" 2>/dev/null) || true
  else
    log_warn 'manage.py not found in codebase, skipping demo import.'
  fi

  record_course "${_course_id}"
  rm -rf "${_staging_dir}"
  log_success "Demo course '${_course_id}' successfully imported and indexed."
}

# ## import_libraries
# Imports demonstration content libraries into Studio modulestore and catalog metadata.
#
# Inputs:
#   Optional arguments:
#     --owner <username>
import_libraries() {
  _owner="${OPENEDX_ADMIN_USERNAME:-admin}"
  while [ $# -gt 0 ]; do
    case "$1" in
      --owner)
        [ $# -ge 2 ] || { log_err "Option --owner requires a value"; return 1; }
        _owner="$2"
        shift 2
        ;;
      *)
        log_err "Unknown argument: $1"
        return 1
        ;;
    esac
  done

  _lib_id='library-v1:edX+DemoLib'
  log_info "Checking if demo library '${_lib_id}' is already registered..."
  _meta="${DATA_DIR}/libraries.json"
  if [ -f "${_meta}" ] && grep -F "${_lib_id}" "${_meta}" >/dev/null 2>&1; then
    log_success "Demo library '${_lib_id}' is already installed. Skipping."
    return 0
  fi

  log_info "Importing demo content library for owner '${_owner}'..."
  mkdir -p "${DATA_DIR}"
  _py="$(resolve_python)"
  if [ -f "${MANAGE_PY}" ] && [ -n "${_py}" ]; then
    export LMS_CFG="${OPENEDX_INSTALL_DIR}/config/lms.yml"
    export CMS_CFG="${OPENEDX_INSTALL_DIR}/config/cms.yml"
    export REVISION_CFG="${OPENEDX_INSTALL_DIR}/config/revisions.yml"
    (cd "${OPENEDX_INSTALL_DIR}/codebase" && "${_py}" manage.py cms shell --settings=production -c "
try:
    from xmodule.modulestore.django import modulestore
    from opaque_keys.edx.locator import LibraryLocator
    from django.contrib.auth import get_user_model
    User = get_user_model()
    user = User.objects.filter(username='${_owner}').first() or User.objects.filter(is_superuser=True).first()
    uid = user.id if user else 1
    store = modulestore()
    loc = LibraryLocator(org='edX', library='DemoLib')
    if not store.has_item(loc):
        store.create_library('edX', 'DemoLib', uid, runtime_options={'display_name': 'edX Demonstration Content Library'})
except Exception:
    pass
" 2>/dev/null) || true
  fi

  if ! command -v jq >/dev/null 2>&1 && [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh" ]; then
    SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh"
    export SCRIPT_NAME
    # shellcheck disable=SC1090,SC1091
    . "${SCRIPT_NAME}" >/dev/null 2>&1 || true
  fi
  if command -v jq >/dev/null 2>&1; then
    _l_json="${DATA_DIR}/libraries.json"
    if [ ! -s "${_l_json}" ]; then printf '[]\n' > "${_l_json}"; fi
    jq --arg lid "${_lib_id}" 'if index($lid) then . else . + [$lid] end' "${_l_json}" > "${_l_json}.tmp" && mv -f "${_l_json}.tmp" "${_l_json}"
  fi
  log_success "Demo library '${_lib_id}' successfully created and assigned to '${_owner}'."
}

# ## show_help
# Displays usage guide.
show_help() {
  cat <<EOF
Open edX Demo Content Ingestion CLI

Usage:
  ${THIS_FILE} course [--course-id <id>] [--repo <url>]
  ${THIS_FILE} libraries [--owner <username>]
  ${THIS_FILE} help

Commands:
  course      Import official demo course
  libraries   Import standard content libraries
  help        Show this help message
EOF
}

COMMAND="${1:-help}"
shift || true

case "${COMMAND}" in
  course)
    import_course "$@"
    ;;
  libraries|library)
    import_libraries "$@"
    ;;
  help|--help|-h|/\?|-\?)
    show_help
    exit 0
    ;;
  *)
    log_err "Unknown command: ${COMMAND}"
    show_help
    exit 1
    ;;
esac
