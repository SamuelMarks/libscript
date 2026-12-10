# ## Overview
# Zero-PowerShell AWK template extractor for cli/commands/scaffold/scaffold.cmd.
# Parses write_component_file heredocs from scaffold.sh, applies SCAF_* environment
# substitutions literally, and emits LF (.sh/.json/.md) or CRLF (.cmd) files.
#
# ## Usage
# gawk -f cli/commands/scaffold/emit_templates.awk cli/commands/scaffold/scaffold.sh

BEGIN {
  BINMODE = 3
  cdir = ENVIRON["COMP_TARGET_DIR"]
  if (cdir == "") cdir = ENVIRON["_CDIR"]
  sep_dir = (index(cdir, "\\") > 0) ? "\\" : "/"
  is_service = tolower(ENVIRON["SCAF_IS_SERVICE"])
  enable_hooks = tolower(ENVIRON["SCAF_ENABLE_HOOKS"])
  multitenant = tolower(ENVIRON["SCAF_MULTITENANT"])
  os_scripts = ENVIRON["SCAF_OS_SCRIPTS"]
  force_write = (ENVIRON["SCAF_FORCE"] == "1") ? 1 : 0
  def_ver = ENVIRON["SCAF_DEFAULT_VERSION"]
  if (def_ver == "") def_ver = "latest"
  ver_aliases = ENVIRON["SCAF_VERSION_ALIASES"]
  if (ver_aliases == "") ver_aliases = "latest,lts"
  strip_comp = ENVIRON["SCAF_STRIP_COMPONENTS"]
  if (strip_comp == "") strip_comp = "1"
  src_url = ENVIRON["SCAF_SRC_URL_TPL"]
  if (src_url == "") src_url = ENVIRON["SCAF_URL_UNIX"]
  smoke_cmd = ENVIRON["SCAF_TEST_CMD"]
  if (smoke_cmd == "") smoke_cmd = ENVIRON["SCAF_BINARY_NAME"] " --version"

  n_keys = 0
  add_map("__SCAF_NAME__", ENVIRON["SCAF_NAME"])
  add_map("__SCAF_TITLE__", ENVIRON["SCAF_TITLE"])
  add_map("__SCAF_CATEGORY__", ENVIRON["SCAF_CATEGORY"])
  add_map("__SCAF_DESCRIPTION__", ENVIRON["SCAF_DESCRIPTION"])
  add_map("__SCAF_BINARY_NAME__", ENVIRON["SCAF_BINARY_NAME"])
  add_map("__SCAF_INSTALL_METHOD__", ENVIRON["SCAF_INSTALL_METHOD"])
  add_map("__SCAF_DEFAULT_VERSION__", def_ver)
  add_map("__SCAF_VERSION_ALIASES__", ver_aliases)
  add_map("__SCAF_VERSION_SCHEME__", ENVIRON["SCAF_VERSION_SCHEME"])
  add_map("__SCAF_GITHUB_REPO__", ENVIRON["SCAF_GITHUB_REPO"])
  add_map("__SCAF_TAG_PREFIX__", ENVIRON["SCAF_TAG_PREFIX"])
  add_map("__SCAF_URL_UNIX__", ENVIRON["SCAF_URL_UNIX"])
  add_map("__SCAF_URL_WINDOWS__", ENVIRON["SCAF_URL_WINDOWS"])
  add_map("__SCAF_RELEASES_URL__", ENVIRON["SCAF_RELEASES_URL"])
  add_map("__SCAF_STRIP_COMPONENTS__", strip_comp)
  add_map("__SCAF_SRC_URL__", src_url)
  add_map("__SCAF_SRC_LANG__", ENVIRON["SCAF_SRC_LANG"])
  add_map("__SCAF_SRC_BUILD_SYS__", ENVIRON["SCAF_SRC_BUILD_SYS"])
  add_map("__SCAF_SRC_FALLBACK_VER__", ENVIRON["SCAF_SRC_FALLBACK_VER"])
  add_map("__SCAF_SMOKE_CMD__", smoke_cmd)
  add_map("__SCAF_TEST_CMD__", smoke_cmd)
  add_map("__COMP_PREFIX__", ENVIRON["COMP_PREFIX"])

  in_block = 0
  cur_fname = ""
  is_crlf = 0
  buf_n = 0
  os_sh_idx = 0
  os_cmd_idx = 0
}

