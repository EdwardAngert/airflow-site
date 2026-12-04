#!/usr/bin/env bash

# Licensed to the Apache Software Foundation (ASF) under one
# or more contributor license agreements.  See the NOTICE file
# distributed with this work for additional information
# regarding copyright ownership.  The ASF licenses this file
# to you under the Apache License, Version 2.0 (the
# "License"); you may not use this file except in compliance
# with the License.  You may obtain a copy of the License at
#
#   http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing,
# software distributed under the License is distributed on an
# "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
# KIND, either express or implied.  See the License for the
# specific language governing permissions and limitations
# under the License.
set -euo pipefail

WORKING_DIR="$(pwd)"
MY_DIR="$(cd "$(dirname "$0")" && pwd)"

function log {
    echo -e "$(date +'%Y-%m-%d %H:%M:%S'):INFO: ${*} " >&2;
}

function usage {
cat << EOF
usage: ${0} <command> [<args>]

These are the ${0} commands that can be used in various situations:

    build-site            Prepare dist/ directory with landing pages and docs.
    preview-landing-pages Start the web server with preview of the landing pages.
    build-landing-pages   Build the landing pages.
    prepare-theme         Copy required CSS/JS files from landing pages into the docs theme.
    build-airflow-docs    Build Airflow docs with this theme (see sphinx_airflow_theme/README.md).
    install-node-deps     Download all the Node dependencies (including Docsy theme deps).
    check-site-links      Check to make sure that links are correct in the website.
    lint-css              Lint CSS files.
    lint-js               Lint Javascript files.
    help                  Display usage.

The lint-css and lint-js commands accept paths in arguments. If no path is given,
the script will be executed for all supported files.

EOF
}

# Asks a yes/no question before the script changes anything on the contributor's machine.
# The answer is "yes" without asking when running in CI (CI is set) or when SITE_SH_ASSUME_YES=1,
# and "no" when there is no terminal to ask on.
function confirm {
    if [[ -n ${CI:-} || ${SITE_SH_ASSUME_YES:-} == "1" ]] ; then
        return 0
    fi
    if [[ ! -t 0 ]] ; then
        return 1
    fi
    local reply
    read -r -p "$1 [y/N] " reply
    [[ ${reply} =~ ^[Yy]$ ]]
}

