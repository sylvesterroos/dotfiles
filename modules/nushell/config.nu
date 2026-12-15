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
$env.config = {
    show_banner: true
    use_kitty_protocol: true
    buffer_editor: "hx"
    completions: {
        case_sensitive: false
        quick: true
        partial: true
        algorithm: "fuzzy"
        external: {enable: true, max_results: 100}
    }
}