function add_map(k, v) {
  n_keys++
  map_k[n_keys] = k
  map_v[n_keys] = v
}

function replace_all(str, pat, rep,    idx, plen, out) {
  plen = length(pat)
  if (plen == 0) return str
  out = ""
  while ((idx = index(str, pat)) > 0) {
    out = out substr(str, 1, idx - 1) rep
    str = substr(str, idx + plen)
  }
  return out str
}

function file_exists(p,    rc, dummy) {
  rc = (getline dummy < p)
  if (rc >= 0) {
    close(p)
    return 1
  }
  return 0
}

function write_rendered_buf(dest, crlf_flag, extra_k, extra_v,    li, ki, line) {
  if (!force_write && file_exists(dest)) {
    return
  }
  printf "" > dest
  for (li = 1; li <= buf_n; li++) {
    line = buf[li]
    if (extra_k != "" && index(line, extra_k) > 0) {
      line = replace_all(line, extra_k, extra_v)
    }
    for (ki = 1; ki <= n_keys; ki++) {
      if (index(line, map_k[ki]) > 0) {
        line = replace_all(line, map_k[ki], map_v[ki])
      }
    }
    if (crlf_flag) {
      printf "%s\r\n", line >> dest
    } else {
      printf "%s\n", line >> dest
    }
  }
  close(dest)
}

function flush_template(    ext, hlist, nh, h_arr, hi, hk, nos, os_arr, oi, osc, bidx) {
  if (cur_fname == "hooks/${_hk}.sh" || cur_fname == "hooks/${_hk}.cmd") {
    if (enable_hooks != "true" && multitenant != "true") return
    ext = (cur_fname ~ /\.cmd$/) ? ".cmd" : ".sh"
    hlist = "configure probe announce log_stream metrics backup restore upgrade rollback maintenance"
    if (multitenant == "true") {
      hlist = hlist " provision_tenant deprovision_tenant backup_tenant restore_tenant"
    }
    nh = split(hlist, h_arr, " ")
    for (hi = 1; hi <= nh; hi++) {
      hk = h_arr[hi]
      if (hk != "") {
        write_rendered_buf(cdir sep_dir "hooks" sep_dir hk ext, is_crlf, "__HOOK_NAME__", hk)
      }
    }
    return
  }

  if (cur_fname == "setup_${_os_clean}.sh" || cur_fname == "setup_${_os_clean}.cmd") {
    if (cur_fname ~ /\.cmd$/) {
      os_cmd_idx++
      bidx = os_cmd_idx
      ext = ".cmd"
    } else {
      os_sh_idx++
      bidx = os_sh_idx
      ext = ".sh"
    }
    if (os_scripts == "") return
    nos = split(os_scripts, os_arr, ",")
    for (oi = 1; oi <= nos; oi++) {
      osc = os_arr[oi]
      gsub(/[[:space:]]/, "", osc)
      if (osc == "") continue
      if ((osc == "windows" && bidx == 1) || (osc != "windows" && bidx == 2)) {
        write_rendered_buf(cdir sep_dir "setup_" osc ext, is_crlf, "__OS_TARGET__", osc)
      }
    }
    return
  }

  if ((cur_fname == "service.sh" || cur_fname == "service.cmd") && is_service != "true") {
    return
  }

  write_rendered_buf(cdir sep_dir cur_fname, is_crlf, "", "")
}

{
  sub(/\r$/, "", $0)
  if (!in_block) {
    if (match($0, /^[[:space:]]*write_component_file "\$\{_comp_dir\}\/[^"]+" [01] [01]( '[^']+' "[^"]+")? << 'EOF'$/)) {
      hdr = $0
      sub(/^[[:space:]]*write_component_file "\$\{_comp_dir\}\//, "", hdr)
      cur_fname = hdr
      sub(/".*$/, "", cur_fname)
      rest = hdr
      sub(/^[^"]+" [01] /, "", rest)
      is_crlf = (substr(rest, 1, 1) == "1") ? 1 : 0
      in_block = 1
      buf_n = 0
    }
    next
  }

  if ($0 == "EOF") {
    flush_template()
    in_block = 0
    cur_fname = ""
    buf_n = 0
    next
  }

  buf_n++
  buf[buf_n] = $0
}
