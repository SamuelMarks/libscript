# LibScript Multi-Dockerfile & Docker Compose Renderer (render_compose.jq)
# Emits { compose_yaml, dockerfiles: [{ filename, content }] } from spec.json + official_images.json.

def csv_list($s):
  ($s // "") | split(",") | map(gsub("^\\s+|\\s+$"; "")) | map(select(length > 0));

def has_item($arr; $x):
  ($arr | index($x)) != null;

def format_add($a; $use_cs):
  (if $a.use_env_ref then "${" + $a.env_var + "}" else $a.url end) as $url_expr
  | if ($use_cs == "1" and $a.valid_sha256 and ($a.sha256 | length) == 64) then
      "ADD --checksum=sha256:" + $a.sha256 + " " + $url_expr + " " + $a.dest
    else
      "ADD " + $url_expr + " " + $a.dest
    end;

def resolve_official_tag($entry; $ver):
  if ($ver == "" or $ver == "latest" or $ver == "lts" or $ver == "stable" or $ver == "null") then
    $entry.image_repo + ":" + $entry.default_tag
  else
    ($ver | sub("^v"; "")) as $cv
    | $entry.image_repo + ":" + ($entry.tag_template | gsub("\\{VERSION\\}"; $cv))
  end;

def default_custom_hc($pkg; $is_offline):
  if $pkg == "postgres" then "[\"CMD\", \"pg_isready\", \"-U\", \"postgres\"]"
  elif ($pkg == "mysql" or $pkg == "mariadb") then "[\"CMD\", \"mysqladmin\", \"ping\", \"-h\", \"localhost\"]"
  elif ($pkg == "redis" or $pkg == "valkey") then "[\"CMD\", \"redis-cli\", \"ping\"]"
  elif $pkg == "memcached" then "[\"CMD-SHELL\", \"nc -z 127.0.0.1 11211 || exit 1\"]"
  elif $pkg == "mongodb" then "[\"CMD\", \"mongosh\", \"--eval\", \"db.adminCommand('ping')\"]"
  elif $pkg == "rabbitmq" then "[\"CMD\", \"rabbitmq-diagnostics\", \"ping\"]"
  elif ($pkg == "nginx" or $pkg == "caddy" or $pkg == "httpd") then
    if $is_offline == "1" then "[\"CMD-SHELL\", \"nc -z 127.0.0.1 80 || exit 1\"]"
    else "[\"CMD-SHELL\", \"nc -z 127.0.0.1 80 || curl -fsS http://127.0.0.1/ || exit 1\"]" end
  elif $pkg == "meilisearch" then
    if $is_offline == "1" then "[\"CMD-SHELL\", \"nc -z 127.0.0.1 7700 || exit 1\"]"
    else "[\"CMD-SHELL\", \"curl -fsS http://127.0.0.1:7700/health || nc -z 127.0.0.1 7700 || exit 1\"]" end
  elif $pkg == "openedx" then "[\"CMD-SHELL\", \"/opt/libscript/workloads/apps/openedx/healthcheck.sh || exit 1\"]"
  else ("[\"CMD-SHELL\", \"printf '%s is ok\\\\n' '" + $pkg + "' || exit 1\"]") end;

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
  elif $fam == "alpine" then "RUN apk add --no-cache " + $pkgs_str
  elif $fam == "rocky" then "RUN dnf install -y " + $pkgs_str + " && dnf clean all"
  else "RUN export DEBIAN_FRONTEND=noninteractive && apt-get update && apt-get install -y --no-install-recommends " + $pkgs_str + " && rm -rf /var/lib/apt/lists/*"
  end;

def render_single_service_df($base_img; $oci_arch; $is_offline; $add_cs; $comps; $adds; $install_openedx; $openedx_ver; $extra_envs; $expose_port; $cmd_json; $allow_rt_reuse; $rt_reuse_mode; $use_distro_pkgs; $off_list; $cust_list):
  (base_family($base_img; "linux")) as $fam
  | (
      if ($is_offline == "1" or $fam == "windows") then []
      else
        [
          $comps[]
          | select(
              .role == "language_runtime"
              and (.docker_hub != null)
              and ((.docker_hub.role // .docker_hub.category // "") == "base_runtime")
              and ((has_item($cust_list; .name) or has_item($cust_list; (.canonical_name // .name))) | not)
              and ($allow_rt_reuse or has_item($off_list; .name) or has_item($off_list; (.canonical_name // .name)) or (.dep_variant == "distro") or ($rt_reuse_mode == "multistage") or ($rt_reuse_mode == "distro-pkg"))
            )
        ]
      end
    ) as $eligible_rts
  | (if ($eligible_rts | length) > 0 then $eligible_rts[0] else null end) as $primary_rt
  | (if $primary_rt != null then resolve_runtime_image($primary_rt; $fam) else $base_img end) as $eff_base_img
  | (image_libc($eff_base_img)) as $eff_libc
  | (if (($eligible_rts | length) > 1 and $rt_reuse_mode == "multistage") then $eligible_rts[1:] else [] end) as $ms_rts
  | ([ $ms_rts[] | . as $ms | (resolve_runtime_image($ms; $fam)) as $ms_img | select(image_libc($ms_img) != $eff_libc) | ($ms.name + ":" + $ms_img) ]) as $libc_errs
  | ((if $primary_rt != null then [$primary_rt.name] else [] end) + ($ms_rts | map(.name))) as $stage_done
  | (
      if ($is_offline == "1" or $fam == "windows") then []
      else
        [
          $comps[]
          | select(
              .name != "openedx"
              and ((has_item($stage_done; .name)) | not)
              and ((has_item($cust_list; .name)) | not)
              and ($use_distro_pkgs or has_item($off_list; .name) or (.dep_variant == "distro") or ($rt_reuse_mode == "distro-pkg" and .role == "language_runtime" and $primary_rt != null))
            )
          | . + { dp: resolve_container_distro_pkgs(.; $fam) }
          | select((.dp | length) > 0)
        ]
      end
    ) as $dp_comps
  | ($stage_done + ($dp_comps | map(.name))) as $skip_ls
  | ([$dp_comps[] | .dp] | join(" ") | split(" ") | map(select(length > 0)) | unique | join(" ")) as $merged_dp
  | ($adds | map(select((.category == "wheels" or .category == "npm" or .category == "codebase") or ((has_item($skip_ls; .owner)) | not)))) as $eff_adds
  | [
    (if (($add_cs == "1" and $is_offline != "1" and ($eff_adds | length) > 0) or ($ms_rts | length) > 0) then "# syntax=docker/dockerfile:1" else empty end),
    (if ($libc_errs | length) > 0 then ("# LIBC_MISMATCH_ERROR: " + ($libc_errs | join(", "))) else empty end),
    ($ms_rts[] | ("FROM " + resolve_runtime_image(.; $fam) + " AS rt_" + (.canonical_name // .name))),
    ("FROM " + $eff_base_img),
    "ARG TARGETOS=linux",
    ("ARG TARGETARCH=" + $oci_arch),
    "ENV LC_ALL=C.UTF-8 LANG=C.UTF-8",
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
      $comps[]
      | "ENV " + .env_prefix + "_VERSION=\"" + .version + "\""
    ),
    (if $install_openedx then "ENV OPENEDX_VERSION=\"" + $openedx_ver + "\"" else empty end),
    (
      $ms_rts[]
      | (.canonical_name // .name) as $cn
      | ((.docker_hub.multi_stage_copy_paths // [])[]) as $cp
      | ("COPY --from=rt_" + $cn + " " + $cp + " " + $cp)
    ),
    (if ($merged_dp | length) > 0 then format_distro_layer($fam; $merged_dp) else empty end),
    (
      if $is_offline == "1" then
        "COPY cache/ /opt/libscript_cache/"
      else
        (
          $eff_adds[]
          | select(.use_env_ref == true and (.env_var | length) > 0)
          | "ENV " + .env_var + "=\"" + .url + "\""
        ),
        (
          $eff_adds[]
          | format_add(.; $add_cs)
        ),
        (
          if ($eff_adds | length) > 0 then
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
      $comps[]
      | select(.is_recipe == true and .name != "openedx" and ((has_item($skip_ls; .name)) | not))
      | if $is_offline == "1" then
          "RUN ./libscript.sh install " + .name + " ${" + .env_prefix + "_VERSION} --offline"
        else
          "RUN ./libscript.sh install " + .name + " ${" + .env_prefix + "_VERSION}"
        end
    ),
    "COPY . /opt/libscript",
    (
      if $install_openedx then
        if $is_offline == "1" then
          "RUN ./libscript.sh install openedx ${OPENEDX_VERSION} --offline"
        else
          "RUN ./libscript.sh install openedx ${OPENEDX_VERSION}"
        end
      else empty end
    ),
    (
      ($extra_envs | to_entries[])
      | "ENV " + .key + "=\"" + (.value | tostring) + "\""
    ),
    (if ($expose_port // 0) > 0 then "EXPOSE " + ($expose_port | tostring) else empty end),
    (if ($cmd_json // "") != "" then "CMD " + $cmd_json else empty end)
  ] | join("\n");

. as $spec
| ($official[0].images // {}) as $off_images
| (csv_list($official_csv)) as $off_list
| (csv_list($custom_csv)) as $cust_list
| (($docker_runtime_reuse // "") | ascii_downcase) as $rt_reuse_mode
| ($image_strategy == "official-all" or $image_strategy == "distro" or $image_strategy == "official-runtimes" or $image_strategy == "distro-runtimes") as $allow_rt_reuse
| ($image_strategy == "distro") as $use_distro_pkgs

| def should_use_official($c):
    ($c.name) as $nm
    | ($c.canonical_name // $nm) as $cn
    | (($off_images[$cn] // $off_images[$nm])) as $oi
    | if (has_item($cust_list; $nm) or has_item($cust_list; $cn)) then false
      elif ($oi == null) then false
      elif (has_item($off_list; $nm) or has_item($off_list; $cn) or ($c.dep_variant == "distro")) then true
      elif ($c.dep_variant == "libscript") then false
      elif ($is_offline == "1" and $reuse_official_explicit != "1") then false
      elif ($image_strategy == "all-custom" or $image_strategy == "none" or $image_strategy == "libscript" or $image_strategy == "official-runtimes" or $image_strategy == "distro-runtimes") then false
      elif ($image_strategy == "official-all" or $image_strategy == "distro") then true
      else (($oi.category // "") == "backing_service") end;

  ($spec.components | map(select(.role == "language_runtime"))) as $runtime_comps
| ($spec.components | map(select(.role == "backing_service"))) as $backing_comps
| ($spec.services | map(.component)) as $svc_comp_names
| ($spec.components | map(.name as $pnm | select(.role == "proxy_service" and (($svc_comp_names | index($pnm)) == null)))) as $standalone_proxies
| ($spec.services) as $app_services
| (
    if (($backing_comps | length) == 0 and ($standalone_proxies | length) == 0 and ($app_services | length) == 0 and ($runtime_comps | length) > 0) then
      [{
        id: "dev-workspace",
        component: "dev-workspace",
        type: "dev",
        port: 0,
        wsgi_entrypoint: "",
        command: "[\"sh\", \"-c\", \"sleep infinity\"]",
        healthcheck_online: "[\"CMD-SHELL\", \"true\"]",
        healthcheck_offline: "[\"CMD-SHELL\", \"true\"]",
        env: {}
      }]
    else
      $app_services
    end
  ) as $effective_app_services

#Backing service descriptors
| (
    [
      $backing_comps[]
      | . as $bc
      | (should_use_official($bc)) as $is_off
      | ($off_images[$bc.name]) as $oi
      | {
          svc_name: $bc.name,
          comp: $bc,
          is_official: $is_off,
          dockerfile: (if $is_off then "" else ("Dockerfile." + $bc.name) end),
          image: (if $is_off then resolve_official_tag($oi; $bc.version) else "" end),
          port: (if $oi != null then $oi.default_port else 5432 end),
          vol_name: ($spec.app_id + "_" + $bc.name + "_data"),
          vol_target: (if $oi != null then $oi.data_volume_target else ("/opt/libscript_data/" + $bc.name) end),
          host_env: (if ($oi != null and ($oi.host_env_var // "") != "") then $oi.host_env_var else ($bc.env_prefix + "_HOST") end),
          port_env: (if ($oi != null and ($oi.port_env_var // "") != "") then $oi.port_env_var else ($bc.env_prefix + "_PORT") end),
          env_map: (if ($is_off and $oi != null) then ($oi.env_mappings // {}) else {} end),
          cmd_arr: (if ($is_off and $oi != null and (($oi.command // []) | length) > 0) then ($oi.command | tojson) else "" end),
          healthcheck: (
            if ($bc.custom_healthcheck // "") != "" then $bc.custom_healthcheck
            elif ($is_off and $oi != null) then (if $is_offline == "1" then $oi.healthcheck_offline else $oi.healthcheck_online end)
            else default_custom_hc($bc.name; $is_offline) end
          )
        }
    ]
  ) as $backing_svcs

# Standalone proxy service descriptors
| (
    [
      $standalone_proxies[]
      | . as $pc
      | (should_use_official($pc)) as $is_off
      | ($off_images[$pc.name]) as $oi
      | {
          svc_name: $pc.name,
          comp: $pc,
          is_official: $is_off,
          dockerfile: (if $is_off then "" else ("Dockerfile." + $pc.name) end),
          image: (if $is_off then resolve_official_tag($oi; $pc.version) else "" end),
          port: (if $oi != null then $oi.default_port else 80 end),
          healthcheck: (
            if ($pc.custom_healthcheck // "") != "" then $pc.custom_healthcheck
            elif ($is_off and $oi != null) then (if $is_offline == "1" then $oi.healthcheck_offline else $oi.healthcheck_online end)
            else default_custom_hc($pc.name; $is_offline) end
          )
        }
    ]
  ) as $proxy_svcs

# Shared discovery environment injected into custom app containers
| (
    [
      (if $is_offline == "1" then "LIBSCRIPT_OFFLINE=1" else empty end),
      ($backing_svcs[] | (.host_env + "=" + .svc_name), (.port_env + "=" + (.port | tostring))),
      (
        if any($backing_svcs[]; .svc_name == "postgres") then
          "DATABASE_URL=postgresql://${POSTGRES_USER:-postgres}:${POSTGRES_PASSWORD:-postgres}@postgres:5432/${POSTGRES_DB:-" + $spec.app_id + "}"
        else empty end
      )
    ]
  ) as $shared_app_env_list

| ($backing_svcs | map(.svc_name)) as $backing_names
| (
    [
      $effective_app_services[]
      | select(.type != "worker" and .type != "beat" and .type != "proxy" and .type != "dev")
      | .id
    ]
  ) as $primary_app_names

# Build Dockerfiles array for custom backing, custom app, and custom proxy services
| ($runtime_comps | map(.name)) as $runtime_names
| (
    $spec.add_entries
    | map(select(
        (.category == "wheels" or .category == "npm" or .category == "codebase")
        or has_item($runtime_names; .owner)
      ))
  ) as $app_shared_adds

| (
    [
      # 1. Custom backing service Dockerfiles (only when not reusing official image!)
      (
        $backing_svcs[]
        | select(.is_official == false)
        | .comp.name as $bnm
        | ($spec.add_entries | map(select(.owner == $bnm))) as $b_adds
        | {
            filename: .dockerfile,
            content: render_single_service_df(
              $base_image; $oci_arch; $is_offline; $add_checksum;
              [.comp]; $b_adds; false; $spec.app_version; {}; .port;
              ("[\"/opt/libscript/libscript.sh\", \"start\", \"" + $bnm + "\"]");
              false; $rt_reuse_mode; $use_distro_pkgs; $off_list; $cust_list
            )
          }
      ),
      # 2. Custom application / role Dockerfiles (with language runtimes folded in!)
      (
        $effective_app_services[]
        | . as $app_svc
        | ($spec.components | map(select(.name == $app_svc.component and .role == "custom_daemon"))) as $own_comp
        | ($runtime_comps + $own_comp) as $svc_comps
        | ($spec.add_entries | map(select(.owner == $app_svc.component))) as $own_adds
        | (($app_shared_adds + $own_adds) | unique_by(.dest)) as $svc_adds
        | {
            filename: ("Dockerfile." + $app_svc.id),
            content: render_single_service_df(
              $base_image; $oci_arch; $is_offline; $add_checksum;
              $svc_comps; $svc_adds; ($app_svc.component == "openedx"); $spec.app_version;
              ($app_svc.env // {}); ($app_svc.port // 0); ($app_svc.command // "");
              $allow_rt_reuse; $rt_reuse_mode; $use_distro_pkgs; $off_list; $cust_list
            )
          }
      ),
      # 3. Custom proxy Dockerfiles (only when not reusing official proxy image!)
      (
        $proxy_svcs[]
        | select(.is_official == false)
        | .comp.name as $pnm
        | ($spec.add_entries | map(select(.owner == $pnm))) as $p_adds
        | {
            filename: .dockerfile,
            content: render_single_service_df(
              $base_image; $oci_arch; $is_offline; $add_checksum;
              [.comp]; $p_adds; false; $spec.app_version; {}; .port;
              ("[\"/opt/libscript/libscript.sh\", \"start\", \"" + $pnm + "\"]");
              false; $rt_reuse_mode; $use_distro_pkgs; $off_list; $cust_list
            )
          }
      )
    ]
  ) as $dockerfiles

# Render docker-compose.yml lines
| (
    [
      "version: '3.8'",
      "services:",
      # 1. Backing services (independent parallel startup - zero inter-DB depends_on!)
      (
        $backing_svcs[]
        | . as $bs
        | ("  " + $bs.svc_name + ":"),
          (
            if $bs.is_official then
              ("    image: " + $bs.image),
              (if $is_offline == "1" then "    pull_policy: never" else empty end)
            else
              "    build:",
              "      context: .",
              ("      dockerfile: " + $bs.dockerfile)
            end
          ),
          (if $bs.cmd_arr != "" then ("    command: " + $bs.cmd_arr) else empty end),
          "    networks:",
          "      - internal_network",
          "    volumes:",
          (if ($is_offline == "1" and ($bs.is_official | not)) then "      - libscript_offline_cache:/opt/libscript_cache:ro" else empty end),
          ("      - " + $bs.vol_name + ":" + $bs.vol_target),
          (
            (($bs.env_map | to_entries) + (if ($is_offline == "1" and ($bs.is_official | not)) then [{key:"LIBSCRIPT_OFFLINE", value:"1"}] else [] end)) as $back_envs
            | if ($back_envs | length) > 0 then
                "    environment:",
                ($back_envs[] | "      - " + .key + "=" + (.value | tostring))
              else empty end
          ),
          "    healthcheck:",
          ("      test: " + $bs.healthcheck),
          "      interval: 5s",
          "      retries: 5",
          "      start_period: 5s"
      ),
      # 2. Custom application / role services
      (
        $effective_app_services[]
        | . as $as
        | (
            if ($as.type == "worker" or $as.type == "beat") then
              ($backing_names + ($primary_app_names | if length > 0 then [.[0]] else [] end))
            elif ($as.type == "proxy") then
              (if ($primary_app_names | length) > 0 then $primary_app_names else $backing_names end)
            elif ($as.id == "openedx-cms" and has_item($primary_app_names; "openedx-lms")) then
              ($backing_names + ["openedx-lms"])
            else
              $backing_names
            end
            | unique
          ) as $deps
        | (if $is_offline == "1" then $as.healthcheck_offline else $as.healthcheck_online end) as $ahc
        | ("  " + $as.id + ":"),
          "    build:",
          "      context: .",
          ("      dockerfile: Dockerfile." + $as.id),
          (if ($as.command // "") != "" then ("    command: " + $as.command) else empty end),
          (
            if ($as.port // 0) > 0 then
              "    ports:",
              ("      - \"" + ($as.port | tostring) + ":" + ($as.port | tostring) + "\"")
            else empty end
          ),
          "    networks:",
          "      - internal_network",
          (
            if $spec.is_openedx then
              "    volumes:",
              (if $is_offline == "1" then "      - libscript_offline_cache:/opt/libscript_cache:ro" else empty end),
              "      - openedx_data:/opt/openedx/data",
              "      - openedx_logs:/opt/openedx/logs",
              "      - openedx_media:/opt/openedx/media",
              "      - openedx_backups:/opt/openedx/backups"
            elif $is_offline == "1" then
              "    volumes:",
              "      - libscript_offline_cache:/opt/libscript_cache:ro"
            else empty end
          ),
          (
            ([($as.env // {} | to_entries[] | (.key + "=" + (.value | tostring)))] + $shared_app_env_list | unique) as $app_envs
            | if ($app_envs | length) > 0 then
                "    environment:",
                ($app_envs[] | "      - " + .)
              else empty end
          ),
          (
            if ($deps | length) > 0 then
              "    depends_on:",
              (
                $deps[]
                | ("      " + . + ":"),
                  "        condition: service_healthy"
              )
            else empty end
          ),
          "    healthcheck:",
          ("      test: " + $ahc),
          "      interval: 5s",
          "      retries: 5",
          "      start_period: 5s"
      ),
      # 3. Standalone reverse proxy services (nginx / caddy / httpd)
      (
        $proxy_svcs[]
        | . as $ps
        | ((if ($primary_app_names | length) > 0 then $primary_app_names else $backing_names end) | unique) as $proxy_deps
        | ("  " + $ps.svc_name + ":"),
          (
            if $ps.is_official then
              ("    image: " + $ps.image),
              (if $is_offline == "1" then "    pull_policy: never" else empty end)
            else
              "    build:",
              "      context: .",
              ("      dockerfile: " + $ps.dockerfile)
            end
          ),
          "    ports:",
          ("      - \"" + ($ps.port | tostring) + ":" + ($ps.port | tostring) + "\""),
          "    networks:",
          "      - internal_network",
          (
            if ($is_offline == "1" and ($ps.is_official | not)) then
              "    volumes:",
              "      - libscript_offline_cache:/opt/libscript_cache:ro",
              "    environment:",
              "      - LIBSCRIPT_OFFLINE=1"
            else empty end
          ),
          (
            if ($proxy_deps | length) > 0 then
              "    depends_on:",
              (
                $proxy_deps[]
                | ("      " + . + ":"),
                  "        condition: service_healthy"
              )
            else empty end
          ),
          "    healthcheck:",
          ("      test: " + $ps.healthcheck),
          "      interval: 5s",
          "      retries: 5",
          "      start_period: 5s"
      ),
      "",
      "networks:",
      "  internal_network:",
      (if $is_offline == "1" then "    internal: true" else empty end),
      "",
      "volumes:",
      (if $is_offline == "1" then "  libscript_offline_cache:" else empty end),
      ($backing_svcs[] | "  " + .vol_name + ":"),
      (
        if $spec.is_openedx then
          "  openedx_data:",
          "  openedx_logs:",
          "  openedx_media:",
          "  openedx_backups:"
        elif (($backing_svcs | length) == 0 and $is_offline != "1") then
          "  libscript_app_data:"
        else empty end
      )
    ] | join("\n")
  ) as $compose_yaml

| {
    compose_yaml: $compose_yaml,
    dockerfiles: $dockerfiles
  }
