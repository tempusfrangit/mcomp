function mcomp --description 'manage mise-aware, version-keyed completions'
    set -l sub $argv[1]
    set -l rest
    test (count $argv) -ge 2; and set rest $argv[2..-1]

    switch $sub
        case add
            # Parse `-s`/`--strategy` (default: native). Remainder is <cmd> [generator...].
            set -l strategy native
            set -l positional
            set -l i 1
            set -l n (count $rest)
            set -l parse_err 0
            while test $i -le $n
                set -l a $rest[$i]
                switch $a
                    case '--strategy=*'
                        set strategy (string replace -r '^--strategy=' '' -- $a)
                    case --strategy -s
                        set i (math $i + 1)
                        if test $i -gt $n
                            echo "mcomp: '$a' requires a value" >&2
                            set parse_err 1
                            break
                        end
                        set strategy $rest[$i]
                    case --
                        set i (math $i + 1)
                        while test $i -le $n
                            set -a positional $rest[$i]
                            set i (math $i + 1)
                        end
                        break
                    case '-*'
                        echo "mcomp: unknown flag: $a" >&2
                        set parse_err 1
                        break
                    case '*'
                        set -a positional $a
                end
                set i (math $i + 1)
            end

            if test $parse_err -ne 0; or test (count $positional) -lt 1
                echo "usage: mcomp add [-s|--strategy=<native|bash-bridge|static>] <cmd> [generator...]" >&2
                return 2
            end

            set -l cmd $positional[1]
            set -l gen
            test (count $positional) -ge 2; and set gen $positional[2..-1]

            # Default generator by strategy when none was provided.
            if test (count $gen) -eq 0
                switch $strategy
                    case native
                        set gen $cmd completion '{shell}'
                    case bash-bridge
                        set gen $cmd completion bash
                end
            end

            __mcomp_register $cmd $strategy $gen; or return 1

            # For native, warn if the generator hardcodes a shell name where
            # `{shell}` belongs. A hardcoded `fish` works when added from fish
            # but produces fish syntax for a zsh session, which fails to source.
            # bash-bridge intentionally hardcodes `bash` and is skipped here.
            if test $strategy = native; and test (count $gen) -ge 1
                for tok in (string split ' ' -- (string join ' ' -- $gen))
                    switch $tok
                        case fish zsh bash
                            echo "mcomp: warning: '$tok' is hardcoded in the generator." >&2
                            echo "mcomp: hint: use '{shell}' so a single entry serves both fish and zsh." >&2
                            echo "       e.g. 'mcomp add $cmd $cmd completion {shell}'" >&2
                            break
                    end
                end
            end

            # Sanity-check the generator's first token against PATH so missing
            # command prefixes surface now, not at the next tab-complete.
            if test $strategy != static; and test (count $gen) -ge 1
                set -l head (string split ' ' -- (string replace -a '{shell}' fish -- $gen))[1]
                if test -n "$head"; and not command -q -- $head
                    echo "mcomp: warning: '$head' is not on PATH. Generator will be a no-op at load time." >&2
                    echo "mcomp: hint: generators are full commands. E.g.:" >&2
                    echo "  mcomp add $cmd -s $strategy '$cmd $gen'" >&2
                end
            end
            __mcomp_chezmoi_add (__mcomp_py reg-path)

        case rm remove
            test (count $rest) -eq 1; or begin
                echo "usage: mcomp rm <cmd>" >&2
                return 2
            end
            set -l cmd $rest[1]
            if not __mcomp_py reg-rm $cmd 2>/dev/null
                echo "mcomp: '$cmd' is not registered" >&2
                return 1
            end
            # Stubs in both shells.
            rm -f $HOME/.config/fish/completions/$cmd.fish
            set -l zsh_stubdir $MCOMP_ROOT/zsh/completions
            test -z "$MCOMP_ROOT"; and set zsh_stubdir $HOME/.config/mcomp/zsh/completions
            rm -f $zsh_stubdir/_$cmd
            # Caches in both shells.
            set -l fish_cache $__mcomp_cache
            test -z "$fish_cache"; and set fish_cache $HOME/.cache/mcomp/fish
            rm -rf $fish_cache/$cmd $HOME/.cache/mcomp/zsh/$cmd
            __mcomp_chezmoi_add (__mcomp_py reg-path)
            echo "mcomp: removed $cmd"

        case save
            __mcomp_static_save $rest; or return 1
            set -l k (__mcomp_cache_key $rest[1] 2>/dev/null)
            test -n "$k"; and __mcomp_chezmoi_add (__mcomp_cache_path $rest[1] $k)

        case list ls
            set -l verbose 0
            for a in $rest
                switch $a
                    case -v --verbose
                        set verbose 1
                    case '*'
                        echo "mcomp: unknown arg to list: $a" >&2
                        return 2
                end
            end

            set -l rows (__mcomp_py reg-list 2>/dev/null)
            if test (count $rows) -eq 0
                echo "(empty; use 'mcomp add')"
                return 0
            end

            if test $verbose -eq 0
                printf '%-20s %-12s %s\n' COMMAND STRATEGY GENERATOR
                for row in $rows
                    set -l f (string split \t -- $row)
                    test (count $f) -ge 2; or continue
                    set -l gen ""
                    test (count $f) -ge 3; and set gen $f[3]
                    printf '%-20s %-12s %s\n' $f[1] $f[2] "$gen"
                end
            else
                for row in $rows
                    set -l f (string split \t -- $row)
                    test (count $f) -ge 2; or continue
                    set -l cmd $f[1]
                    set -l strat $f[2]
                    set -l gen ""
                    test (count $f) -ge 3; and set gen $f[3]

                    echo $cmd
                    echo "  strategy:  $strat"
                    test -n "$gen"; and echo "  generator: $gen"

                    if command -v -- $cmd >/dev/null 2>&1
                        set -l active
                        if command -q mise
                            set active (mise which $cmd 2>/dev/null)
                        end
                        test -z "$active"; and set active (path resolve -- (command -v -- $cmd))
                        echo "  active:    $active"
                        set -l key (__mcomp_cache_key $cmd)
                        if test -n "$key"
                            set -l cache (__mcomp_cache_path $cmd $key)
                            set -l tag miss
                            test -f $cache; and set tag hit
                            echo "  key:       $key"
                            echo "  cache:     $cache ($tag)"
                        end
                    else
                        echo "  active:    (not on PATH)"
                    end
                    echo
                end
            end

        case clear
            # Cache is global across shells. Clear both.
            set -l fish_cache $__mcomp_cache
            test -z "$fish_cache"; and set fish_cache $HOME/.cache/mcomp/fish
            set -l zsh_cache $HOME/.cache/mcomp/zsh
            if test (count $rest) -eq 0
                rm -rf $fish_cache $zsh_cache
                mkdir -p $fish_cache $zsh_cache
                echo "mcomp: cache cleared (fish + zsh)"
            else
                rm -rf $fish_cache/$rest[1] $zsh_cache/$rest[1]
                echo "mcomp: cache cleared for $rest[1] (fish + zsh)"
            end

        case key
            test (count $rest) -eq 1; or begin
                echo "usage: mcomp key <cmd>" >&2
                return 2
            end
            __mcomp_cache_key $rest[1]

        case path
            test (count $rest) -eq 1; or begin
                echo "usage: mcomp path <cmd>" >&2
                return 2
            end
            set -l k (__mcomp_cache_key $rest[1]); or return 1
            __mcomp_cache_path $rest[1] $k

        case config
            if test (count $rest) -eq 0
                __mcomp_py cfg-list
            else
                switch $rest[1]
                    case get
                        test (count $rest) -eq 2; or return 2
                        __mcomp_py cfg-get $rest[2]
                    case set
                        test (count $rest) -eq 3; or return 2
                        __mcomp_py cfg-set $rest[2] $rest[3]
                    case unset
                        test (count $rest) -eq 2; or return 2
                        __mcomp_py cfg-unset $rest[2]
                    case list
                        __mcomp_py cfg-list
                    case '*'
                        echo "usage: mcomp config [list|get <k>|set <k> <v>|unset <k>]" >&2
                        return 2
                end
            end

        case '' help -h --help
            echo "mcomp: mise-aware, version-keyed shell completions."
            echo ""
            echo "  mcomp add <cmd> [-s|--strategy=native|bash-bridge|static] [generator...]"
            echo "      default strategy: native"
            echo "      default generator:"
            echo "          native       = '<cmd> completion {shell}'"
            echo "          bash-bridge  = '<cmd> completion bash'"
            echo "          static       = (none; feed with 'mcomp save')"
            echo "  mcomp rm  <cmd>                             # unregister + remove stub + drop cache"
            echo "  mcomp save <cmd> [file]                     # cache completions for the active version"
            echo "  mcomp list                                  # show registered commands"
            echo "  mcomp clear [cmd]                           # wipe cache (all, or one command)"
            echo "  mcomp key  <cmd>                            # debug: active cache key"
            echo "  mcomp path <cmd>                            # debug: active cache file path"
            echo "  mcomp config [list|get <k>|set <k> <v>|unset <k>]"
            echo ""
            echo "Config keys:"
            echo "  sync.chezmoi=true   # auto 'chezmoi add' on registry + static snapshot changes"

        case '*'
            echo "mcomp: unknown subcommand: $sub" >&2
            echo "run 'mcomp help'" >&2
            return 2
    end
end
