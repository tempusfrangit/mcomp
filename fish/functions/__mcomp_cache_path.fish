function __mcomp_cache_path --description 'path to the cache file for <cmd> <key>'
    set -l cmd $argv[1]
    set -l key $argv[2]
    set -l base $__mcomp_cache
    test -z "$base"; and set base $HOME/.cache/mcomp/fish
    echo $base/$cmd/$key.fish
end
