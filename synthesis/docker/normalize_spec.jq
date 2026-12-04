# LibScript Container Specification & ADD Cache Normalizer (normalize_spec.jq)
# Produces a canonical spec.json consumed identically by POSIX .sh and Windows .cmd Docker/Compose synthesizers.

def to_env_prefix:
  gsub("[^A-Za-z0-9]"; "_")
  | ascii_upcase
  | if . == "7ZIP" then "SEVENZIP"
    elif test("^[0-9]") then "_" + .
    else . end;

def slugify:
  ascii_downcase
  | gsub("[^a-z0-9]+"; "-")
  | gsub("^-+|-+$"; "")
  | if . == "" then "libscript-app" else . end;

def clean_filename($u):
  ($u | split("?")[0] | split("#")[0] | split("/") | last) as $bn
  | if ($bn | length) > 0 then $bn else "artifact.bin" end;

def is_valid_sha256:
  type == "string"
  and length == 64
  and test("^[0-9a-fA-F]{64}$")
  and (ascii_downcase != "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
  and (ascii_downcase != "0000000000000000000000000000000000000000000000000000000000000000");

def is_windows_only_url:
  test("(\\.exe$|\\.msi$|-win64\\.|-win-x64\\.|-winx64\\.|-embed-amd64\\.|_windows_amd64\\.|/windows/|windows-x86_64)"; "i");

def parse_checksum_map($raw):
  reduce ($raw | split("\n")[]) as $line ({};
    ($line | gsub("\r$"; "") | gsub("^\\s+|\\s+$"; "")) as $trimmed
    | if ($trimmed | length) == 0 or ($trimmed | startswith("#")) then .
      else
        ($trimmed | split(" ") | map(select(length > 0))) as $parts
        | if ($parts | length) >= 2 then . + { ($parts[0]): ($parts[1] | ascii_downcase) } else . end
      end
  );

def classify_comp($name; $off_images; $mf_map):
  if ($off_images[$name].category // "") != "" then
    (($off_images[$name].category) as $oc
    | if ($oc == "base_runtime" or $oc == "toolchain") then "language_runtime" else $oc end)
  elif ($name | test("^(postgres|postgresql|mysql|mariadb|redis|valkey|mongodb|meilisearch|rabbitmq|memcached|etcd|minio|openbao|sqlite|duckdb|clickhouse|opensearch|ferretdb|cassandra|cockroachdb|influxdb|couchdb|nats)$")) then "backing_service"
  elif ($name | test("^(nginx|caddy|httpd|haproxy|envoy|traefik)$")) then "proxy_service"
  elif ($mf_map[$name] != null) then
    ($mf_map[$name]) as $m
    | if (($m.capabilities // []) | index("service-daemon")) == null then "language_runtime"
      elif (($m.category // "") | test("^(databases|caches|search|message-brokers|storage-layers|security)$")) then "backing_service"
      elif ($m.category // "") == "web-servers" then "proxy_service"
      else "custom_daemon" end
  elif ($name | test("^(python|nodejs|ruby|java|go|rust|c|cpp|csharp|bun|deno|elixir|jq|kotlin|swift|wait4x|zig|cmake|ninja|curl|wget|git|lynx|gettext|nodeenv|gunicorn|waitress|uv|pkgx|sh|cc)$")) then "language_runtime"
  else "custom_daemon" end;

def is_libscript_component($name; $mf_map):
  ($mf_map[$name] != null) or ($name == "openedx");

def canonical_comp($n):
  ($n | ascii_downcase) as $l
  | if $l == "postgresql" then "postgres"
    elif $l == "node" then "nodejs"
    elif $l == "python3" then "python"
    elif $l == "golang" then "go"
    elif ($l == "openjdk" or $l == "jdk") then "java"
    elif $l == "apache2" or $l == "apache" then "httpd"
    else $l end;

($variants_catalog[0].components // {}) as $t0_comps
| (
  ($t0_comps
    | with_entries(
        select(.value.docker_hub != null)
        | .value = (.value.docker_hub + { component: .key, category: .value.docker_hub.role })
      )
  ) + ($official[0].images // {})
) as $off_images
| ($catalog[0].components // {}) as $cat_comps
| (parse_checksum_map($checksums)) as $cs_db
| (reduce (($manifests[0] // [])[]) as $m ({};
    if ($m | type) == "object" and ($m.name // "") != "" then . + { ($m.name): $m } else . end
  )) as $mf_map
| ($bundle[0] // null) as $bnd
| ($input_doc[0] // {}) as $doc
| ($resolved_doc[0] // {}) as $res_doc
| ($cli_raw | split("\n") | map(gsub("\r$"; "")) | map(select(length > 0))) as $cli_lines

| (
    if $mode == "openedx" then
      {
        app_id: "openedx",
        app_title: (if ($app_name_ovr | length) > 0 then $app_name_ovr else ($doc.title // "Open edX Platform") end),
        app_version: (if ($app_ver_ovr | length) > 0 then $app_ver_ovr else ($doc.version // "22.1.0") end),
        is_openedx: true,
        workload_dir: "workloads/apps/openedx",
        docker_config: ($doc.docker // {}),
        raw_components: [
          { name: "python", version: ($bnd.runtimes.python.version // "3.11.9"), url: "" },
          { name: "nodejs", version: ($bnd.runtimes.nodejs.version // "20.10.0"), url: "" },
          { name: "mysql", version: ($bnd.databases.mysql.version // "8.0.40"), url: "" },
          { name: "redis", version: ($bnd.databases.redis.version // "7.2.5"), url: "" },
          { name: "mongodb", version: ($bnd.databases.mongodb.version // "7.0.14"), url: "" },
          { name: "meilisearch", version: ($bnd.databases.meilisearch.version // "1.9.0"), url: "" },
          (if $with_caddy == "1" then { name: "caddy", version: ($bnd.webservers.caddy.version // "2.8.4"), url: "" } else empty end)
        ],
        services: [
          {
            id: "openedx-lms",
            component: "openedx",
            type: "wsgi",
            port: 8000,
            wsgi_entrypoint: "lms.wsgi:application",
            command: "[\"/opt/libscript/workloads/apps/openedx/service.sh\", \"lms\"]",
            healthcheck_online: "[\"CMD-SHELL\", \"/opt/libscript/workloads/apps/openedx/healthcheck.sh || exit 1\"]",
            healthcheck_offline: "[\"CMD-SHELL\", \"/opt/libscript/workloads/apps/openedx/healthcheck.sh || exit 1\"]",
            env: {
              "SERVICE_VARIANT": "lms",
              "DJANGO_SETTINGS_MODULE": "lms.envs.production",
              "OPENEDX_LMS_PORT": "8000"
            }
          },
          {
            id: "openedx-cms",
            component: "openedx",
            type: "wsgi",
            port: 8001,
            wsgi_entrypoint: "cms.wsgi:application",
            command: "[\"/opt/libscript/workloads/apps/openedx/service.sh\", \"studio\"]",
            healthcheck_online: "[\"CMD-SHELL\", \"nc -z 127.0.0.1 8001 || /opt/libscript/workloads/apps/openedx/healthcheck.sh || exit 1\"]",
            healthcheck_offline: "[\"CMD-SHELL\", \"nc -z 127.0.0.1 8001 || /opt/libscript/workloads/apps/openedx/healthcheck.sh || exit 1\"]",
            env: {
              "SERVICE_VARIANT": "cms",
              "DJANGO_SETTINGS_MODULE": "cms.envs.production",
              "OPENEDX_CMS_PORT": "8001"
            }
          },
          {
            id: "openedx-workers",
            component: "openedx",
            type: "worker",
            port: 0,
            wsgi_entrypoint: "",
            command: "[\"/opt/libscript/workloads/apps/openedx/workers.sh\", \"start\"]",
            healthcheck_online: "[\"CMD-SHELL\", \"test -d /opt/libscript/workloads/apps/openedx || exit 1\"]",
            healthcheck_offline: "[\"CMD-SHELL\", \"test -d /opt/libscript/workloads/apps/openedx || exit 1\"]",
            env: {
              "SERVICE_VARIANT": "lms",
              "C_FORCE_ROOT": "1"
            }
          },
          {
            id: "openedx-beat",
            component: "openedx",
            type: "beat",
            port: 0,
            wsgi_entrypoint: "",
            command: "[\"/opt/libscript/workloads/apps/openedx/workers.sh\", \"start\"]",
            healthcheck_online: "[\"CMD-SHELL\", \"test -d /opt/libscript/workloads/apps/openedx || exit 1\"]",
            healthcheck_offline: "[\"CMD-SHELL\", \"test -d /opt/libscript/workloads/apps/openedx || exit 1\"]",
            env: {
              "SERVICE_VARIANT": "lms",
              "OPENEDX_CELERY_BEAT": "1"
            }
          }
        ] + (if $with_caddy == "1" then [
          {
            id: "openedx-caddy",
            component: "caddy",
            type: "proxy",
            port: 80,
            wsgi_entrypoint: "",
            command: "[\"caddy\", \"run\", \"--config\", \"/etc/caddy/Caddyfile\"]",
            healthcheck_online: "[\"CMD-SHELL\", \"nc -z 127.0.0.1 80 || exit 1\"]",
            healthcheck_offline: "[\"CMD-SHELL\", \"nc -z 127.0.0.1 80 || exit 1\"]",
            env: {}
          }
        ] else [] end)
      }
    elif $mode == "packaging" then
      (($doc.name // $doc.app_id // "libscript-app") | slugify) as $aid
      | {
        app_id: $aid,
        app_title: (if ($app_name_ovr | length) > 0 then $app_name_ovr else ($doc.title // $doc.app_title // $aid) end),
        app_version: (if ($app_ver_ovr | length) > 0 then $app_ver_ovr else ($doc.version // "1.0.0") end),
        is_openedx: ($aid == "openedx"),
        workload_dir: $workload_dir,
        docker_config: ($doc.docker // {}),
        raw_components: (
          [
            (($doc.chained_packages // [])[] | {
              name: ((.component // .id) | split("/") | last),
              version: (.version // "latest"),
              url: ""
            }),
            (($doc.database_contracts // (if $doc.database_contract then [$doc.database_contract] else [] end))[] | {
              name: .engine,
              version: (.min_version // "latest"),
              url: ""
            }),
            (($doc.runtime_searches // [])[] | {
              name: .name,
              version: "latest",
              url: ""
            })
          ]
        ),
        services: [
          (($doc.services // [])[] | {
            id: .id,
            component: .id,
            type: (.type // "custom"),
            port: (.port_binding // .port // 8080),
            wsgi_entrypoint: (.wsgi_entrypoint // ""),
            command: (
              if (.wsgi_entrypoint // "") != "" then
                if (.type // "") == "asgi" then "[\"uvicorn\", \"" + .wsgi_entrypoint + "\", \"--host\", \"0.0.0.0\", \"--port\", \"" + ((.port_binding // 8080) | tostring) + "\"]"
                else "[\"gunicorn\", \"--bind\", \"0.0.0.0:" + ((.port_binding // 8080) | tostring) + "\", \"" + .wsgi_entrypoint + "\"]" end
              else "[\"/bin/sh\", \"-c\", \"./libscript.sh start " + .id + " && tail -f /dev/null\"]" end
            ),
            healthcheck_online: ("[\"CMD-SHELL\", \"nc -z 127.0.0.1 " + ((.port_binding // .port // 8080) | tostring) + " || exit 1\"]"),
            healthcheck_offline: ("[\"CMD-SHELL\", \"nc -z 127.0.0.1 " + ((.port_binding // .port // 8080) | tostring) + " || exit 1\"]"),
            env: (.environment_overrides // {})
          })
        ]
      }
    elif $mode == "libscript" then
      (($doc.name // "libscript-stack") | slugify) as $aid
      | {
        app_id: $aid,
        app_title: (if ($app_name_ovr | length) > 0 then $app_name_ovr else ($doc.name // "LibScript Stack") end),
        app_version: (if ($app_ver_ovr | length) > 0 then $app_ver_ovr else ($doc.version // "1.0.0") end),
        is_openedx: false,
        workload_dir: $workload_dir,
        docker_config: ($doc.docker // {}),
        raw_components: [
          (($res_doc.selected // [])[] | {
            name: (.name | split("/") | last),
            version: (.version // "latest"),
            url: (.override // "")
          }),
          (($doc.deps // {} | to_entries)[] | {
            name: (.key | split("/") | last),
            version: (if (.value | type) == "string" then .value elif (.value | type) == "object" then (.value.version // "latest") else "latest" end),
            url: (if (.value | type) == "object" then (.value.url // .value.override // "") else "" end)
          })
        ],
        services: [
          ((if ($doc.services | type) == "array" then $doc.services elif ($doc.services | type) == "object" then ($doc.services | to_entries | map({name: .key} + .value)) else [] end)[] | {
            id: (.name // .id // "app"),
            component: (.name // .id // "app"),
            type: "custom",
            port: (.port // 8080),
            wsgi_entrypoint: "",
            command: (if (.command // "") != "" then ("[\"/bin/sh\", \"-c\", " + (.command | tojson) + "]") else "[\"/bin/sh\"]" end),
            healthcheck_online: (
              if (.healthcheck | type) == "string" then ("[\"CMD-SHELL\", " + (.healthcheck | tojson) + "]")
              elif (.healthcheck | type) == "object" and (.healthcheck.test != null) then (.healthcheck.test | tojson)
              else ("[\"CMD-SHELL\", \"nc -z 127.0.0.1 " + ((.port // 8080) | tostring) + " || exit 1\"]") end
            ),
            healthcheck_offline: ("[\"CMD-SHELL\", \"nc -z 127.0.0.1 " + ((.port // 8080) | tostring) + " || exit 1\"]"),
            env: (.env // {})
          })
        ]
      }
    else
      # CLI triples: each line in cli_raw is "pkg\tver\turl"
      ($cli_lines | map(split("\t") | {
        name: (.[0] | split("/") | last),
        version: (if (.[1] // "") == "" then "latest" else .[1] end),
        url: (.[2] // "")
      })) as $parsed_cli
      | (($parsed_cli | any(.[]; .name == "openedx")) and ($parsed_cli | length) == 1) as $single_openedx
      | ([ $parsed_cli[] | select(classify_comp(.name; $off_images; $mf_map) == "custom_daemon") | .name ][0] // $parsed_cli[0].name // "libscript-app") as $cli_default_app
      | {
        app_id: (if ($app_name_ovr | length) > 0 then ($app_name_ovr | slugify) else ($cli_default_app | slugify) end),
        app_title: (if ($app_name_ovr | length) > 0 then $app_name_ovr else "LibScript Deployment" end),
        app_version: (if ($app_ver_ovr | length) > 0 then $app_ver_ovr else "1.0.0" end),
        is_openedx: ($parsed_cli | any(.[]; .name == "openedx")),
        workload_dir: (if ($parsed_cli | any(.[]; .name == "openedx")) then "workloads/apps/openedx" else "" end),
        docker_config: {},
        raw_components: $parsed_cli,
        services: (
          if ($parsed_cli | any(.[]; .name == "openedx")) then
            [
              {
                id: "openedx-lms",
                component: "openedx",
                type: "wsgi",
                port: 8000,
                wsgi_entrypoint: "lms.wsgi:application",
                command: "[\"/opt/libscript/workloads/apps/openedx/service.sh\", \"lms\"]",
                healthcheck_online: "[\"CMD-SHELL\", \"/opt/libscript/workloads/apps/openedx/healthcheck.sh || exit 1\"]",
                healthcheck_offline: "[\"CMD-SHELL\", \"/opt/libscript/workloads/apps/openedx/healthcheck.sh || exit 1\"]",
                env: { "SERVICE_VARIANT": "lms", "DJANGO_SETTINGS_MODULE": "lms.envs.production" }
              },
              {
                id: "openedx-cms",
                component: "openedx",
                type: "wsgi",
                port: 8001,
                wsgi_entrypoint: "cms.wsgi:application",
                command: "[\"/opt/libscript/workloads/apps/openedx/service.sh\", \"studio\"]",
                healthcheck_online: "[\"CMD-SHELL\", \"nc -z 127.0.0.1 8001 || /opt/libscript/workloads/apps/openedx/healthcheck.sh || exit 1\"]",
                healthcheck_offline: "[\"CMD-SHELL\", \"nc -z 127.0.0.1 8001 || /opt/libscript/workloads/apps/openedx/healthcheck.sh || exit 1\"]",
                env: { "SERVICE_VARIANT": "cms", "DJANGO_SETTINGS_MODULE": "cms.envs.production" }
              },
              {
                id: "openedx-workers",
                component: "openedx",
                type: "worker",
                port: 0,
                wsgi_entrypoint: "",
                command: "[\"/opt/libscript/workloads/apps/openedx/workers.sh\", \"start\"]",
                healthcheck_online: "[\"CMD-SHELL\", \"test -d /opt/libscript/workloads/apps/openedx || exit 1\"]",
                healthcheck_offline: "[\"CMD-SHELL\", \"test -d /opt/libscript/workloads/apps/openedx || exit 1\"]",
                env: { "SERVICE_VARIANT": "lms" }
              },
              {
                id: "openedx-beat",
                component: "openedx",
                type: "beat",
                port: 0,
                wsgi_entrypoint: "",
                command: "[\"/opt/libscript/workloads/apps/openedx/workers.sh\", \"start\"]",
                healthcheck_online: "[\"CMD-SHELL\", \"test -d /opt/libscript/workloads/apps/openedx || exit 1\"]",
                healthcheck_offline: "[\"CMD-SHELL\", \"test -d /opt/libscript/workloads/apps/openedx || exit 1\"]",
                env: { "SERVICE_VARIANT": "lms", "OPENEDX_CELERY_BEAT": "1" }
              }
            ]
          else [] end
        )
      }
    end
  ) as $base

# Deduplicate components preserving first seen, enriching with role & is_known_recipe
| (reduce ($base.raw_components[]) as $c (
    { seen: {}, list: [] };
    if ($c.name // "") == "" or .seen[$c.name] then .
    else
      ($c.name) as $nm
      | (canonical_comp($nm)) as $cn
      | (classify_comp($cn; $off_images; $mf_map)) as $rl
      | .seen[$nm] = true
      | .list += [{
          name: $nm,
          canonical_name: $cn,
          env_prefix: ($nm | to_env_prefix),
          version: (if ($c.version // "") == "" or $c.version == "null" then "latest" else $c.version end),
          role: $rl,
          is_recipe: (is_libscript_component($nm; $mf_map) or is_libscript_component($cn; $mf_map)),
          url_override: ($c.url // ""),
          dep_variant: (
            if ($doc | type) == "object" then
              (($doc.deps[$nm] | if type == "object" then .variant else null end)
               // ($doc.deps[$cn] | if type == "object" then .variant else null end)
               // (((($doc.chained_packages // []) | map(select((.component // .id | split("/") | last) == $nm or (.component // .id | split("/") | last) == $cn)))[0].variant) // ""))
            else "" end
          ),
          dep_docker_base_image: (
            if ($doc | type) == "object" then
              (($doc.deps[$nm] | if type == "object" then .docker_base_image else null end)
               // ($doc.deps[$cn] | if type == "object" then .docker_base_image else null end) // "")
            else "" end
          ),
          dep_distro_override: (
            if ($doc | type) == "object" then
              (($doc.deps[$nm] | if type == "object" then .distro_package_override else null end)
               // ($doc.deps[$cn] | if type == "object" then .distro_package_override else null end) // "")
            else "" end
          ),
          docker_hub: ($t0_comps[$cn].docker_hub // $off_images[$cn] // $off_images[$nm] // null),
          platforms: {
            debian: ($t0_comps[$cn].platforms.debian // null),
            ubuntu: ($t0_comps[$cn].platforms.ubuntu // null),
            alpine: ($t0_comps[$cn].platforms.alpine // null),
            rocky: ($t0_comps[$cn].platforms.rocky // null)
          },
          custom_healthcheck: (
            if ($doc | type) == "object" then
              (($doc.deps[$nm].healthcheck // $doc.servers[$nm].healthcheck // $doc.databases[$nm].healthcheck // null)
               | if type == "object" and .test != null then (.test | tojson)
                 elif type == "string" then ("[\"CMD-SHELL\", " + (. | tojson) + "]")
                 else "" end)
            else "" end
          )
        }]
    end
  )).list as $dedup_comps

# Synthesize custom_daemon services for CLI/manifest components whose role == "custom_daemon" and not already covered by services[]
| ($base.services | map(.component) | unique) as $covered_svc_comps
| (
    $base.services + [
      $dedup_comps[]
      | .name as $nm
      | select(.role == "custom_daemon" and ($nm != "openedx") and (($covered_svc_comps | index($nm)) == null))
      | {
          id: .name,
          component: .name,
          type: "custom",
          port: 8080,
          wsgi_entrypoint: "",
          command: (
            if .is_recipe then "[\"/opt/libscript/libscript.sh\", \"start\", \"" + .name + "\"]"
            else "[\"/bin/sh\", \"-c\", \"printf '%s started\\\\n' '" + .name + "' && sleep infinity\"]" end
          ),
          healthcheck_online: (if .custom_healthcheck != "" then .custom_healthcheck else ("[\"CMD-SHELL\", \"printf '%s is ok\\\\n' '" + .name + "' || exit 1\"]") end),
          healthcheck_offline: (if .custom_healthcheck != "" then .custom_healthcheck else ("[\"CMD-SHELL\", \"printf '%s is ok\\\\n' '" + .name + "' || exit 1\"]") end),
          env: {}
        }
    ]
  ) as $all_services

# Build ADD entries from: (1) CLI URL overrides, (2) bundle_file (Linux-safe), (3) artifact_catalog.json + _lib/checksums.txt
| (
    # 1. Explicit CLI URL overrides
    [
      $dedup_comps[]
      | select((.url_override | length) > 0 and (.url_override != "null"))
      | (clean_filename(.url_override)) as $fn
      | ($cs_db[.url_override] // "") as $sha
      | {
          owner: .name,
          owner_role: .role,
          env_var: (.env_prefix + "_URL"),
          use_env_ref: true,
          url: .url_override,
          dest: ("/opt/libscript_cache/" + .name + "/" + $fn),
          sha256: (if ($sha | is_valid_sha256) then $sha else "" end),
          valid_sha256: ($sha | is_valid_sha256),
          category: .role
        }
    ]
    # 2. Bundle entries (offline_bundle.linux.json or platform-filtered offline_bundle.json)
    + (
      if $bnd != null then
        (if $target_arch == "arm64" then ($bnd.platforms["linux-arm64"] // {}) else ($bnd.platforms["linux-x64"] // {}) end) as $plat_ovr
        | [
            # Runtimes
            (($bnd.runtimes // {} | to_entries)[] |
              (.key) as $rk
              | ($plat_ovr.runtimes[$rk] // .value) as $rv
              | select((($rv.url // "") | length) > 0 and ((($rv.url // "") | is_windows_only_url) | not))
              | (($rv.sha256 // $bnd.checksums[$rv.filename] // $cs_db[$rv.url] // "") | ascii_downcase) as $sha
              | {
                  owner: ($rv.name // $rk),
                  owner_role: "language_runtime",
                  env_var: ((($rv.name // $rk) | to_env_prefix) + "_URL"),
                  use_env_ref: false,
                  url: $rv.url,
                  dest: ("/opt/libscript_cache/" + ($rv.name // $rk) + "/" + ($rv.filename // clean_filename($rv.url))),
                  sha256: (if ($sha | is_valid_sha256) then $sha else "" end),
                  valid_sha256: ($sha | is_valid_sha256),
                  category: "language_runtime"
                }
            ),
            # Databases
            (($bnd.databases // {} | to_entries)[] |
              (.key) as $dk
              | ($plat_ovr.databases[$dk] // .value) as $dv
              | select((($dv.url // "") | length) > 0 and ((($dv.url // "") | is_windows_only_url) | not))
              | (($dv.sha256 // $bnd.checksums[$dv.filename] // $cs_db[$dv.url] // "") | ascii_downcase) as $sha
              | {
                  owner: ($dv.name // $dk),
                  owner_role: "backing_service",
                  env_var: ((($dv.name // $dk) | to_env_prefix) + "_URL"),
                  use_env_ref: false,
                  url: $dv.url,
                  dest: ("/opt/libscript_cache/" + ($dv.name // $dk) + "/" + ($dv.filename // clean_filename($dv.url))),
                  sha256: (if ($sha | is_valid_sha256) then $sha else "" end),
                  valid_sha256: ($sha | is_valid_sha256),
                  category: "backing_service"
                }
            ),
            # Webservers
            (($bnd.webservers // {} | to_entries)[] |
              (.key) as $wk
              | ($plat_ovr.webservers[$wk] // .value) as $wv
              | select((($wv.url // "") | length) > 0 and ((($wv.url // "") | is_windows_only_url) | not))
              | (($wv.sha256 // $bnd.checksums[$wv.filename] // $cs_db[$wv.url] // "") | ascii_downcase) as $sha
              | {
                  owner: ($wv.name // $wk),
                  owner_role: "proxy_service",
                  env_var: ((($wv.name // $wk) | to_env_prefix) + "_URL"),
                  use_env_ref: false,
                  url: $wv.url,
                  dest: ("/opt/libscript_cache/" + ($wv.name // $wk) + "/" + ($wv.filename // clean_filename($wv.url))),
                  sha256: (if ($sha | is_valid_sha256) then $sha else "" end),
                  valid_sha256: ($sha | is_valid_sha256),
                  category: "proxy_service"
                }
            ),
            # Python wheels
            (($bnd.wheels.packages // [])[] |
              select(((.url // "") | length) > 0)
              | ((.sha256 // $bnd.checksums[.filename] // $cs_db[.url] // "") | ascii_downcase) as $sha
              | {
                  owner: "python",
                  owner_role: "language_runtime",
                  env_var: "",
                  use_env_ref: false,
                  url: .url,
                  dest: ("/opt/libscript_cache/wheels/" + (.filename // clean_filename(.url))),
                  sha256: (if ($sha | is_valid_sha256) then $sha else "" end),
                  valid_sha256: ($sha | is_valid_sha256),
                  category: "wheels"
                }
            ),
            # NPM packages
            (($bnd.npm.packages // [])[] |
              select(((.url // "") | length) > 0)
              | ((.sha256 // $cs_db[.url] // "") | ascii_downcase) as $sha
              | {
                  owner: "nodejs",
                  owner_role: "language_runtime",
                  env_var: "",
                  use_env_ref: false,
                  url: .url,
                  dest: ("/opt/libscript_cache/npm/" + (.filename // clean_filename(.url))),
                  sha256: (if ($sha | is_valid_sha256) then $sha else "" end),
                  valid_sha256: ($sha | is_valid_sha256),
                  category: "npm"
                }
            ),
            # Codebase archive + demo_content
            (if (($bnd.codebase.archive_url // "") | length) > 0 then
              (($bnd.codebase.archive_sha256 // $bnd.checksums[$bnd.codebase.archive_filename] // $cs_db[$bnd.codebase.archive_url] // "") | ascii_downcase) as $sha
              | {
                  owner: $base.app_id,
                  owner_role: "custom_daemon",
                  env_var: "",
                  use_env_ref: false,
                  url: $bnd.codebase.archive_url,
                  dest: ("/opt/libscript_cache/codebase/" + ($bnd.codebase.archive_filename // clean_filename($bnd.codebase.archive_url))),
                  sha256: (if ($sha | is_valid_sha256) then $sha else "" end),
                  valid_sha256: ($sha | is_valid_sha256),
                  category: "codebase"
                }
            else empty end),
            (($bnd.codebase.demo_content // [])[] |
              select(((.url // "") | length) > 0)
              | ((.sha256 // $bnd.checksums[.filename] // $cs_db[.url] // "") | ascii_downcase) as $sha
              | {
                  owner: $base.app_id,
                  owner_role: "custom_daemon",
                  env_var: "",
                  use_env_ref: false,
                  url: .url,
                  dest: ("/opt/libscript_cache/codebase/" + (.filename // clean_filename(.url))),
                  sha256: (if ($sha | is_valid_sha256) then $sha else "" end),
                  valid_sha256: ($sha | is_valid_sha256),
                  category: "codebase"
                }
            )
          ]
      else [] end
    )
  ) as $explicit_and_bundle_adds

| ($explicit_and_bundle_adds | map(.owner) | unique) as $covered_add_owners

# 3. Catalog + _lib/checksums.txt fallback for any remaining component without an explicit/bundle ADD
| (
    $explicit_and_bundle_adds + [
      $dedup_comps[]
      | .name as $nm
      | select((($covered_add_owners | index($nm)) == null) and ($cat_comps[$nm] != null))
      | ($cat_comps[.name]) as $ce
      | (($ce.version_map[.version] // (if .version == "latest" or .version == "" then $ce.default_version else (.version | sub("^v"; "")) end))) as $eff_ver
      | (if $target_arch == "arm64" and (($ce.url_arm64 // "") != "") then $ce.url_arm64 else $ce.url_x64 end | gsub("\\{VERSION\\}"; $eff_ver)) as $resolved_url
      | (if $target_arch == "arm64" and (($ce.filename_arm64 // "") != "") then $ce.filename_arm64 else $ce.filename_x64 end | gsub("\\{VERSION\\}"; $eff_ver)) as $resolved_fn
      | (($ce.checksums[$resolved_fn] // $cs_db[$resolved_url] // "") | ascii_downcase) as $sha
      | {
          owner: .name,
          owner_role: .role,
          env_var: (.env_prefix + "_URL"),
          use_env_ref: false,
          url: $resolved_url,
          dest: ("/opt/libscript_cache/" + .name + "/" + $resolved_fn),
          sha256: (if ($sha | is_valid_sha256) then $sha else "" end),
          valid_sha256: ($sha | is_valid_sha256),
          category: .role
        }
    ]
  ) as $raw_adds

# Deduplicate ADD entries by destination path and filter to active components / shared bundles
| ($dedup_comps | map(.name)) as $active_names
| (reduce ($raw_adds[]) as $a (
    { seen: {}, list: [] };
    if .seen[$a.dest] then .
    elif (($a.category == "wheels" or $a.category == "npm" or $a.category == "codebase") or (($active_names | index($a.owner)) != null)) then
      .seen[$a.dest] = true | .list += [$a]
    else . end
  )).list as $final_adds

| {
    app_id: $base.app_id,
    app_title: $base.app_title,
    app_version: $base.app_version,
    is_openedx: $base.is_openedx,
    workload_dir: $base.workload_dir,
    docker_config: $base.docker_config,
    variant_policy: (if ($doc | type) == "object" then ($doc.variant_policy // {}) else {} end),
    components: $dedup_comps,
    services: $all_services,
    add_entries: $final_adds
  }
