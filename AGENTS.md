<!-- SPDX-License-Identifier: Apache-2.0
      https://www.apache.org/licenses/LICENSE-2.0 -->

# AGENTS instructions

## Environment Setup

Building the site needs git, Node.js 24.15 or later, Yarn 1.x, Hugo 0.170.0 or later, `uv` and network
access (`site.sh` downloads the docs version manifest). Versions, install steps for macOS and
Debian/Ubuntu, and troubleshooting are in [CONTRIBUTE.md](CONTRIBUTE.md#prerequisite-tasks).
Sass comes from the `sass-embedded` npm package, so there is nothing separate to install for it.
Docker is not needed to build the site or run the static checks. Building the Airflow docs with
`./site.sh build-airflow-docs` runs Breeze, which uses it.

- Check out the Docsy submodule first (the site cannot build without it):
  `git submodule update --init --recursive`

`site.sh` checks Node, Hugo and `uv` before the commands that need them and stops with the fix if one is
missing. It asks before checking out the submodule or installing Yarn; an agent session has no terminal to
ask on, so the script answers no and prints the command to run. Set `SITE_SH_ASSUME_YES=1` to let it proceed.
Builds download the docs version manifest; offline, a local build warns and keeps the last copy (or an empty
one), and CI fails.
- Install prek: `uv tool install prek`
- Enable commit hooks: `prek install`

## Commands

- **Run static checks:** `prek run --from-ref <target_branch> --stage pre-commit` (use the remote-tracking branch, such as `upstream/main`, if there is no local `main`)
- **Run all checks on all files:** `prek run --all-files`
- **Install node dependencies (run once, after the submodule is checked out):** `./site.sh install-node-deps`
- **Build the site:** `./site.sh build-site`
- **Preview the landing pages:** `./site.sh preview-landing-pages`
- **Prepare theme:** `./site.sh prepare-theme`
- **Build Airflow docs with this theme:** `./site.sh build-airflow-docs` (needs an `apache/airflow` checkout at `../airflow`, or `AIRFLOW_REPO`, and Docker)

Run Hugo through `./site.sh` or `yarn run` in `landing-pages`, not by calling `hugo` directly: Sass and
PostCSS are found in `landing-pages/node_modules/.bin`.

## Repository Structure

- `landing-pages/` — Hugo-based landing pages (HTML, SCSS, JS)
  - `site/content/en/` — page content (Markdown)
  - `site/layouts/` — Hugo templates; `site/assets/scss/` — styles
  - `site/themes/docsy/` — Docsy theme submodule; the theme itself is in `theme/` (deps: `npm run install:theme-deps`). Do not edit it.
  - `yarn.lock` is the canonical lockfile; `package-lock.json` is also tracked, and Dependabot updates both
- `sphinx_airflow_theme/` — Sphinx theme package used to render the Airflow documentation, which is built in
  the `apache/airflow` repository. CI publishes it as a wheel that `apache/airflow` pins. A prek hook bumps
  its version when files in this directory change; its CSS/JS come from the landing-pages build via `./site.sh prepare-theme`
  - `demo/` — theme demo site
- `.github/workflows/` — CI workflows (build, ASF allowlist check, staging reset); `.github/dependabot.yml` configures Dependabot
- `.github/scripts/` — helper scripts run by `site.sh` and CI (for example the docs version manifest download)
- `site.sh` — main build script for the website
- `license-templates/` — Apache License templates for prek hooks

## Coding Standards

- Apache License header on all new files (prek enforces this).

## Commits and PRs

Write commit messages focused on user impact, not implementation details.

- NEVER add Co-Authored-By with yourself as co-author of the commit. Agents cannot be authors, humans can be, Agents are assistants.

### Creating Pull Requests

**Always push to the user's fork**, not to the upstream `apache/airflow-site` repo. Never push
directly to `main`.

Before pushing, determine the fork remote. Check `git remote -v` — if `origin` does **not**
point to `apache/airflow-site`, use `origin` (it's the user's fork). If `origin` points to
`apache/airflow-site`, look for another remote that points to the user's fork. If no fork remote
exists, create one (run it inside the clone; current `gh` rejects `--remote` when a repository name is also given):

```bash
gh repo fork --remote --remote-name fork
```

Before pushing, perform a self-review of your changes:

1. Review the full diff (`git diff main...HEAD`) and verify every change is intentional and
   related to the task — remove any unrelated changes.
2. Run static checks (`prek run --from-ref <target_branch> --stage pre-commit`) and fix any failures.
3. Check for security issues — no secrets, no injection vulnerabilities, no unsafe patterns.

Before pushing, always rebase your branch onto the latest target branch (usually `main`)
to avoid merge conflicts and ensure CI runs against up-to-date code:

```bash
git fetch <upstream-remote> <target_branch>
git rebase <upstream-remote>/<target_branch>
```

If there are conflicts, resolve them and continue the rebase. If the rebase is too complex,
ask the user for guidance.

Then push the branch to the fork remote and open the PR:

```bash
git push -u <fork-remote> <branch-name>
gh pr create --web --title "Short title (under 70 chars)" --body "$(cat <<'EOF'
Brief description of the changes.

closes: #ISSUE  (if applicable)

---

##### Was generative AI tooling used to co-author this PR?

- [X] Yes — <Agent Name and Version>

Generated-by: <Agent Name and Version>

EOF
)"
```

Remind the user to:

1. Review the PR title — keep it short (under 70 chars) and focused on user impact.
2. Add a brief description of the changes at the top of the body.
3. Reference related issues when applicable (`closes: #ISSUE` or `related: #ISSUE`).

## Boundaries

- **Ask first**
  - Large refactors.
  - New dependencies with broad impact.
- **Never**
  - Commit secrets, credentials, or tokens.
  - Edit generated files by hand when a generation workflow exists. Generated paths include
    `landing-pages/site/static/_gen/`, `landing-pages/site/data/webpack.json`, `landing-pages/dist/`, `dist/`,
    `sphinx_airflow_theme/sphinx_airflow_theme/static/_gen/`, and the lockfiles.
  - Edit files inside the `landing-pages/site/themes/docsy` submodule.
  - Use destructive git operations unless explicitly requested.
