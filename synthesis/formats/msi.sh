#!/bin/sh
# ## Overview
# Implements packaging logic for the 'msi' format.
# 
# ## Usage
# This script is called by the packaging system and should not be executed manually.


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
  _ls_src_this="${THIS_FILE:-}"; _ls_src_dir="${SCRIPT_DIR:-}"
  SCRIPT_NAME="$LIBSCRIPT_ROOT_DIR/synthesis/formats/_common_installer_args.sh"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
  unset SCRIPT_NAME || true
  [ -n "${_ls_src_this:-}" ] && THIS_FILE="$_ls_src_this"
  [ -n "${_ls_src_dir:-}" ] && SCRIPT_DIR="$_ls_src_dir"
      wxs_file="${OUT_FILE}.wxs"
      exec 3>&1
      exec 1> "$wxs_file"

      cat << EOF2
<?xml version="1.0" encoding="UTF-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="$PRODUCT_CODE" Name="$APP_NAME" Language="1033" Version="$APP_VERSION" Manufacturer="$APP_PUBLISHER" UpgradeCode="$UPGRADE_CODE">
    <Package InstallerVersion="200" Compressed="yes" InstallScope="${install_scope:-perMachine}" Description="$WELCOME_TEXT" />
    <Media Id="1" Cabinet="media1.cab" EmbedCab="yes" />
