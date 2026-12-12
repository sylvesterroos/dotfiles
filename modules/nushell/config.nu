# Common ls aliases and sort them by type and then name
# Inspired by https://github.com/nushell/nushell/issues/7190
def lla [...args] {
    ls -la ...(if $args == [] { ["."] } else { $args }) | sort-by type name -i
}
def la [...args] {
    ls -a ...(if $args == [] { ["."] } else { $args }) | sort-by type name -i
}
def ll [...args] {
    ls -l ...(if $args == [] { ["."] } else { $args }) | sort-by type name -i
}
def l [...args] {
    ls ...(if $args == [] { ["."] } else { $args }) | sort-by type name -i
}
# Completions
# mainly pieced together from https://www.nushell.sh/cookbook/external_completers.html
# carapace completions https://www.nushell.sh/cookbook/external_completers.html#carapace-completer
# enable the package and integration bellow
let carapace_completer = {|place|
    carapace $place.command.0 nushell ...$place.command | from json
}
# some completions are only available through a bridge
# eg. tailscale
# https://carapace-sh.github.io/carapace-bin/setup.html#nushell
$env.CARAPACE_BRIDGES = 'zsh,fish,bash,inshellisense'
# carapace reports unsupported flags as `<token>ERR`; lenient mode drops them
# https://www.nushell.sh/cookbook/external_completers.html#err-unknown-shorthand-flag-using-carapace
$env.CARAPACE_LENIENT = '1'
# fish completions https://www.nushell.sh/cookbook/external_completers.html#fish-completer
let fish_completer = {|place|
    fish --command $'complete "--do-complete=($place.command | str join " ")"' | $"value(char tab)description(char newline)" + $in | from tsv --flexible --no-infer
}
# zoxide completions
# nushell expands alias heads, so `z` arrives here as `__zoxide_z`
let zoxide_completer = {|place|
    $place.command | skip 1 | zoxide query -l ...$in | lines | where {|x| $x != $env.PWD }
}
# multiple completions
# the default will be carapace, but you can also switch to fish
# https://www.nushell.sh/cookbook/external_completers.html#multiple-completer
let multiple_completers = {|place|
    match $place.command.0 {
        __zoxide_z | __zoxide_zi => $zoxide_completer
        _ => $carapace_completer
    } | do $in $place
}
$env.config = {
    show_banner: true
    use_kitty_protocol: true
    buffer_editor: "hx"
    completions: {
        case_sensitive: false
        quick: true
        partial: true
        algorithm: "fuzzy"
        external: {
            enable: true
            max_results: 100
            completer: $multiple_completers
        }
    }
}