# Succeeds when the dotted version $1 is greater than or equal to $2 (for example 24.15.1 and 24.15.0).
function version_ge {
    local IFS=.
    local -a have want
    read -r -a have <<< "$1"
    read -r -a want <<< "$2"
    local i
    for i in 0 1 2; do
        local h=${have[i]:-0} w=${want[i]:-0}
        if (( 10#${h} > 10#${w} )) ; then return 0; fi
        if (( 10#${h} < 10#${w} )) ; then return 1; fi
    done
    return 0
}

# Node versions accepted by the dependencies' engine checks (stylelint 18): 22.22.2+, 24.15.0+ and 26+.
function node_version_ok {
    local version=$1 major=${1%%.*}
    case "${major}" in
        22) version_ge "${version}" "22.22.2" ;;
        24) version_ge "${version}" "24.15.0" ;;
        *) [[ ${major} =~ ^[0-9]+$ ]] && (( major >= 26 )) ;;
    esac
}

PREREQUISITE_PROBLEMS=0

function prerequisite_problem {
    echo "  - $1"
    shift
    local line
    for line in "$@"; do
        echo "      ${line}"
    done
    PREREQUISITE_PROBLEMS=$((PREREQUISITE_PROBLEMS + 1))
}

# Checks the tools the given command needs (node, hugo, uv) and reports every problem at once with
# how to fix it. It installs nothing. Usage: check_prerequisites node hugo uv
function check_prerequisites {
    PREREQUISITE_PROBLEMS=0
    local tool version
    local os
    os="$(uname -s)"
    echo "Checking the tools this command needs..." >&2
    for tool in "$@"; do
        case "${tool}" in
        node)
            if ! command -v node &>/dev/null ; then
                prerequisite_problem "Node.js is not installed. This site needs Node 24.15.0 or later." \
                    "Install it with nvm (https://github.com/nvm-sh/nvm):  nvm install 24 && nvm use 24"
            else
                version="$(node -v)"
                version="${version#v}"
                if ! node_version_ok "${version}" ; then
                    prerequisite_problem "Node.js ${version} is too old for this site's dependencies (needs 24.15.0 or later; 22.22.2+ also works)." \
                        "With nvm:  nvm install 24 && nvm use 24"
                fi
            fi
            ;;
        hugo)
            if ! command -v hugo &>/dev/null ; then
                if [[ ${os} == "Darwin" ]] ; then
                    prerequisite_problem "Hugo is not installed. This site needs Hugo 0.170.0 or later." \
                        "With Homebrew:  brew install hugo"
                else
                    prerequisite_problem "Hugo is not installed. This site needs Hugo 0.170.0 or later." \
                        "Download it from https://github.com/gohugoio/hugo/releases (distribution packages are usually too old)."
                fi
            else
                version="$(hugo version | sed -n 's/^hugo v\([0-9][0-9.]*\).*/\1/p')"
                if [[ -z ${version} ]] || ! version_ge "${version}" "0.170.0" ; then
                    prerequisite_problem "Hugo ${version:-of unknown version} is too old (needs 0.170.0 or later)." \
                        "Upgrade it (Homebrew: brew upgrade hugo) or download it from https://github.com/gohugoio/hugo/releases"
                fi
            fi
            ;;
        uv)
            if ! command -v uv &>/dev/null ; then
                if [[ ${os} == "Darwin" ]] ; then
                    prerequisite_problem "uv is not installed. It runs the script that downloads the docs version manifest." \
                        "With Homebrew:  brew install uv"
                else
                    prerequisite_problem "uv is not installed. It runs the script that downloads the docs version manifest." \
                        "Install it:  curl -LsSf https://astral.sh/uv/install.sh | sh"
                fi
            fi
            ;;
        esac
    done
    if (( PREREQUISITE_PROBLEMS > 0 )) ; then
        echo >&2
        echo "Fix the above and run the command again. Details: CONTRIBUTE.md#prerequisite-tasks" >&2
        exit 1
    fi
}

function ensure_node_module_exists {
    log "Checking if node module exists"
    if [[ ! -d ${MY_DIR}/landing-pages/node_modules/ ]] ; then
        log "Missing node dependencies. Start installation."
        ensure_yarn_exists
        run_command "./landing-pages/" yarn install
        log "Dependencies installed."
    fi
}

# The Docsy theme is a git submodule. When it has not been checked out the directory
# is empty, and `npm run` there would silently pick up landing-pages/package.json and
# fail with a misleading "Missing script: install:theme-deps".
function ensure_docsy_submodule_exists {
    local marker=${MY_DIR}/landing-pages/site/themes/docsy/package.json
    if [[ -f ${marker} ]] ; then
        return
    fi
    echo "The Docsy theme submodule is not checked out (landing-pages/site/themes/docsy is empty)."
    if confirm "Check it out now with 'git submodule update --init --recursive'?" ; then
        run_command "${MY_DIR}" git submodule update --init --recursive
        if [[ -f ${marker} ]] ; then
            return
        fi
    fi
    echo "Run this from the repository root, then retry:"
    echo "  git submodule update --init --recursive"
    exit 1
}

# Yarn is installed only after asking (or automatically in CI).
function ensure_yarn_exists {
    if command -v yarn &>/dev/null ; then
        return
    fi
    echo "Yarn is not installed."
    if confirm "Install it globally with 'npm install --global yarn'?" ; then
        npm install --global yarn
        return
    fi
    echo "Install Yarn 1.x (for example: npm install --global yarn), then retry."
    exit 1
}

function ensure_docsy_theme_deps_exists {
    log "Checking if Docsy theme dependencies exist"
    ensure_docsy_submodule_exists
    if [[ ! -d ${MY_DIR}/landing-pages/site/themes/docsy/theme/node_modules/ ]] ; then
        log "Missing Docsy theme dependencies (Bootstrap & FontAwesome). Start installation."
        run_command "${MY_DIR}/landing-pages/site/themes/docsy/" npm run install:theme-deps
        log "Docsy theme dependencies installed."
    fi
}

