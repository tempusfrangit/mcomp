function __mcomp_bash_query --description 'runtime shim: ask the bash bridge for completions for the current commandline'
    set -l cmd $argv[1]
    set -l bash_script $argv[2]
    set -l line (commandline -cp)
    bash $__mcomp_lib/bash-bridge.sh query $cmd $bash_script "$line" 2>/dev/null
end
