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
# Run the latest version of a package from nixpkgs-multiverse
def --wrapped n [pkg: string, ...args] {
    nix run $"mv#latest.($pkg | to nuon)" -- ...$args
}
# Run a specific version of a package from nixpkgs-multiverse
def --wrapped nv [pkg: string, version: string, ...args] {
    nix run $"mv#versions.($pkg | to nuon).($version | to nuon)" -- ...$args
}
# Open a shell with the latest versions of one or more packages from nixpkgs-multiverse
def --wrapped ns [...args] {
    let sep = (
        $args
        | enumerate
        | where item == "--"
        | first
        | get index?
    )
    let pkgs = if $sep == null {
        $args
    } else {
        $args | take $sep
    }
    let cmd = if $sep == null {
        []
    } else {
        $args | skip ($sep + 1)
    }
    if ($pkgs | is-empty) {
        error make {msg: "Usage: ns <pkg>... [-- <command>...]"}
    }
    let refs = $pkgs | each {|pkg| $"mv#latest.($pkg | to nuon)" }
    if ($cmd | is-empty) {
        nix shell ...$refs --command nu
    } else {
        nix shell ...$refs --command ...$cmd
    }
}
# Open a shell with specific versions of one or more packages from nixpkgs-multiverse
def --wrapped nvs [...args] {
    let sep = (
        $args
        | enumerate
        | where item == "--"
        | first
        | get index?
    )
    let specs = if $sep == null {
        $args
    } else {
        $args | take $sep
    }
    let cmd = if $sep == null {
        []
    } else {
        $args | skip ($sep + 1)
    }
    if ($specs | is-empty) or (($specs | length) mod 2 != 0) {
        error make {msg: "Usage: nvs <pkg> <version>... [-- <command>...]"}
    }
    let refs = $specs | chunks 2 | each {|pair|
        let pkg = $pair | get 0
        let version = $pair | get 1
        $"mv#versions.($pkg | to nuon).($version | to nuon)"
    }
    if ($cmd | is-empty) {
        nix shell ...$refs --command nu
    } else {
        nix shell ...$refs --command ...$cmd
    }
}

$env.config = {
    show_banner: true
    use_kitty_protocol: true
    buffer_editor: "hx"
    history: {file_format: "sqlite", isolation: true}
    auto_pairs: {
        enable: true
        also: {
            in_string: ["()", "[]", "{}"]
        }
    }
    completions: {
        case_sensitive: false
        quick: true
        partial: true
        algorithm: "fuzzy"
        external: {enable: true, max_results: 100}
    }
}