# Succeeds when landing-pages/dist is missing or older than any of its sources:
# content, layouts, config, static files and SCSS/JS (node_modules excluded).
function landing_pages_need_build {
    local index=${MY_DIR}/landing-pages/dist/index.html
    log "Check if ${index} exists and is newer than its sources"
    [[ ! -f ${index} ]] && return 0
    [[ -n $(find "${MY_DIR}/landing-pages/src" "${MY_DIR}/landing-pages/site" \
            -name node_modules -prune -o \
            -type f -newer "${index}" -print -quit) ]]
}

function ensure_that_website_is_build {
    if landing_pages_need_build; then
        check_prerequisites node hugo
        log "The website is not built or out of date. Start building."
        run_command "${MY_DIR}/landing-pages/" yarn run build
        log "The website built."
    fi
}

function run_command {
    working_directory=$1
    shift
    log "Changing to ${working_directory} and running: $*@"
    pushd "${working_directory}" &>/dev/null || exit 1
    "$@"
    popd &>/dev/null || exit 1
}

function run_lint {
    script_working_directory=$1
    command=$2
    shift 2

    MAPPED_PATHS=()
    for E in "${@}"; do
        ABS_PATH=$(cd "${WORKING_DIR}" && realpath "${E}")
        MAPPED_PATHS+=("${ABS_PATH}")
    done
    run_command "${script_working_directory}" "${command}" "${MAPPED_PATHS[@]}"
}

# Downloads the docs version manifest (used by the docs version selector) to the file $1.
# If the download fails, CI fails the build. On a contributor's machine (for example when offline)
# it keeps an existing copy, or writes an empty manifest, so the site still builds; only the
# version selector's list of versions is affected.
function fetch_packages_metadata {
    local target=$1
    local temporary="${target}.download"
    log "Preparing packages-metadata.json"
    mkdir -p "$(dirname "${target}")"
    if uv run "${MY_DIR}"/.github/scripts/dump-docs-packages-metadata.py > "${temporary}" ; then
        mv "${temporary}" "${target}"
        return
    fi
    rm -f "${temporary}"
    if [[ -n ${CI:-} ]] ; then
        echo "Could not download the docs version manifest." >&2
        exit 1
    fi
    if [[ -s ${target} ]] ; then
        log "WARNING: could not download the docs version manifest (offline?). Keeping the existing copy."
    else
        log "WARNING: could not download the docs version manifest (offline?). Using an empty one: the docs version selector will list no versions in this build."
        echo "[]" > "${target}"
    fi
}

function prepare_packages_metadata {
    fetch_packages_metadata "${MY_DIR}/landing-pages/site/static/_gen/packages-metadata.json"
}

function build_landing_pages {
    log "Building landing pages"
    run_command "${MY_DIR}/landing-pages/" yarn run index
    prepare_packages_metadata
    run_command "${MY_DIR}/landing-pages/" yarn run build
}

function verbose_copy {
    source="$1"
    target="$2"
    log "Copying '$source' to '$target'"
    mkdir -p "${target}"
    cp -R "$source" "$target"
}

function assert_file_exists {
    file_path="$1"
    if [[ ! -f "${file_path}" ]]; then
        echo "Missing file: ${file_path}":
        exit 1
    fi
}

