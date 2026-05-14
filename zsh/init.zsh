# mcomp(zsh) bootstrap. Source from ~/.zshrc before compinit (or before the
# framework that calls compinit).
#
# Actions:
#   - Export MCOMP_ROOT and cache/lib env for the functions and python CLI.
#   - Add mcomp function + completion dirs to $fpath.
#   - Autoload every mcomp function. Lazy; no cost until first call.
#   - Run compinit iff nothing else has already run it in this session.

MCOMP_ROOT=${MCOMP_ROOT:-$HOME/.config/mcomp}
export MCOMP_ROOT
export __mcomp_lib=$MCOMP_ROOT/lib
export __mcomp_cache=${XDG_CACHE_HOME:-$HOME/.cache}/mcomp/zsh
export __mcomp_stubdir=$MCOMP_ROOT/zsh/completions

local _mcomp_fn=$MCOMP_ROOT/zsh/functions
local _mcomp_cmp=$MCOMP_ROOT/zsh/completions
mkdir -p "$_mcomp_fn" "$_mcomp_cmp" "$__mcomp_cache" 2>/dev/null

fpath=("$_mcomp_fn" "$_mcomp_cmp" $fpath)

local f
for f in "$_mcomp_fn"/*(N); do
    autoload -Uz "${f:t}"
done

# Run compinit iff no one else has (detected by the _main_complete function).
if (( ! $+functions[_main_complete] )); then
    autoload -Uz compinit
    compinit -u
fi

# Heal any registry entries whose stubs are missing on disk (e.g. added
# from fish when this dir didn't yet exist; deleted by a dotfiles sync).
# Runs AFTER compinit so the initial fpath scan sees existing stubs; heal
# itself re-runs compinit when it writes new ones.
__mcomp_heal

unset _mcomp_fn _mcomp_cmp f
