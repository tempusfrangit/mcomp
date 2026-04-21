function __mcomp_cache_key --description 'hash the currently-active resolved binary for $argv[1]'
    set -l cmd $argv[1]
    set -l bin (command -v -- $cmd 2>/dev/null)
    test -z "$bin"; and return 1

    set -l real
    if command -q mise
        set real (mise which $cmd 2>/dev/null)
    end
    test -z "$real"; and set real (path resolve -- $bin 2>/dev/null)
    test -z "$real"; and set real $bin

    printf '%s' "$real" | shasum -a 256 | string sub -l 16
end
