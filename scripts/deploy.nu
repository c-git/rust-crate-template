#!/usr/bin/env nu

use std/log

# Tags the most recent commit as a new release. Fails if the version has not been bumped because the tag will already exist
def main [] {
    log info $"Running in: (pwd)"

    # Ensure the working tree is clean
    if (git status --porcelain | str trim) != "" {
        error make {
            msg: "Uncommitted changes detected"
            help: "Please commit all changes before deploying"
        }
    }

    # Check if Cargo.toml exists
    if not ("Cargo.toml" | path exists) {
        error make {msg: "Cargo.toml not found in the current directory"}
    }

    # Open and parse the TOML file, then extract the version
    let cargo_toml_contents = open Cargo.toml
    let version = $cargo_toml_contents | get package.version
    let crate_name = $cargo_toml_contents | get package.name
    let tag_name = $"($crate_name)_v($version)"
    log info $"Crate name: ($crate_name)"
    log info $"Tag name: ($tag_name)"

    # Ensure not a dev version
    if "dev" in $tag_name {
        error make {
            msg: $"Current version is a development version. Tag name would have been: ($tag_name)"
            help: "Bump the version number before deploy"
        }
    }

    # Ensure we are on the main branch or a hot fix
    let current_branch = git branch --show-current | str trim
    if $current_branch != "main" and not ($current_branch | str contains "hot-fix") {
        error make {
            msg: $"You are on branch '($current_branch)', not 'main' or a hot fix"
            help: "run: git switch main"
        }
    }

    # Verify no unknown advisories
    cargo deny check advisories

    # Ensure cargo-semver-checks passes
    log info "Cheap checks completed moving on to do semver-checks"
    cargo semver-checks

    log info "Executing deployment..."

    log info "Doing git push..."
    git push

    log info "Creating Tag..."
    git tag $tag_name

    log info "Pushing Tag..."
    git push --tags
    print $"Tag ($tag_name) created successfully and pushed"

    log info "Running cargo publish..."
    cargo publish
    print "Deploy complete"
}
