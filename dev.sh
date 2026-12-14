#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
package_id="org.tenax.netspeed"
package_type="Plasma/Applet"
installed_dir="$HOME/.local/share/plasma/plasmoids/$package_id"

usage() {
    cat <<'USAGE'
Usage: ./dev.sh <command>

Commands:
  doctor     Check the tools this widget needs.
  sample     Print one sample, exactly as the widget reads it.
  test       Run the QML unit tests for contents/js/rate.js (offscreen).
  validate   Non-destructive package and QML lint checks.
  install    Install the plasmoid for the current user and reload Plasma Shell.
  upgrade    Upgrade the installed plasmoid and reload Plasma Shell.
  reinstall  Remove, install, and reload Plasma Shell.
  remove     Remove the plasmoid package.
  reload     Restart Plasma Shell without logging out.
  status     Show the installed package and whether source and install differ.

Typical loop while editing:
  ./dev.sh test && ./dev.sh upgrade

After adding the widget to the panel once, ./dev.sh upgrade reloads Plasma
Shell so QML/metadata changes are visible without logging out.
USAGE
}

have() {
    command -v "$1" >/dev/null 2>&1
}

require_command() {
    if ! have "$1"; then
        printf 'Missing required command: %s\n' "$1" >&2
        exit 127
    fi
}

qml_sources() {
    find "$script_dir/contents" \( -name '*.qml' -o -name '*.js' \) -type f | sort
}

lint() {
    local sources config_keys
    mapfile -t sources < <(qml_sources)
    # Keys declared in contents/config/main.xml: KConfigPropertyMap is dynamic, so
    # qmllint cannot know them. A name that is not declared still fails the check.
    config_keys=$(sed -n 's/.*<entry name="\([^"]*\)".*/\1/p' "$script_dir/contents/config/main.xml" | paste -sd'|' -)
    # i18n and friends are injected at runtime by the shell, so every call site
    # is an unqualified access by design: drop those lines only, so a typo in a
    # property or id name still fails the check.
    /usr/lib/qt6/bin/qmllint -I /usr/lib/qt6/qml "${sources[@]}" 2>&1 | awk -v keys="$config_keys" '
        BEGIN { declaredCount = split(keys, declared, "|") }
        function declaredKey(name,   i) {
            for (i = 1; i <= declaredCount; ++i) {
                if (declared[i] == name) {
                    return 1
                }
            }
            return 0
        }
        /^(Warning|Error):/ {
            warning = $0
            getline source
            if (warning ~ /Unqualified access \[unqualified\]$/ && source ~ /i18n[cndp]*\(/) {
                next
            }
            if (warning ~ /KConfigPropertyMap/) {
                candidate = warning
                sub(/^.*Member "/, "", candidate)
                sub(/".*$/, "", candidate)
                if (declaredKey(candidate)) {
                    next
                }
            }
            print warning
        }
    '
}

run_tests() {
    QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input "$script_dir/contents/tests"
}

reload_plasma() {
    if systemctl --user list-unit-files plasma-plasmashell.service >/dev/null 2>&1; then
        systemctl --user restart plasma-plasmashell.service
        return
    fi
    kquitapp6 plasmashell || true
    kstart plasmashell
}

case "${1:-}" in
    doctor)
        require_command kpackagetool6
        require_command jq
        printf 'plasmashell: %s\n' "$(plasmashell --version 2>/dev/null || echo unknown)"
        printf 'kpackagetool6: %s\n' "$(command -v kpackagetool6)"
        printf 'qmllint: %s\n' "$(/usr/lib/qt6/bin/qmllint --version 2>&1 | head -1)"
        printf 'qmltestrunner: %s\n' "$(command -v /usr/lib/qt6/bin/qmltestrunner)"
        printf 'helper executable: %s\n' "$([ -x "$script_dir/contents/scripts/net-speed-sample" ] && echo yes || echo no)"
        ;;
    sample)
        "$script_dir/contents/scripts/net-speed-sample"
        ;;
    test)
        run_tests
        ;;
    validate)
        bash -n "$script_dir/contents/scripts/net-speed-sample"
        jq -e '.KPlugin.Id == "org.tenax.netspeed"' "$script_dir/metadata.json" >/dev/null
        bash -n "$script_dir/dev.sh"
        lint
        run_tests
        packageroot="$(mktemp -d)"
        trap 'rm -rf "$packageroot"' EXIT
        kpackagetool6 --type "$package_type" --packageroot "$packageroot" --install "$script_dir" >/dev/null
        rm -rf "$packageroot"
        trap - EXIT
        printf 'validate: ok\n'
        ;;
    install)
        require_command kpackagetool6
        kpackagetool6 --type "$package_type" --install "$script_dir"
        reload_plasma
        ;;
    upgrade)
        require_command kpackagetool6
        kpackagetool6 --type "$package_type" --upgrade "$script_dir"
        reload_plasma
        ;;
    reinstall)
        require_command kpackagetool6
        kpackagetool6 --type "$package_type" --remove "$package_id" || true
        kpackagetool6 --type "$package_type" --install "$script_dir"
        reload_plasma
        ;;
    remove)
        require_command kpackagetool6
        kpackagetool6 --type "$package_type" --remove "$package_id"
        ;;
    reload)
        reload_plasma
        ;;
    status)
        if [ -d "$installed_dir" ]; then
            printf 'installed: %s\n' "$installed_dir"
            diff -rq "$script_dir/contents" "$installed_dir/contents" || true
        else
            printf 'not installed\n'
        fi
        ;;
    *)
        usage
        exit 1
        ;;
esac
