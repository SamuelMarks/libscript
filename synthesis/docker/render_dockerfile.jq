# LibScript Monolithic / Mega-Dockerfile Renderer (render_dockerfile.jq)
# Renders a cache-optimal online, official-runtime-reusing, multi-stage, or air-gapped offline Dockerfile from spec.json.

def csv_list($s):
  ($s // "") | split(",") | map(gsub("^\\s+|\\s+$"; "")) | map(select(length > 0));

def has_item($arr; $x):
  ($arr | index($x)) != null;

def norm_var($v):
  ($v // "" | ascii_downcase) as $l
  | if ($l == "distro" or $l == "distro-variant" or $l == "official" or $l == "official-all" or $l == "system") then "distro"
    elif ($l == "distro-backing" or $l == "official-backing") then "distro-backing"
    elif ($l == "distro-runtimes" or $l == "official-runtimes") then "distro-runtimes"
    elif ($l == "libscript" or $l == "libscript-variant" or $l == "libscript_native" or $l == "custom" or $l == "all-custom") then "libscript"
    elif $l == "vendor-repo" then "vendor-repo"
    elif $l == "from-source" then "from-source"
    else "" end;

def expand_var($pol; $role):
  if $pol == "distro-backing" then (if $role == "backing_service" then "distro" else "libscript" end)
  elif $pol == "distro-runtimes" then (if $role == "language_runtime" then "distro" else "libscript" end)
  elif $pol == "" then "libscript"
  else $pol end;

def base_family($img; $tos):
  if $tos == "windows" or ($img | test("nanoserver|servercore|mcr\\.microsoft\\.com/windows"; "i")) then "windows"
  elif ($img | test("alpine"; "i")) then "alpine"
  elif ($img | test("trixie"; "i")) then "trixie"
  elif ($img | test("ubuntu|noble|jammy"; "i")) then "noble"
  elif ($img | test("rocky|ubi|rhel|alma"; "i")) then "rocky"
  else "bookworm" end;

def image_libc($img):
  if ($img | test("nanoserver|servercore|mcr\\.microsoft\\.com/windows"; "i")) then "win32"
  elif ($img | test("alpine"; "i")) then "musl"
  else "glibc" end;

def resolve_runtime_image($c; $fam):
  if (($c.dep_docker_base_image // "") != "") then $c.dep_docker_base_image
  else
    ($c.docker_hub) as $dh
    | ($c.version // "latest" | sub("^v"; "")) as $cv
    | (if ($cv == "" or $cv == "latest" or $cv == "lts" or $cv == "stable") then ($dh.default_tag | split("-")[0]) else $cv end) as $ver_tok
    | (($dh.tag_templates[$fam] // (if $fam == "trixie" then $dh.tag_templates.debian elif $fam == "noble" then $dh.tag_templates.ubuntu else null end) // $dh.tag_template)) as $tpl
    | ($dh.image_repo + ":" + ($tpl | gsub("\\{VERSION\\}"; $ver_tok)))
  end;

def resolve_container_distro_pkgs($c; $fam):
  if (($c.dep_distro_override // "") != "") then $c.dep_distro_override
  else
    (if $fam == "alpine" then $c.platforms.alpine
     elif $fam == "noble" then $c.platforms.ubuntu
     elif $fam == "rocky" then $c.platforms.rocky
     else $c.platforms.debian end) as $pd
    | if ($pd == null or $pd.supported == false) then ""
      else
        ($c.version // "latest" | sub("^v"; "")) as $cv
        | ($cv | split(".")[0]) as $mj
        | (if ($cv | contains(".")) then ($mj + "." + (($cv | split(".")[1]) | split("-")[0])) else $mj end) as $mm
        | ($mm | gsub("\\."; "")) as $mnd
        | if ($cv == "" or $cv == "latest" or $cv == "lts" or $cv == "stable") then
            (($pd.default_packages // []) | join(" "))
          else
            ((($pd.versioned_packages // {})[$cv] // ($pd.versioned_packages // {})[$mm] // ($pd.versioned_packages // {})[$mj] // ($pd.versioned_packages // {}).template // (($pd.default_packages // []) | join(" ")))
             | gsub("\\{VERSION\\}"; $cv) | gsub("\\{MAJOR\\}"; $mj) | gsub("\\{MAJOR_MINOR\\}"; $mm) | gsub("\\{MAJOR_NODOT\\}"; $mnd))
          end
      end
  end;

def format_distro_layer($fam; $pkgs_str):
  if ($pkgs_str | length) == 0 then empty
  elif $fam == "alpine" then
    "RUN apk add --no-cache " + $pkgs_str
  elif $fam == "rocky" then
    "RUN dnf install -y " + $pkgs_str + " && dnf clean all"
  else
    "RUN export DEBIAN_FRONTEND=noninteractive && apt-get update && apt-get install -y --no-install-recommends " + $pkgs_str + " && rm -rf /var/lib/apt/lists/*"
  end;

def role_rank($r):
  if $r == "language_runtime" then 10
  elif $r == "backing_service" then 20
  elif $r == "proxy_service" then 30
  else 40 end;

def format_add($a; $use_cs):
  (if $a.use_env_ref then "${" + $a.env_var + "}" else $a.url end) as $url_expr
  | if ($use_cs == "1" and $a.valid_sha256 and ($a.sha256 | length) == 64) then
      "ADD --checksum=sha256:" + $a.sha256 + " " + $url_expr + " " + $a.dest
    else
      "ADD " + $url_expr + " " + $a.dest
    end;

. as $spec
| (csv_list($distro_csv // "")) as $d_list
| (csv_list($libscript_csv // "")) as $l_list
| ($spec.variant_policy.distro_components // []) as $mf_d_list
| ($spec.variant_policy.libscript_components // []) as $mf_l_list
| (norm_var($variant_policy // "")) as $cli_pol
| (norm_var($spec.variant_policy.per_platform.docker // $spec.variant_policy.default_variant // "")) as $mf_pol
| (base_family($base_image; ($target_os // "linux"))) as $fam
| ($spec.components | sort_by(role_rank(.role)) | map(
    . as $c
    | (
        if (has_item($d_list; $c.name) or has_item($d_list; $c.canonical_name)) then "distro"
        elif (has_item($l_list; $c.name) or has_item($l_list; $c.canonical_name)) then "libscript"
        elif (norm_var($c.dep_variant) != "") then expand_var(norm_var($c.dep_variant); $c.role)
        elif ($cli_pol != "") then expand_var($cli_pol; $c.role)
        elif (has_item($mf_d_list; $c.name) or has_item($mf_d_list; $c.canonical_name)) then "distro"
        elif (has_item($mf_l_list; $c.name) or has_item($mf_l_list; $c.canonical_name)) then "libscript"
        elif ($mf_pol != "") then expand_var($mf_pol; $c.role)
        else "libscript" end
      ) as $ev
    | $c + { eff_variant: $ev }
  )) as $sorted_comps

| (($docker_runtime_reuse // "") | ascii_downcase) as $rt_reuse_mode
| (
    if ($is_offline == "1" or $fam == "windows" or ($base_explicit // "0") == "1") then []
    else
      [
        $sorted_comps[]
        | select(
            .role == "language_runtime"
            and (.docker_hub != null)
            and ((.docker_hub.role // .docker_hub.category // "") == "base_runtime")
            and (.eff_variant == "distro" or $rt_reuse_mode == "multistage" or $rt_reuse_mode == "distro-pkg")
          )
      ]
    end
  ) as $eligible_rts

| (if ($eligible_rts | length) > 0 then $eligible_rts[0] else null end) as $primary_rt
| (if $primary_rt != null then resolve_runtime_image($primary_rt; $fam) else $base_image end) as $final_base_img
| (image_libc($final_base_img)) as $final_libc
| (
    if (($eligible_rts | length) > 1 and $rt_reuse_mode == "multistage") then
      $eligible_rts[1:]
    else [] end
  ) as $multistage_rts

| ([ $multistage_rts[] | . as $ms | (resolve_runtime_image($ms; $fam)) as $ms_img | select(image_libc($ms_img) != $final_libc) | ($ms.name + ":" + $ms_img + " (" + image_libc($ms_img) + " vs " + $final_libc + ")") ]) as $libc_mismatches

| (
    (if $primary_rt != null then [$primary_rt.name] else [] end)
    + ($multistage_rts | map(.name))
  ) as $stage_satisfied_names

| (
    if ($is_offline == "1" or $fam == "windows") then []
    else
      [
        $sorted_comps[]
        | select(
            .name != "openedx"
            and ((has_item($stage_satisfied_names; .name)) | not)
            and (
              .eff_variant == "distro"
              or ($rt_reuse_mode == "distro-pkg" and .role == "language_runtime" and $primary_rt != null)
            )
          )
        | . + { resolved_distro_pkgs: resolve_container_distro_pkgs(.; $fam) }
        | select((.resolved_distro_pkgs | length) > 0)
      ]
    end
  ) as $distro_layer_comps

| ($distro_layer_comps | map(.name)) as $distro_satisfied_names
| ($stage_satisfied_names + $distro_satisfied_names) as $all_skip_libscript_names
| ([$distro_layer_comps[] | .resolved_distro_pkgs] | join(" ") | split(" ") | map(select(length > 0)) | unique | join(" ")) as $merged_distro_pkgs

| (
    $spec.add_entries
    | map(select(
        (.category == "wheels" or .category == "npm" or .category == "codebase")
        or ((has_item($all_skip_libscript_names; .owner)) | not)
      ))
  ) as $filtered_adds

| ($spec.components | map(select(.role != "language_runtime")) | length) as $daemon_comp_count
| ($spec.is_openedx or (($spec.services | length) > 0) or ($daemon_comp_count > 1)) as $needs_supervisor
| (
    [
      (if (($add_checksum == "1" and $is_offline != "1") or ($multistage_rts | length) > 0) then "# syntax=docker/dockerfile:1" else empty end),
      (if ($libc_mismatches | length) > 0 then ("# LIBC_MISMATCH_ERROR: " + ($libc_mismatches | join(", "))) else empty end),
      (
        $multistage_rts[]
        | ("FROM " + resolve_runtime_image(.; $fam) + " AS rt_" + .canonical_name)
      ),
      ("FROM " + $final_base_img),
      (if $fam == "windows" then "ARG TARGETOS=windows" else "ARG TARGETOS=linux" end),
      ("ARG TARGETARCH=" + $oci_arch),
      (if $fam != "windows" then "ENV LC_ALL=C.UTF-8 LANG=C.UTF-8" else empty end),
      "ENV LIBSCRIPT_ROOT_DIR=\"/opt/libscript\"",
      "ENV LIBSCRIPT_HOME=\"/opt/libscript_home\"",
      "ENV LIBSCRIPT_BUILD_DIR=\"/opt/libscript_build\"",
      "ENV LIBSCRIPT_DATA_DIR=\"/opt/libscript_data\"",
      "ENV LIBSCRIPT_CACHE_DIR=\"/opt/libscript_cache\"",
      (
        if $is_offline == "1" then
          "ENV LIBSCRIPT_OFFLINE=\"1\"",
          "ENV LIBSCRIPT_FORCE_OFFLINE=\"1\"",
          "ENV PIP_NO_INDEX=\"1\"",
          "ENV PIP_FIND_LINKS=\"/opt/libscript_cache/wheels\"",
          "ENV npm_config_offline=\"true\"",
          "ENV npm_config_prefer_offline=\"true\"",
          "ENV npm_config_cache=\"/opt/libscript_cache/npm\""
        else empty end
      ),
      (
        $sorted_comps[]
        | "ENV " + .env_prefix + "_VERSION=\"" + .version + "\""
      ),
      (
        if ($spec.is_openedx and (($sorted_comps | any(.[]; .name == "openedx")) | not)) then
          "ENV OPENEDX_VERSION=\"" + $spec.app_version + "\""
        else empty end
      ),
      (
        $multistage_rts[]
        | .canonical_name as $cn
        | ((.docker_hub.multi_stage_copy_paths // [])[]) as $cp
        | ("COPY --from=rt_" + $cn + " " + $cp + " " + $cp)
      ),
      (
        if ($merged_distro_pkgs | length) > 0 then
          format_distro_layer($fam; $merged_distro_pkgs)
        else empty end
      ),
      (
        if $is_offline == "1" then
          "COPY cache/ /opt/libscript_cache/"
        else
          (
            $filtered_adds[]
            | select(.use_env_ref == true and (.env_var | length) > 0)
            | "ENV " + .env_var + "=\"" + .url + "\""
          ),
          (
            $filtered_adds[]
            | format_add(.; $add_checksum)
          ),
          (
            if ($filtered_adds | length) > 0 then
              "RUN chmod -R a+rX /opt/libscript_cache"
            else empty end
          )
        end
      ),
      "COPY libscript.sh ROOT /opt/libscript/",
      "COPY engine /opt/libscript/engine",
      "COPY _lib /opt/libscript/_lib",
      "WORKDIR /opt/libscript",
      (
        $sorted_comps[]
        | select(.is_recipe == true and .name != "openedx" and ((has_item($all_skip_libscript_names; .name)) | not))
        | if $is_offline == "1" then
            "RUN ./libscript.sh install " + .name + " ${" + .env_prefix + "_VERSION} --offline"
          else
            "RUN ./libscript.sh install " + .name + " ${" + .env_prefix + "_VERSION}"
          end
      ),
      "COPY . /opt/libscript",
      (
        if $spec.is_openedx then
          if $is_offline == "1" then
            "RUN ./libscript.sh install openedx ${OPENEDX_VERSION} --offline"
          else
            "RUN ./libscript.sh install openedx ${OPENEDX_VERSION}"
          end
        else empty end
      ),
      (
        if $needs_supervisor then
          ([
            "#!/bin/sh",
            "set -eu",
            "mkdir -p /opt/libscript_data /var/run/libscript /var/log/libscript",
            (if $spec.is_openedx then "mkdir -p /opt/openedx/data /opt/openedx/logs /opt/openedx/media /opt/openedx/backups" else empty end),
            "trap 'kill 0 2>/dev/null || true; exit 0' INT TERM QUIT",
            (
              $sorted_comps[]
              | select(.role == "backing_service" and .is_recipe == true)
              | "/opt/libscript/libscript.sh start " + .name + " || true"
            ),
            (
              if $spec.is_openedx then
                "if [ ! -f /opt/openedx/data/.initialized ] && [ -x /opt/libscript/workloads/apps/openedx/init_platform.sh ]; then /opt/libscript/workloads/apps/openedx/init_platform.sh && touch /opt/openedx/data/.initialized; fi",
                "/opt/libscript/workloads/apps/openedx/service.sh start",
                "if [ -x /opt/libscript/workloads/apps/openedx/workers.sh ]; then /opt/libscript/workloads/apps/openedx/workers.sh start || true; fi"
              else empty end
            ),
            (
              $sorted_comps[]
              | select(.role == "proxy_service" and .is_recipe == true)
              | "/opt/libscript/libscript.sh start " + .name + " || true"
            ),
            "if [ \"$#\" -gt 0 ]; then exec \"$@\"; fi",
            "while sleep 5; do :; done"
          ] | map(@sh) | join(" ")) as $ep_lines
          | "RUN printf '%s\\n' " + $ep_lines + " > /usr/local/bin/libscript-mega-entrypoint.sh && chmod +x /usr/local/bin/libscript-mega-entrypoint.sh"
        else empty end
      ),
      (
        if $spec.is_openedx then
          "EXPOSE 8000 8001",
          "VOLUME [\"/opt/openedx/data\", \"/opt/openedx/logs\", \"/opt/openedx/media\", \"/opt/openedx/backups\"]",
          "HEALTHCHECK --interval=10s --timeout=5s --retries=5 CMD /opt/libscript/workloads/apps/openedx/healthcheck.sh || exit 1",
          "ENTRYPOINT [\"/usr/local/bin/libscript-mega-entrypoint.sh\"]"
        elif $needs_supervisor then
          (
            ([$spec.services[] | select((.port // 0) > 0) | (.port | tostring)] | unique) as $ports
            | if ($ports | length) > 0 then "EXPOSE " + ($ports | join(" ")) else empty end
          ),
          "VOLUME [\"/opt/libscript_data\"]",
          (
            ([$spec.services[] | select((.port // 0) > 0) | .port][0] // 0) as $first_p
            | if $first_p > 0 then
                "HEALTHCHECK --interval=10s --timeout=5s --retries=5 CMD nc -z 127.0.0.1 " + ($first_p | tostring) + " || exit 1"
              else
                "HEALTHCHECK --interval=10s --timeout=5s --retries=5 CMD test -d /opt/libscript || exit 1"
              end
          ),
          "ENTRYPOINT [\"/usr/local/bin/libscript-mega-entrypoint.sh\"]"
        else empty end
      )
    ]
    | join("\n")
  )