EOF2
      if [ -n "$ICON_PATH" ]; then
        printf '%s\n' "    <Icon Id=\"AppIcon.ico\" SourceFile=\"$ICON_PATH\"/>"
        printf '%s\n' "    <Property Id=\"ARPPRODUCTICON\" Value=\"AppIcon.ico\" />"
      fi
      if [ -n "$APP_URL" ]; then
        printf '%s\n' "    <Property Id=\"ARPURLINFOABOUT\" Value=\"$APP_URL\" />"
      fi

      deps_list=""
      if [ $# -gt 0 ]; then
        while [ $# -gt 0 ]; do
          deps_list="$deps_list $1 ${2:-latest}"
          if [ "${2:-}" != "" ]; then shift 2; else shift; fi
        done
      elif [ -f "libscript.json" ] && command -v jq >/dev/null 2>&1; then
        deps_list=$("${LIBSCRIPT_ROOT_DIR:-.}/engine/solver/resolve_stack.sh" "libscript.json" 2>/dev/null | jq -r '.selected[] | "\(.name) \(.version // "latest")"' 2>/dev/null | tr '\n' ' ')
      else
        deps_list=$(find_components | sort | awk '{printf "%s latest ", $1}')
      fi

      # Emit companion WinGet Configuration DSC (.configuration.dsc.yaml & .winget) when distro variant is selected
      # shellcheck disable=SC2086
      "${LIBSCRIPT_ROOT_DIR}/synthesis/msi/emit_winget_dsc.sh" --out "$OUT_FILE" --app-name "$APP_NAME" --app-version "$APP_VERSION" $deps_list >/dev/null 2>&1 || true

      printf '%s\n' "    <Directory Id=\"TARGETDIR\" Name=\"SourceDir\">"
      printf '%s\n' "      <Directory Id=\"ProgramFilesFolder\">"
      printf '%s\n' "        <Directory Id=\"INSTALLFOLDER\" Name=\"$APP_NAME\" />"
      printf '%s\n' '      </Directory>'
      printf '%s\n' '    </Directory>'

# shellcheck disable=SC2086
      set -- $deps_list
      while [ $# -gt 0 ]; do
        pkg=$1; ver=$2; shift 2
        {
          printf '%s\n' "Function CheckPorts_$pkg()"
          printf '%s\n' "  Session.Property(\"VALID_$pkg\") = \"1\""
          printf '%s\n' '  Dim shell, exec, port'
          printf '%s\n' "  Set shell = CreateObject(\"WScript.Shell\")"
        } > "validate_${pkg}.vbs"

        schema_file=$(find "$LIBSCRIPT_ROOT_DIR/_lib" -name "vars.schema.json" | grep "/$pkg/" | head -n 1)
        if [ -f "$schema_file" ]; then
          vars_json=$(jq -r '.properties | to_entries[] | select(.key | startswith("LIBSCRIPT_GLOBAL_") | not) | .key' "$schema_file")
          if [ -n "$vars_json" ]; then
            for varname in $vars_json; do
              if case "$varname" in *"_PORT"*) true;; *) false;; esac; then
                {
                  printf '%s\n' "  port = Session.Property(\"PROP_${pkg}_${varname}\")"
                  printf '%s\n' "  If port <> \"\" Then"
                  printf '%s\n' "    Set exec = shell.Exec(\"cmd.exe /c netstat -an | findstr /R /C:"":\" & port & \" .*LISTENING\"\"\")"
                  printf '%s\n' '    exec.StdOut.ReadAll()'
                  printf '%s\n' '    If exec.ExitCode = 0 Then'
                  printf '%s\n' "      MsgBox \"Port \" & port & \" is already in use.\", 16, \"Validation Error\""
                  printf '%s\n' "      Session.Property(\"VALID_$pkg\") = \"0\""
                  printf '%s\n' '    End If'
                  printf '%s\n' '  End If'
                } >> "validate_${pkg}.vbs"
              fi
            done
          fi
        fi
        printf '%s\n' "End Function" >> "validate_${pkg}.vbs"
        printf '%s\n' "    <Binary Id=\"Bin_Val_$pkg\" SourceFile=\"validate_${pkg}.vbs\" />"
        printf '%s\n' "    <CustomAction Id=\"CA_Val_$pkg\" BinaryKey=\"Bin_Val_$pkg\" VBScriptCall=\"CheckPorts_$pkg\" Return=\"check\" />"
      done

      # Features
# shellcheck disable=SC2086
      set -- $deps_list
      while [ $# -gt 0 ]; do
        pkg=$1; ver=$2; shift 2
        printf '%s\n' "    <Feature Id=\"Feature_$pkg\" Title=\"Install $pkg\" Level=\"1\">"
        printf '%s\n' "      <ComponentGroupRef Id=\"ProductComponents\" />"
        printf '%s\n' '    </Feature>'
      done

      # UI Generation
      printf '%s\n' "    <UI Id=\"CustomUI\">"
      printf '%s\n' "      <Property Id=\"DefaultUIFont\" Value=\"WixUI_Font_Normal\" />"

      printf '%s\n' "      <Dialog Id=\"Dlg_Features\" Width=\"370\" Height=\"270\" Title=\"Select Components\">"
      printf '%s\n' "        <Control Id=\"Lbl_Select\" Type=\"Text\" X=\"20\" Y=\"10\" Width=\"330\" Height=\"15\" Text=\"Select the components you want to install:\" />"
      y=30
# shellcheck disable=SC2086
      set -- $deps_list
      while [ $# -gt 0 ]; do
        pkg=$1; ver=$2; shift 2
        printf '%s\n' "        <Control Id=\"Chk_$pkg\" Type=\"CheckBox\" X=\"20\" Y=\"${y}\" Width=\"330\" Height=\"15\" Property=\"INSTALL_$pkg\" CheckBoxValue=\"1\" Text=\"Install $pkg\" />"
        y=$((y + 20))
      done
      printf '%s\n' "        <Control Id=\"Next\" Type=\"PushButton\" X=\"236\" Y=\"243\" Width=\"56\" Height=\"17\" Default=\"yes\" Text=\"Next\">"
      printf '%s\n' "          <Publish Event=\"EndDialog\" Value=\"Return\">1</Publish>"
      printf '%s\n' '        </Control>'
      printf '%s\n' '      </Dialog>'

# shellcheck disable=SC2086
      set -- $deps_list
      while [ $# -gt 0 ]; do
        pkg=$1; ver=$2; shift 2
        printf '%s\n' "      <Property Id=\"INSTALL_$pkg\" Value=\"1\" Secure=\"yes\" />"
      done

# shellcheck disable=SC2086
      set -- $deps_list
      export has_custom_ui=0
      dialogs=""
      while [ $# -gt 0 ]; do
        pkg=$1; ver=$2; shift 2
        schema_file=$(find "$LIBSCRIPT_ROOT_DIR/_lib" -name "vars.schema.json" | grep "/$pkg/" | head -n 1)
        if [ -f "$schema_file" ]; then
          vars_json=$(jq -c '.properties | to_entries[] | select(.key | startswith("LIBSCRIPT_GLOBAL_") | not) | {key: .key, desc: (.value.description // .key), def: (.value.default // "")}' "$schema_file")
          if [ -n "$vars_json" ]; then
            export has_custom_ui=1
            printf '%s\n' "      <Dialog Id=\"Dlg_${pkg}\" Width=\"370\" Height=\"270\" Title=\"Configuration for ${pkg}\">"
            y=20
            printf '%s\n' "$vars_json" | while read -r item; do
              varname=$(printf '%s\n' "$item" | jq -r '.key')
              desc=$(printf '%s\n' "$item" | jq -r '.desc')
              defval=$(printf '%s\n' "$item" | jq -r '.def')

              if [ $y -gt 220 ]; then break; fi

              printf '%s\n' "        <Control Id=\"Lbl_${varname}\" Type=\"Text\" X=\"20\" Y=\"${y}\" Width=\"330\" Height=\"15\" Text=\"${desc}:\" />"
              y=$((y + 15))
              if case "$varname" in *"_PASSWORD"*) true;; *) false;; esac; then
                printf '%s\n' "        <Control Id=\"Txt_${varname}\" Type=\"Edit\" X=\"20\" Y=\"${y}\" Width=\"330\" Height=\"18\" Property=\"PROP_${pkg}_${varname}\" Password=\"yes\" />"
              else
                printf '%s\n' "        <Control Id=\"Txt_${varname}\" Type=\"Edit\" X=\"20\" Y=\"${y}\" Width=\"330\" Height=\"18\" Property=\"PROP_${pkg}_${varname}\" />"
              fi
              y=$((y + 20))
            done
            printf '%s\n' "        <Control Id=\"Next\" Type=\"PushButton\" X=\"236\" Y=\"243\" Width=\"56\" Height=\"17\" Default=\"yes\" Text=\"Next\">"
            printf '%s\n' "          <Publish Event=\"DoAction\" Value=\"CA_Val_$pkg\">1</Publish>"
            printf '%s\n' "          <Publish Event=\"EndDialog\" Value=\"Return\"><![CDATA[VALID_$pkg=\"1\"]]></Publish>"
            printf '%s\n' '        </Control>'
            printf '%s\n' '      </Dialog>'

            printf '%s\n' "$vars_json" | while read -r item; do
              varname=$(printf '%s\n' "$item" | jq -r '.key')
              defval=$(printf '%s\n' "$item" | jq -r '.def')
              printf '%s\n' "    <Property Id=\"PROP_${pkg}_${varname}\" Value=\"${defval}\" Secure=\"yes\" />"
            done

            dialogs="$dialogs Dlg_${pkg}"
          fi
        fi
      done

      # MSI Uninstaller Confirmations
# shellcheck disable=SC2086
      set -- $deps_list
      while [ $# -gt 0 ]; do
        pkg=$1; ver=$2; shift 2
        printf '%s\n' "      <Dialog Id=\"Dlg_Uninst_${pkg}\" Width=\"370\" Height=\"270\" Title=\"Uninstall $pkg\">"
        printf '%s\n' "        <Control Id=\"Msg\" Type=\"Text\" X=\"20\" Y=\"20\" Width=\"330\" Height=\"30\" Text=\"Do you want to completely remove the Data Directory and all records for $pkg?\" />"
        printf '%s\n' "        <Control Id=\"YesBtn\" Type=\"PushButton\" X=\"100\" Y=\"100\" Width=\"56\" Height=\"17\" Text=\"Yes\">"
        printf '%s\n' "          <Publish Property=\"PURGE_$pkg\" Value=\"--purge-data\">1</Publish>"
        printf '%s\n' "          <Publish Event=\"EndDialog\" Value=\"Return\">1</Publish>"
        printf '%s\n' '        </Control>'
        printf '%s\n' "        <Control Id=\"NoBtn\" Type=\"PushButton\" X=\"170\" Y=\"100\" Width=\"56\" Height=\"17\" Default=\"yes\" Text=\"No\">"
        printf '%s\n' "          <Publish Property=\"PURGE_$pkg\" Value=\"\">1</Publish>"
        printf '%s\n' "          <Publish Event=\"EndDialog\" Value=\"Return\">1</Publish>"
        printf '%s\n' '        </Control>'
        printf '%s\n' '      </Dialog>'
        printf '%s\n' "      <Property Id=\"PURGE_$pkg\" Value=\"\" Secure=\"yes\" />"
        dialogs="$dialogs Dlg_Uninst_${pkg}"
      done

      printf '%s\n' "      <Dialog Id=\"Dlg_Action\" Width=\"370\" Height=\"270\" Title=\"Action\">"
      printf '%s\n' "        <Control Id=\"Grp\" Type=\"RadioButtonGroup\" Property=\"ACTION_CHOICE\" X=\"20\" Y=\"20\" Width=\"330\" Height=\"200\">"
      printf '%s\n' "          <RadioButtonGroup Property=\"ACTION_CHOICE\">"
      printf '%s\n' "            <RadioButton Value=\"install\" X=\"0\" Y=\"0\" Width=\"330\" Height=\"15\" Text=\"Install locally now\" />"
      printf '%s\n' "            <RadioButton Value=\"docker\" X=\"0\" Y=\"20\" Width=\"330\" Height=\"15\" Text=\"Dockerfile\" />"
      printf '%s\n' "            <RadioButton Value=\"docker_compose\" X=\"0\" Y=\"40\" Width=\"330\" Height=\"15\" Text=\"Dockerfiles + docker-compose\" />"
      printf '%s\n' "            <RadioButton Value=\"msi\" X=\"0\" Y=\"60\" Width=\"330\" Height=\"15\" Text=\".msi installer\" />"
      printf '%s\n' "            <RadioButton Value=\"innosetup\" X=\"0\" Y=\"80\" Width=\"330\" Height=\"15\" Text=\".exe (InnoSetup)\" />"
      printf '%s\n' "            <RadioButton Value=\"nsis\" X=\"0\" Y=\"100\" Width=\"330\" Height=\"15\" Text=\".exe (NSIS)\" />"
      printf '%s\n' "            <RadioButton Value=\"deb\" X=\"0\" Y=\"120\" Width=\"330\" Height=\"15\" Text=\".deb package\" />"
      printf '%s\n' "            <RadioButton Value=\"rpm\" X=\"0\" Y=\"140\" Width=\"330\" Height=\"15\" Text=\".rpm package\" />"
      printf '%s\n' '          </RadioButtonGroup>'
      printf '%s\n' '        </Control>'
      printf '%s\n' "        <Control Id=\"Next\" Type=\"PushButton\" X=\"236\" Y=\"243\" Width=\"56\" Height=\"17\" Default=\"yes\" Text=\"Next\">"
      printf '%s\n' "          <Publish Event=\"EndDialog\" Value=\"Return\">1</Publish>"
      printf '%s\n' '        </Control>'
      printf '%s\n' '      </Dialog>'
      printf '%s\n' "      <Property Id=\"ACTION_CHOICE\" Value=\"install\" Secure=\"yes\" />"
      printf '%s\n' "      <Dialog Id=\"Dlg_Options\" Width=\"370\" Height=\"270\" Title=\"Options &amp; OS Targets\">"
      printf '%s\n' "        <Control Id=\"Chk_Offline\" Type=\"CheckBox\" X=\"20\" Y=\"20\" Width=\"330\" Height=\"15\" Property=\"OPT_OFFLINE\" CheckBoxValue=\"1\" Text=\"Enable --offline mode\" />"
      printf '%s\n' "        <Control Id=\"Chk_Win\" Type=\"CheckBox\" X=\"20\" Y=\"40\" Width=\"330\" Height=\"15\" Property=\"OPT_WIN\" CheckBoxValue=\"1\" Text=\"Target: Windows\" />"
      printf '%s\n' "        <Control Id=\"Chk_DOS\" Type=\"CheckBox\" X=\"20\" Y=\"60\" Width=\"330\" Height=\"15\" Property=\"OPT_DOS\" CheckBoxValue=\"1\" Text=\"Target: DOS\" />"
      printf '%s\n' "        <Control Id=\"Chk_Linux\" Type=\"CheckBox\" X=\"20\" Y=\"80\" Width=\"330\" Height=\"15\" Property=\"OPT_LINUX\" CheckBoxValue=\"1\" Text=\"Target: Linux\" />"
      printf '%s\n' "        <Control Id=\"Chk_Mac\" Type=\"CheckBox\" X=\"20\" Y=\"100\" Width=\"330\" Height=\"15\" Property=\"OPT_MAC\" CheckBoxValue=\"1\" Text=\"Target: macOS\" />"
      printf '%s\n' "        <Control Id=\"Chk_BSD\" Type=\"CheckBox\" X=\"20\" Y=\"120\" Width=\"330\" Height=\"15\" Property=\"OPT_BSD\" CheckBoxValue=\"1\" Text=\"Target: BSD\" />"
      printf '%s\n' "        <Control Id=\"Next\" Type=\"PushButton\" X=\"236\" Y=\"243\" Width=\"56\" Height=\"17\" Default=\"yes\" Text=\"Next\">"
      printf '%s\n' "          <Publish Event=\"EndDialog\" Value=\"Return\">1</Publish>"
      printf '%s\n' '        </Control>'
      printf '%s\n' '      </Dialog>'
      printf '%s\n' "      <Property Id=\"OPT_OFFLINE\" Value=\"0\" Secure=\"yes\" />"
      printf '%s\n' "      <Property Id=\"OPT_WIN\" Value=\"1\" Secure=\"yes\" />"
      printf '%s\n' "      <Property Id=\"OPT_DOS\" Value=\"0\" Secure=\"yes\" />"
      printf '%s\n' "      <Property Id=\"OPT_LINUX\" Value=\"1\" Secure=\"yes\" />"
      printf '%s\n' "      <Property Id=\"OPT_MAC\" Value=\"0\" Secure=\"yes\" />"
      printf '%s\n' "      <Property Id=\"OPT_BSD\" Value=\"0\" Secure=\"yes\" />"
      printf '%s\n' '      <InstallUISequence>'
      printf '%s\n' "        <Show Dialog=\"Dlg_Features\" After=\"CostFinalize\">NOT Installed</Show>"
      last_dlg='Dlg_Features'
# shellcheck disable=SC2086
      set -- $deps_list
      while [ $# -gt 0 ]; do
        pkg=$1; ver=$2; shift 2
        has_dlg=0
        for d in $dialogs; do
          if [ "$d" = "Dlg_${pkg}" ]; then has_dlg=1; break; fi
        done
        if [ "$has_dlg" = "1" ]; then
          printf '%s\n' "        <Show Dialog=\"Dlg_${pkg}\" After=\"$last_dlg\"><![CDATA[NOT Installed AND INSTALL_$pkg=\"1\"]]></Show>"
          last_dlg="Dlg_${pkg}"
        fi
      done

      printf '%s\n' "        <Show Dialog=\"Dlg_Action\" After=\"$last_dlg\">NOT Installed</Show>"
      printf '%s\n' "        <Show Dialog=\"Dlg_Options\" After=\"Dlg_Action\">NOT Installed</Show>"
      # UI sequence for uninstall
      last_uninst_dlg='CostFinalize'
# shellcheck disable=SC2086
      set -- $deps_list
      while [ $# -gt 0 ]; do
        pkg=$1; ver=$2; shift 2
        printf '%s\n' "        <Show Dialog=\"Dlg_Uninst_${pkg}\" After=\"$last_uninst_dlg\">REMOVE=\"ALL\"</Show>"
        last_uninst_dlg="Dlg_Uninst_${pkg}"
      done
      printf '%s\n' '      </InstallUISequence>'
      printf '%s\n' '    </UI>'

      # Install Actions
# shellcheck disable=SC2086
      set -- $deps_list
      while [ $# -gt 0 ]; do
        pkg=$1; ver=$2; shift 2
        if [ "$OFFLINE" = "1" ]; then
          run_params="/c \"[INSTALLFOLDER]libscript.cmd\" install-service $pkg $ver"
        else
          run_params="/c libscript.cmd install-service $pkg $ver"
        fi
        schema_file=$(find "$LIBSCRIPT_ROOT_DIR/_lib" -name "vars.schema.json" | grep "/$pkg/" | head -n 1)
        if [ -f "$schema_file" ]; then
          vars_json=$(jq -r '.properties | to_entries[] | select(.key | startswith("LIBSCRIPT_GLOBAL_") | not) | .key' "$schema_file")
          if [ -n "$vars_json" ]; then
            append_params=$(printf '%s\n' "$vars_json" | awk -v pkg="$pkg" '{printf " --%s=\"[PROP_%s_%s]\"", $1, pkg, $1}')
            run_params="$run_params$append_params"
          fi
        fi
        printf '%s\n' "    <CustomAction Id=\"Install$pkg\" Directory=\"INSTALLFOLDER\" ExeCommand=\"cmd.exe $run_params\" Execute=\"deferred\" Return=\"check\" Impersonate=\"no\" />"

        # Uninstall Actions
        if [ "$OFFLINE" = "1" ]; then
          printf '%s\n' "    <CustomAction Id=\"Uninstall$pkg\" Directory=\"INSTALLFOLDER\" ExeCommand=\"cmd.exe /c \"\"\"[INSTALLFOLDER]libscript.cmd\"\"\" uninstall $pkg [PURGE_$pkg] --service-name [PROP_${pkg}_$(printf '%s\n' "$pkg" | tr \"a-z\" \"A-Z\")_SERVICE_NAME]\" Execute=\"deferred\" Return=\"check\" Impersonate=\"no\" />"
        else
          printf '%s\n' "    <CustomAction Id=\"Uninstall$pkg\" Directory=\"INSTALLFOLDER\" ExeCommand=\"cmd.exe /c libscript.cmd uninstall $pkg [PURGE_$pkg] --service-name [PROP_${pkg}_$(printf '%s\n' "$pkg" | tr \"a-z\" \"A-Z\")_SERVICE_NAME]\" Execute=\"deferred\" Return=\"check\" Impersonate=\"no\" />"
        fi
      done

      {
        printf '%s\n' 'Function GenerateStack()'
        printf '%s\n' '  Dim shell, cmd, args, action'
        printf '%s\n' "  Set shell = CreateObject(""WScript.Shell"")"
        printf '%s\n' "  action = Session.Property(""ACTION_CHOICE"")"
        printf '%s\n' "  If action = ""install"" Then Exit Function"
        printf '%s\n' "  args = "" """
        printf '%s\n' "  If Session.Property(""OPT_OFFLINE"") = ""1"" Then args = args & ""--offline """
        printf '%s\n' "  If Session.Property(""OPT_WIN"") = ""1"" Then args = args & ""--os-windows """
        printf '%s\n' "  If Session.Property(""OPT_DOS"") = ""1"" Then args = args & ""--os-dos """
        printf '%s\n' "  If Session.Property(""OPT_LINUX"") = ""1"" Then args = args & ""--os-linux """
        printf '%s\n' "  If Session.Property(""OPT_MAC"") = ""1"" Then args = args & ""--os-macos """
        printf '%s\n' "  If Session.Property(""OPT_BSD"") = ""1"" Then args = args & ""--os-bsd """
      } > "generate_stack.vbs"
      if [ "$OFFLINE" = "1" ]; then
        printf '%s\n' "  cmd = ""cmd.exe /c """""" & Session.Property(""INSTALLFOLDER"") & ""libscript.cmd"""""" package-as "" & action" >> "generate_stack.vbs"
      else
        printf '%s\n' "  cmd = ""cmd.exe /c libscript.cmd package-as "" & action" >> "generate_stack.vbs"
      fi
      printf '%s\n' "  cmd = cmd & "" """ >> "generate_stack.vbs"
# shellcheck disable=SC2086
      set -- $deps_list
      while [ $# -gt 0 ]; do
        pkg=$1; ver=$2; shift 2
        printf '%s\n' "  If Session.Property(""INSTALL_$pkg"") = ""1"" Then cmd = cmd & ""$pkg $ver """ >> "generate_stack.vbs"
      done
      {
        printf '%s\n' '  cmd = cmd & args'
        printf '%s\n' '  shell.Run cmd, 0, True'
        printf '%s\n' 'End Function'
      } >> "generate_stack.vbs"
      printf '%s\n' "    <Binary Id=\"Bin_GenStack\" SourceFile=\"generate_stack.vbs\" />"
      printf '%s\n' "    <CustomAction Id=\"CA_GenStack\" BinaryKey=\"Bin_GenStack\" VBScriptCall=\"GenerateStack\" Return=\"ignore\" Impersonate=\"no\" Execute=\"deferred\" />"
      printf '%s\n' '    <InstallExecuteSequence>'
# shellcheck disable=SC2086
      set -- $deps_list
      while [ $# -gt 0 ]; do
        pkg=$1; ver=$2; shift 2
        printf '%s\n' "      <Custom Action=\"Install$pkg\" Before=\"InstallFinalize\"><![CDATA[NOT Installed AND ACTION_CHOICE=\"install\" AND INSTALL_$pkg=\"1\"]]></Custom>"
        printf '%s\n' "      <Custom Action=\"Uninstall$pkg\" Before=\"RemoveFiles\">REMOVE=\"ALL\"</Custom>"
      done
      printf '%s\n' "      <Custom Action=\"CA_GenStack\" Before=\"InstallFinalize\"><![CDATA[NOT Installed AND ACTION_CHOICE<>\"install\"]]></Custom>"
      printf '%s\n' '    </InstallExecuteSequence>'

      printf '%s\n' '  </Product>'
      printf '%s\n' '  <Fragment>'
      printf '%s\n' "    <ComponentGroup Id=\"ProductComponents\" Directory=\"INSTALLFOLDER\">"
      printf '%s\n' '    </ComponentGroup>'
      printf '%s\n' '  </Fragment>'
      printf '%s\n' '</Wix>'

      exec 1>&3 3>&-

      case "${LIBSCRIPT_CLI_VARIANT:-${LIBSCRIPT_VARIANT:-}}" in
        distro*)
          # shellcheck disable=SC2086
          sh "${LIBSCRIPT_ROOT_DIR}/synthesis/msi/emit_winget_dsc.sh" --app-name "$APP_NAME" --app-version "$APP_VERSION" --out-prefix "$OUT_FILE" $deps_list
          ;;
        *)
          if [ -n "${LIBSCRIPT_DISTRO_COMPONENTS:-}" ]; then
            # shellcheck disable=SC2086
            sh "${LIBSCRIPT_ROOT_DIR}/synthesis/msi/emit_winget_dsc.sh" --app-name "$APP_NAME" --app-version "$APP_VERSION" --out-prefix "$OUT_FILE" $deps_list
          fi
          ;;
      esac

      # Ensure msi-rs is available via libscript mechanisms
      if ! command -v candle >/dev/null 2>&1 && ! command -v candle.exe >/dev/null 2>&1 && ! command -v wix >/dev/null 2>&1 && ! command -v wix.exe >/dev/null 2>&1; then
        if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/msi-rs/env.sh" ]; then
          _ls_src_this="${THIS_FILE:-}"; _ls_src_dir="${SCRIPT_DIR:-}"
          SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/msi-rs/env.sh"
          export SCRIPT_NAME
          # shellcheck disable=SC1090,SC1091
          . "${SCRIPT_NAME}" >/dev/null 2>&1 || true
          unset SCRIPT_NAME || true
          [ -n "${_ls_src_this:-}" ] && THIS_FILE="$_ls_src_this"
          [ -n "${_ls_src_dir:-}" ] && SCRIPT_DIR="$_ls_src_dir"
        fi
      fi
      if ! command -v candle >/dev/null 2>&1 && ! command -v candle.exe >/dev/null 2>&1 && ! command -v wix >/dev/null 2>&1 && ! command -v wix.exe >/dev/null 2>&1; then
        if [ -x "${LIBSCRIPT_ROOT_DIR}/libscript.sh" ]; then
          "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install msi-rs v0.0.1 >/dev/null 2>&1 || true
          if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/msi-rs/env.sh" ]; then
            _ls_src_this="${THIS_FILE:-}"; _ls_src_dir="${SCRIPT_DIR:-}"
            SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/msi-rs/env.sh"
            export SCRIPT_NAME
            # shellcheck disable=SC1090,SC1091
            . "${SCRIPT_NAME}" >/dev/null 2>&1 || true
            unset SCRIPT_NAME || true
            [ -n "${_ls_src_this:-}" ] && THIS_FILE="$_ls_src_this"
            [ -n "${_ls_src_dir:-}" ] && SCRIPT_DIR="$_ls_src_dir"
          fi
        fi
      fi

      if command -v candle >/dev/null 2>&1 || command -v candle.exe >/dev/null 2>&1; then
        _candle='candle'
        _light='light'
        command -v candle.exe >/dev/null 2>&1 && _candle="candle.exe"
        command -v light.exe >/dev/null 2>&1 && _light="light.exe"
        "$_candle" -arch x64 -out "${OUT_FILE}.wixobj" "$wxs_file"
        "$_light" -sval -ext WixUIExtension -out "${OUT_FILE}.msi" "${OUT_FILE}.wixobj"
      elif command -v wix.exe >/dev/null 2>&1 || command -v wix >/dev/null 2>&1; then
        _wix='wix'
        command -v wix.exe >/dev/null 2>&1 && _wix="wix.exe"
        "$_wix" build -ext WixToolset.UI.wixext -o "${OUT_FILE}.msi" "$wxs_file"
      elif command -v wixl >/dev/null 2>&1; then
        wixl -o "${OUT_FILE}.msi" "$wxs_file"
      fi
      exit 0
