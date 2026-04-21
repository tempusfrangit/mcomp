#!/usr/bin/env bash
# One-shot install into a throwaway HOME and exercise the happy path in both
# shells. Verifies: install, mcomp add/list/config roundtrip, registry/config
# persisted as JSON, per-version cache keys differ when `mise which` differs.
set -eu

here=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export HOME=$T

say() { printf '\n==> %s\n' "$1"; }
fail() { echo "SMOKE FAIL: $1" >&2; exit 1; }

say "install"
"$here/install.sh" --no-zshrc >/dev/null
[[ -f $T/.config/mcomp/registry.json ]] || fail "registry.json missing"
[[ -x $T/.config/mcomp/lib/mcomp.py ]]  || fail "mcomp.py not executable"

say "mcomp add + list (fish)"
fish -c "
set fish_function_path $T/.config/fish/functions \$fish_function_path
source $T/.config/fish/conf.d/mcomp.fish
mcomp add kubectl native 'kubectl completion {shell}'
mcomp add terraform static
mcomp list
" | grep -q kubectl || fail "fish: list missing kubectl"

say "mcomp add (zsh, shared registry)"
zsh -c "
source $T/.config/mcomp/zsh/init.zsh
mcomp list
" | grep -q kubectl || fail "zsh: list missing kubectl (shared registry broken)"

say "per-version cache keys differ"
mkdir -p "$T/bin" "$T/v1/bin" "$T/v2/bin"
printf '#!/usr/bin/env bash\n:\n' > "$T/v1/bin/demotool"
printf '#!/usr/bin/env bash\n:\n' > "$T/v2/bin/demotool"
chmod +x "$T/v1/bin/demotool" "$T/v2/bin/demotool"
cat >"$T/bin/mise" <<'EOF'
#!/usr/bin/env bash
[ "$1" = which ] && [ "$2" = demotool ] && echo "$MISE_ACTIVE_PATH"
EOF
chmod +x "$T/bin/mise"
ln -s "$T/v1/bin/demotool" "$T/bin/demotool"

for shell in fish zsh; do
    if [[ $shell = fish ]]; then
        script="set fish_function_path $T/.config/fish/functions \$fish_function_path
                source $T/.config/fish/conf.d/mcomp.fish
                set -gx PATH $T/bin \$PATH
                set -gx MISE_ACTIVE_PATH $T/v1/bin/demotool
                set k1 (__mcomp_cache_key demotool)
                set -gx MISE_ACTIVE_PATH $T/v2/bin/demotool
                set k2 (__mcomp_cache_key demotool)
                test \$k1 != \$k2; or exit 1
                echo ok"
        fish -c "$script" | grep -q ok || fail "fish: per-version keys did not differ"
    else
        script="source $T/.config/mcomp/zsh/init.zsh
                export PATH=$T/bin:\$PATH
                export MISE_ACTIVE_PATH=$T/v1/bin/demotool
                k1=\$(__mcomp_cache_key demotool)
                export MISE_ACTIVE_PATH=$T/v2/bin/demotool
                k2=\$(__mcomp_cache_key demotool)
                [[ \$k1 != \$k2 ]] || exit 1
                echo ok"
        zsh -c "$script" | grep -q ok || fail "zsh: per-version keys did not differ"
    fi
done

say "config roundtrip"
fish -c "
set fish_function_path $T/.config/fish/functions \$fish_function_path
source $T/.config/fish/conf.d/mcomp.fish
mcomp config set sync.chezmoi true
test (mcomp config get sync.chezmoi) = true
" || fail "fish config roundtrip failed"

echo
echo "SMOKE OK"
