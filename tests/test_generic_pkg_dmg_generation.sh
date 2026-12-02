#!/bin/sh
# ## Overview
# Verification test suite for universal declarative macOS `Distribution.xml`, `ChoiceChangesXML`,
# and `.dmg` layout synthesis across Open edX, WordPress, Drupal, Nextcloud, Gitea, and
# `suite_orchestrator` topologies (counterpart to `tests/test_generic_msi_generation.sh`).
#
# ## Usage
# ./tests/test_generic_pkg_dmg_generation.sh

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
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

TEMPLATE_PKG="${LIBSCRIPT_ROOT_DIR}/synthesis/macos/template_pkg.sh"
TEMPLATE_DMG="${LIBSCRIPT_ROOT_DIR}/synthesis/macos/template_dmg.sh"

TMP_DIR=$(mktemp -d "${TMPDIR:-/tmp}/pkg_dmg_gen_test_XXXXXX")

# ## cleanup
# Cleans up temporary XML and staging directories on exit.
cleanup() {
  trap - EXIT INT TERM
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT INT TERM

# ## verify_stack_manifests
# Generates and validates Distribution.xml, ChoiceChangesXML, and DMG descriptors for a target stack.
verify_stack_manifests() {
  _slug="$1"
  _target="$2"
  _expect_title="$3"
  _sdir="${TMP_DIR}/${_slug}"
  mkdir -p "$_sdir"
  _dist="${_sdir}/Distribution.xml"
  _choices="${_sdir}/choices.xml"

  printf '[TEST] Synthesizing declarative macOS .pkg & .dmg manifests for %s...\n' "$_slug"
  "$TEMPLATE_PKG" "$_target" --out-xml "$_dist" --choices-xml "$_choices" --stage-dir "$_sdir" >/dev/null
  "$TEMPLATE_DMG" "$_target" --stage-dir "${_sdir}/dmg_meta" --dmg-layout pkg-suite >/dev/null

  grep -Fq "$_expect_title" "$_dist" || { printf '[FAIL] %s missing title %s\n' "$_slug" "$_expect_title" >&2; exit 1; }
  grep -Fq '<installer-gui-script minSpecVersion="2">' "$_dist" || { printf '[FAIL] %s missing installer-gui-script header\n' "$_slug" >&2; exit 1; }
  grep -Fq '<choices-outline>' "$_dist" || { printf '[FAIL] %s missing <choices-outline>\n' "$_slug" >&2; exit 1; }
  grep -Fq 'USER_DB_STRATEGY' "$_dist" || { printf '[FAIL] %s missing USER_DB_STRATEGY logic\n' "$_slug" >&2; exit 1; }

  # Verify Windows WiX folder tokens were normalized to idiomatic macOS paths
  if grep -Eq '\[(ProgramFiles64Folder|CommonAppDataFolder)\]' "$_dist"; then
    printf '[FAIL] %s contains unnormalized Windows folder token in Distribution.xml\n' "$_slug" >&2
    exit 1
  fi

  [ -s "$_choices" ] || { printf '[FAIL] %s missing ChoiceChangesXML\n' "$_slug" >&2; exit 1; }
  if command -v xmllint >/dev/null 2>&1; then
    xmllint --noout "$_dist"
    xmllint --noout "$_choices"
  fi
  [ -s "${_sdir}/dmg_meta/finder_layout.applescript" ] || { printf '[FAIL] %s missing finder_layout.applescript\n' "$_slug" >&2; exit 1; }
  grep -Fq 'bounds of container window to {' "${_sdir}/dmg_meta/finder_layout.applescript" || { printf '[FAIL] %s missing Finder window bounds\n' "$_slug" >&2; exit 1; }
}

printf '==> Running Declarative macOS .pkg & .dmg Manifest Synthesis Verification Tests...\n'

verify_stack_manifests 'openedx' "${LIBSCRIPT_ROOT_DIR}/workloads/apps/openedx" 'Open edX'
verify_stack_manifests 'wordpress' "${LIBSCRIPT_ROOT_DIR}/workloads/apps/wordpress" 'WordPress'
verify_stack_manifests 'drupal' "${LIBSCRIPT_ROOT_DIR}/workloads/apps/drupal" 'Drupal'
verify_stack_manifests 'nextcloud' "${LIBSCRIPT_ROOT_DIR}/workloads/apps/nextcloud" 'Nextcloud'
verify_stack_manifests 'gitea' "${LIBSCRIPT_ROOT_DIR}/synthesis/macos/specs/gitea.packaging.json" 'Gitea'

# 6. Suite Orchestrator Topology with explicit Windows folder tokens
cat << 'EOF_ORCH' > "${TMP_DIR}/mock_orchestrator.json"
{
  "name": "enterprise-suite",
  "title": "Enterprise Suite Orchestrator",
  "version": "2.0.0",
  "topology": "suite_orchestrator",
  "directories": {
    "app_default": "[ProgramFiles64Folder]\\EnterpriseSuite",
    "data_default": "[CommonAppDataFolder]\\EnterpriseSuite\\data"
  },
  "chained_packages": [
    {
      "id": "mysql",
      "component": "mysql",
      "install_condition": "NOT PROP_DB_TYPE"
    },
    {
      "id": "redis",
      "component": "redis"
    }
  ]
}
EOF_ORCH

verify_stack_manifests 'orchestrator' "${TMP_DIR}/mock_orchestrator.json" 'Enterprise Suite Orchestrator'
grep -Fq '/Library/LibScript/EnterpriseSuite' "${TMP_DIR}/orchestrator/directories.env" || {
  printf '[FAIL] Suite orchestrator did not normalize [ProgramFiles64Folder] to /Library/LibScript/EnterpriseSuite\n' >&2
  exit 1
}
grep -Fq '/Library/Application Support/EnterpriseSuite/data' "${TMP_DIR}/orchestrator/directories.env" || {
  printf '[FAIL] Suite orchestrator did not normalize [CommonAppDataFolder] to /Library/Application Support/EnterpriseSuite/data\n' >&2
  exit 1
}
grep -Fq 'suite_orchestrator' "${TMP_DIR}/orchestrator/Distribution.xml" || {
  printf '[FAIL] Suite orchestrator topology missing from Distribution.xml\n' >&2
  exit 1
}

printf '[SUCCESS] All Declarative macOS .pkg & .dmg Synthesis Tests Passed!\n'
cleanup
exit 0
