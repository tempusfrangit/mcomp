function __mcomp_chezmoi_add --description 'if sync.chezmoi=true and chezmoi is on PATH, chezmoi-add each $argv path'
    set -l enabled (__mcomp_py cfg-get sync.chezmoi 2>/dev/null)
    test "$enabled" = true; or return 0
    command -q chezmoi; or return 0
    for p in $argv
        test -e $p; or continue
        chezmoi add --quiet $p 2>/dev/null
    end
end
