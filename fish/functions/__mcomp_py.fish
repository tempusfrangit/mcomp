function __mcomp_py --description 'invoke the mcomp python plumbing binary'
    set -l py $__mcomp_lib/mcomp.py
    test -x $py; or begin
        echo "mcomp: plumbing not installed at $py" >&2
        return 127
    end
    command python3 $py $argv
end
