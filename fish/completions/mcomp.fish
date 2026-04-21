set -l subs add rm remove save list ls clear key path config help
complete -c mcomp -f
complete -c mcomp -n "not __fish_seen_subcommand_from $subs" -a add -d 'register a command'
complete -c mcomp -n "not __fish_seen_subcommand_from $subs" -a rm -d 'unregister a command'
complete -c mcomp -n "not __fish_seen_subcommand_from $subs" -a save -d 'snapshot active-version completions'
complete -c mcomp -n "not __fish_seen_subcommand_from $subs" -a list -d 'list registered commands'
complete -c mcomp -n "not __fish_seen_subcommand_from $subs" -a clear -d 'wipe cache'
complete -c mcomp -n "not __fish_seen_subcommand_from $subs" -a key -d 'debug: active cache key'
complete -c mcomp -n "not __fish_seen_subcommand_from $subs" -a path -d 'debug: active cache file path'
complete -c mcomp -n "not __fish_seen_subcommand_from $subs" -a config -d 'get/set config'
complete -c mcomp -n "not __fish_seen_subcommand_from $subs" -a help -d 'show help'

complete -c mcomp -n "__fish_seen_subcommand_from add" -s s -l strategy -x \
    -a 'native bash-bridge static' -d 'strategy (default: native)'
complete -c mcomp -n "__fish_seen_subcommand_from list ls" -s v -l verbose \
    -d 'show active binary, cache key, cache file, hit/miss'

complete -c mcomp -n "__fish_seen_subcommand_from config; and test (count (commandline -opc)) -eq 2" \
    -a 'get set unset list'
complete -c mcomp -n "__fish_seen_subcommand_from config; and test (count (commandline -opc)) -eq 3" \
    -a 'sync.chezmoi'