function build_site {
    log "Building full site"

    if landing_pages_need_build; then
        build_landing_pages
    else
        log "Reusing up-to-date landing pages from landing-pages/dist"
    fi

    pushd "${MY_DIR}" &>/dev/null || exit 1

    mkdir -p dist
    rm -rf dist/*
    verbose_copy landing-pages/dist/. dist/

    popd &>/dev/null || exit 1

    # This file may already have been created during building landing pages,
    # but when building a full site, it's worth regenerate
    fetch_packages_metadata "${MY_DIR}/dist/_gen/packages-metadata.json"

    # Sanity checks
    assert_file_exists "${MY_DIR}"/dist/docs/index.html
    assert_file_exists "${MY_DIR}"/dist/_gen/packages-metadata.json
}

function prepare_theme {
    log "Preparing theme files"
    SITE_DIST="${MY_DIR}/landing-pages/dist"
    THEME_GEN="${MY_DIR}/sphinx_airflow_theme/sphinx_airflow_theme/static/_gen"
    mkdir -p "${THEME_GEN}/css" "${THEME_GEN}/js"
    cp "${SITE_DIST}"/docs.*.js "${THEME_GEN}/js/docs.js"
    cp "${SITE_DIST}"/scss/main.min.*.css "${THEME_GEN}/css/main.min.css"
    cp "${SITE_DIST}"/scss/main-custom.min.*.css "${THEME_GEN}/css/main-custom.min.css"

    # Copy external JS/CSS/fonts for Sphinx docs to _gen directory (excluding profiles)
    EXTERNAL_SRC="${MY_DIR}/landing-pages/site/static/external"
    mkdir -p "${THEME_GEN}/external"
    cp -r "${EXTERNAL_SRC}/js" "${THEME_GEN}/external/"
    cp -r "${EXTERNAL_SRC}/css" "${THEME_GEN}/external/"
    cp -r "${EXTERNAL_SRC}/fonts" "${THEME_GEN}/external/"

    echo "Successful copied required files"
}

function build_airflow_docs {
    AIRFLOW_REPO="${AIRFLOW_REPO:-${MY_DIR}/../airflow}"
    if [[ ! -d ${AIRFLOW_REPO} ]] ; then
        echo "Airflow checkout not found at ${AIRFLOW_REPO}."
        echo "Clone https://github.com/apache/airflow next to this repository, or set AIRFLOW_REPO to its path."
        exit 1
    fi
    AIRFLOW_REPO="$(cd "${AIRFLOW_REPO}" && pwd)"
    check_prerequisites uv
    ensure_that_website_is_build
    prepare_theme
    # Breeze reads GITHUB_REPOSITORY, which is apache/airflow-site on GitHub Actions.
    run_command "${AIRFLOW_REPO}" uv run --locked --project "${AIRFLOW_REPO}/dev/breeze" breeze build-docs \
        --github-repository apache/airflow --sphinx-airflow-theme-path "${MY_DIR}/sphinx_airflow_theme" "$@"
}

if [[ "$#" -eq 0 ]]; then
    echo "You must provide at least one command."
    echo
    usage
    exit 1
fi

CMD=$1

shift

# Check commands
if [[ "${CMD}" == "install-node-deps" ]] ; then
    check_prerequisites node
    ensure_yarn_exists
    ensure_docsy_submodule_exists
    run_command "${MY_DIR}/landing-pages/" yarn install
    run_command "${MY_DIR}/landing-pages/site/themes/docsy/" npm run install:theme-deps
elif [[ "${CMD}" == "preview-landing-pages" ]]; then
    check_prerequisites node hugo uv
    ensure_node_module_exists
    ensure_docsy_theme_deps_exists
    run_command "${MY_DIR}/landing-pages/" yarn run index
    prepare_packages_metadata
    run_command "./landing-pages/" yarn run preview
elif [[ "${CMD}" == "build-landing-pages" ]]; then
    check_prerequisites node hugo uv
    ensure_node_module_exists
    ensure_docsy_theme_deps_exists
    build_landing_pages
elif [[ "${CMD}" == "build-site" ]]; then
    check_prerequisites node hugo uv
    ensure_node_module_exists
    ensure_docsy_theme_deps_exists
    build_site
elif [[ "${CMD}" == "check-site-links" ]]; then
    check_prerequisites node
    ensure_node_module_exists
    ensure_that_website_is_build
    run_command "${MY_DIR}/landing-pages/" ./check-links.sh
elif [[ "${CMD}" == "prepare-theme" ]]; then
    ensure_that_website_is_build
    prepare_theme
elif [[ "${CMD}" == "build-airflow-docs" ]]; then
    build_airflow_docs "${@:-apache-airflow}"
elif [[ "${CMD}" == "lint-js" ]]; then
    check_prerequisites node
    ensure_node_module_exists
    if [[ "$#" -eq 0 ]]; then
        run_command "${MY_DIR}/landing-pages/" yarn run lint:js
    else
        run_lint "${MY_DIR}/landing-pages/" ./node_modules/.bin/eslint "$@"
    fi
elif [[ "${CMD}" == "lint-css" ]]; then
    check_prerequisites node
    ensure_node_module_exists
    if [[ "$#" -eq 0 ]]; then
        run_command "${MY_DIR}/landing-pages/" yarn run lint:css
    else
        run_lint "${MY_DIR}/landing-pages/" ./node_modules/.bin/stylelint "$@"
    fi
else
    usage
    exit 0
fi
