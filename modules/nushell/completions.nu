# Completions
# mainly pieced together from https://www.nushell.sh/cookbook/external_completers.html
# carapace completions https://www.nushell.sh/cookbook/external_completers.html#carapace-completer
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
# zoxide completions
# nushell expands alias heads, so `z` arrives here as `__zoxide_z`
let zoxide_completer = {|place|
    $place.command | skip 1 | zoxide query -l ...$in | lines | where {|x| $x != $env.PWD }
}

# multiple completions
# https://www.nushell.sh/cookbook/external_completers.html#multiple-completer
let multiple_completers = {|place|
    match $place.command.0 {
        __zoxide_z | __zoxide_zi => $zoxide_completer
        _ => $carapace_completer
    } | do $in $place
}
$env.config.completions.external.enable = true
$env.config.completions.external.completer = $multiple_completers
