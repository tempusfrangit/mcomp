function __mcomp_static_save --description 'snapshot completions for the currently-active version of <cmd>'
    if test (count $argv) -lt 1
        echo "usage: __mcomp_static_save <cmd> [file]     # or pipe fish completions on stdin" >&2
        return 2
    end

    set -l cmd $argv[1]
    set -l src
    test (count $argv) -ge 2; and set src $argv[2]

    set -l key (__mcomp_cache_key $cmd)
    or begin
        echo "mcomp: '$cmd' not on PATH" >&2
        return 1
    end

    set -l cache (__mcomp_cache_path $cmd $key)
    mkdir -p (dirname $cache)

    if test -n "$src"
        test -f $src; or begin
            echo "mcomp: no such file: $src" >&2
            return 1
        end
        cp $src $cache
    else
        command cat >$cache
    end

    echo "saved: $cache"
end
