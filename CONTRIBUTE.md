<!-- START doctoc generated TOC please keep comment here to allow auto update -->
<!-- DON'T EDIT THIS SECTION, INSTEAD RE-RUN doctoc TO UPDATE -->
**Table of Contents**  *generated with [DocToc](https://github.com/thlorenz/doctoc)*

- [Contributor Guide](#contributor-guide)
- [Working with the project](#working-with-the-project)
- [How to release new documentation](#how-to-release-new-documentation)
- [Publish site on Apache server (CI/CD)](#publish-site-on-apache-server-cicd)
- [Publish site on Apache server (manual way)](#publish-site-on-apache-server-manual-way)
  - [Prerequisite tasks](#prerequisite-tasks)
  - [Instruction](#instruction)
- [Release and publish documentation in one go](#release-and-publish-documentation-in-one-go)
- [Additional tips:](#additional-tips)
  - [Using VM on GCP](#using-vm-on-gcp)
  - [Use RAM disk for build](#use-ram-disk-for-build)

<!-- END doctoc generated TOC please keep comment here to allow auto update -->

<!--
 Licensed to the Apache Software Foundation (ASF) under one
 or more contributor license agreements.  See the NOTICE file
 distributed with this work for additional information
 regarding copyright ownership.  The ASF licenses this file
 to you under the Apache License, Version 2.0 (the
 "License"); you may not use this file except in compliance
 with the License.  You may obtain a copy of the License at

   http://www.apache.org/licenses/LICENSE-2.0

 Unless required by applicable law or agreed to in writing,
 software distributed under the License is distributed on an
 "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
 KIND, either express or implied.  See the License for the
 specific language governing permissions and limitations
 under the License.
-->

Contributor Guide
=================

```
.
├── dist
├── docs-archive
├── landing-pages
│   ├── dist
│   ├── site
│   │   ├── assets
│   │   │   ├── icons
│   │   │   └── scss
│   │   ├── content
│   │   │   └── en
│   │   │       ├── blog
│   │   │       ├── community
│   │   │       ├── docs
│   │   │       ├── install
│   │   │       ├── meetups
│   │   │       ├── privacy-notice
│   │   │       ├── roadmap
│   │   │       └── use-cases
│   │   ├── data
│   │   ├── layouts
│   │   ├── static
│   │   │   ├── icons
│   │   │   └── integration-logos
│   │   └── themes
│   │       └── docsy
│   └── src
│       └── js
├── license-templates
└── sphinx_airflow_theme
    ├── demo
    └── sphinx_airflow_theme
```

# Working with the project

Work with the site and documentation requires that your computer be properly prepared. Most tasks can
be done by the site.sh script

### Prerequisite Tasks

The website is a [Hugo](https://gohugo.io) site that uses the [Docsy](https://www.docsy.dev) theme, plus a small
webpack build for JavaScript. Versions below match what CI uses
(see [`.github/workflows/build.yml`](.github/workflows/build.yml)).

**Required to build and preview the site:**

| Tool | Version | Why it is needed |
|------|---------|------------------|
| git | any recent | clone the repository; the Docsy theme is a git submodule |
| Node.js and npm | 24.15.0 or later (CI uses 24) | webpack build and Hugo's PostCSS step; stylelint 18 rejects Node 24 releases before 24.15.0 |
| Yarn (classic, 1.x) | any 1.x | the repository's lockfile is `landing-pages/yarn.lock` |
| Hugo | 0.170.0 or later | generates the site. Hugo compiles the site's SCSS through the `sass-embedded` npm package, which `yarn install` provides, so no separate Sass install is needed |
| [uv](https://docs.astral.sh/uv/) and internet access | any recent | `site.sh` runs `.github/scripts/dump-docs-packages-metadata.py` through `uv run`, which downloads the docs version manifest (`packages-metadata.json`) that powers the version selector. uv installs Python and the script's dependencies itself, so you do not need a separate Python |

**Required only for specific tasks:**

| Tool | Needed for |
|------|------------|
| docker | static checks: the `prek` hooks run `shellcheck` and `hadolint` as Docker images (see [Static checks](#static-checks)) |
| [lynx](https://lynx.invisible-island.net/) | `./site.sh check-site-links` |
| Python 3, pip, graphviz | releasing documentation (see [How to release new documentation](#how-to-release-new-documentation)); not needed for the website |

You do **not** need `coreutils` or a separate Python or Sphinx installation to build the website.
(`site.sh lint-css` and `lint-js` use `realpath` when you pass file paths; Linux ships it, and so does recent macOS.)

Git must know your commit author information:

```bash
git config --global user.email '<your.email@example.com>'
git config --global user.name '<your name>'
```

#### macOS

1. Install the Xcode Command Line Tools (this provides git) and [Homebrew](https://brew.sh):

   ```bash
   xcode-select --install
   ```

2. Install Hugo and uv:

   ```bash
   brew install hugo uv
   ```

3. Install Node with [nvm](https://github.com/nvm-sh/nvm) rather than Homebrew, so global npm installs
   (Yarn) never need `sudo` and never collide with Homebrew-managed files:

   ```bash
   nvm install 24
   nvm use 24
   ```

   `nvm install 24` installs the newest 24.x release. Do not rely on an already-installed `24.x`:
   releases before 24.15.0 fail the stylelint engine check.

   If you have both nvm and a Homebrew Node, `which -a node` lists them in `PATH` order, and `node -v` shows
   the one that is active. Run `nvm use 24` in every new terminal, or make it the default once with
   `nvm alias default 24`.

#### Debian / Ubuntu

1. Install git:

   ```bash
   sudo apt install git -y
   ```

2. Install Node with [nvm](https://github.com/nvm-sh/nvm):

   ```bash
   nvm install 24
   nvm use 24
   ```

3. Install uv:

   ```bash
   curl -LsSf https://astral.sh/uv/install.sh | sh
   ```

4. Install Hugo. Debian's packaged Hugo is too old. Download the `hugo_<version>_linux-amd64.tar.gz` archive
   from the [Hugo releases page](https://github.com/gohugoio/hugo/releases) (use the version pinned in CI)
   and put the `hugo` binary on your `PATH`:

   ```bash
   sudo tar -xzf hugo_<version>_linux-amd64.tar.gz -C /usr/local/bin hugo
   ```

#### Yarn

Yarn is installed for you the first time you run `./site.sh install-node-deps`, using
`npm install --global yarn`. This works without `sudo` when Node comes from nvm. If you prefer to install
it yourself, run `npm install --global yarn` (or `brew install yarn` on macOS) before the next step;
`site.sh` skips the install when `yarn` is already on your `PATH`.

#### Sass

Hugo compiles SCSS with Dart Sass. The repository gets it from the
[`sass-embedded`](https://www.npmjs.com/package/sass-embedded) npm package, a dev dependency of
`landing-pages` that ships a prebuilt Dart Sass for your platform, so `yarn install` is all that is needed.
Because the Sass executable (and PostCSS) live in `landing-pages/node_modules/.bin`, run Hugo through
`./site.sh` or `yarn run` in `landing-pages`, not by calling `hugo` directly in `landing-pages/site`.

#### Verify your tools

All of these must succeed before you continue:

```bash
git --version
node -v          # v24.15.0 or later
hugo version     # v0.170.0 or later
uv --version
```

### Clone repository

Fork [apache/airflow-site](https://github.com/apache/airflow-site) on GitHub and clone your fork. Pass
`--recurse-submodules`, because the Docsy theme (`landing-pages/site/themes/docsy`) is a git submodule
and the site cannot build without it:

```bash
git clone --recurse-submodules git@github.com:<your-github-user>/airflow-site.git
cd airflow-site
```

If you cloned without that flag, or the `landing-pages/site/themes/docsy` directory is empty, run this
from the repository root:

```bash
git submodule update --init --recursive
```

### Install dependencies

From the repository root, run:

```bash
./site.sh install-node-deps
```

This installs Yarn if it is missing, installs the landing pages' Node dependencies with `yarn install`, and
installs the Docsy theme's Bootstrap and FontAwesome dependencies. It must run on Node 24.15.0 or later, and
after the submodule is checked out.

Yarn may print a warning that `package-lock.json` was found next to `yarn.lock`. Both files are tracked in the
repository; the warning is harmless and does not affect the install.

### Build and preview the site

```bash
./site.sh build-site              # full site, written to dist/
./site.sh preview-landing-pages   # local server with live reload for the landing pages
```

`build-site` reuses `landing-pages/dist` when it is newer than every source file, and rebuilds otherwise.

To work on the Sphinx documentation theme, see the
[Sphinx Airflow theme's readme file](sphinx_airflow_theme/README.md).

### Use `site.sh` script

In order to manage your local environment for the project, use the `site.sh` script.

`site.sh` provides the following commands.

    build-site            Prepare dist directory with landing pages and documentation
    preview-landing-pages Starts the web server with preview of the website
    build-landing-pages   Builds a landing pages
    prepare-theme         Prepares and copies files needed for the proper functioning of the sphinx theme.
    install-node-deps     Download all the Node dependencies
    check-site-links      Checks if the links are correct in the website
    lint-css              Lint CSS files
    lint-js               Lint Javascript files
    help                  Display usage

### Static checks

The project uses many static checks using [prek](https://github.com/j178/prek). Every change is checked on CI and if it does not pass the tests it cannot be accepted. If you want to check locally, you should install Python 3.10 or newer together with pip and run the following command to install prek:
```bash
uv tool install prek
```

Or if you prefer pip:
```bash
pip install prek
```

The hooks run `shellcheck` and `hadolint` as Docker images, so docker must be installed and running
([Docker Desktop](https://www.docker.com/products/docker-desktop/) on macOS; on Debian/Ubuntu run
`curl -fsSL https://get.docker.com -o get-docker.sh && sh get-docker.sh` and `sudo usermod -aG docker $USER`).

To turn on prek checks for commit operations in git, enter:
```bash
prek install
```

To run all checks on your staged files, enter:
```bash
prek run
```

To run all checks on all files, enter:
```bash
prek run --all-files
```

Prek also runs in CI on every pull request, so a change that fails these checks cannot be merged.

### Troubleshooting

| Symptom | Cause | Fix |
|---------|-------|-----|
| `error stylelint@18.x: The engine "node" is incompatible with this module. Expected version "^22.22.2 \|\| ^24.15.0 \|\| >=26.0.0"` | Active Node is older than 24.15.0 | `nvm install 24 && nvm use 24`, then check `node -v` |
| `npm error EEXIST ... /opt/homebrew/bin/yarn` | `npm install --global yarn` collided with a Homebrew-managed `yarn`, typically because the active Node is Homebrew's | Use nvm's Node (`nvm use 24`). Current `site.sh` no longer runs the global install when `yarn` already exists |
| `The Docsy theme submodule is not checked out`, or `npm error Missing script: "install:theme-deps"` | `landing-pages/site/themes/docsy` is empty | `git submodule update --init --recursive` from the repository root |
| Hugo fails with `TOCSS-DART: failed to transform "/scss/main.scss"` (for example `unexpected EOF when executing "sass"`, or `sass` not found) | Hugo was run outside `yarn`, or `yarn install` has not been run, so Hugo cannot find the `sass-embedded` executable in `landing-pages/node_modules/.bin` | Run `./site.sh install-node-deps`, then build with `./site.sh build-site` or `yarn run build` in `landing-pages` |
| `uv: command not found`, or `Failed to fetch metadata` / a connection error during `build-site` | uv is not installed, or you are offline: `site.sh` downloads the docs version manifest from a public S3 bucket | Install uv (see Prerequisite Tasks) and check your network connection |
| `which node` shows Homebrew's path although you ran `nvm use` | A new terminal does not remember `nvm use` | Run `nvm use 24` again, or `nvm alias default 24` |

### How to add a new blogpost

To add a new blogpost with pre-filled frontmatter, in `<ROOT DIRECTORY>/landing-pages/site` run:
```bash
hugo new blog/my-new-blogpost.md
```

That will create a markdown file `<ROOT DIRECTORY>/landing-pages/site/content/<LANGUAGE VERSION>/blog/my-new-blogpost.md`
with following content:
```
---
title: "My New Blogpost"
linkTitle: "My New Blogpost"
author: "Your Name"
twitter: "Your Twitter ID (optional, remove if not needed)"
github: "Your Github ID (optional, remove if not needed)"
linkedin: "Your LinkedIn ID (optional, remove if not needed)"
description: "Description"
tags: []
date: "2019-11-19"
draft: true
---
```
Below frontmatter, put your blogpost content.

When you finish your writing blogpost, remember to **remove `draft: true`** from frontmatter.

---

To add a new blogpost manually, create a markdown file in `<ROOT DIRECTORY>/landing-pages/site/content/<LANGUAGE VERSION>/blog/<filename>.md`.
The filename will also serve as URL for your blogpost.

Then, **at the top of the file**, add frontmatter in following format:
```
---
title: "<blogpost title>"
linkTitle: "<blogpost link title>"
author: "<author's name>"
twitter: "<optional - author's Twitter ID>"
github: "<optional - author's Github ID>"
linkedin: "<optional - author's Linkedin ID>"
description: "<short description>"
tags: ["<tag1>", "<tag2>", ...]
date: <date in YYYY-MM-DD format>
---
```
Below frontmatter, put your blogpost content.

### How to add a blog post with images

In order to add a new blog post with images, you need to add it in sub-folder of the "blog" folder and
name your markdown file "index.md". Images placed  in this folder can be referred to directly from
the markdown file using this directive:

```markdown
![Alt text](image.png)
```

### How to add a new company testimonial

To add a new company testimonials with pre-filled frontmatter, in `<ROOT DIRECTORY>/landing-pages/site` run:
```bash
hugo new testimonials/my-testimonial.md
```

That will create a markdown file `<ROOT DIRECTORY>/landing-pages/site/content/<LANGUAGE VERSION>/testimonials/my-testimonial.md`
with following content:
```
---
title: "My Use Case"
linkTitle: "My Use Case"
quote:
    text: "Quote text"
    author: "Quote's author"
logo: "logo-name-in-static-icons-directory.svg"
draft: true
blocktype: testimonial
---

##### What was the problem?
text

##### How did Apache Airflow help to solve this problem?
text

##### What are the results?
text
```
When you finish your testimonial, remember to **remove `draft: true`** from frontmatter.

---

To add a new testimonial manually, create a markdown file in `<ROOT DIRECTORY>/landing-pages/site/content/<LANGUAGE VERSION>/testimonials/<filename>.md`.
The filename will also serve as URL for the testimonial.

Then, **at the top of the file**, add frontmatter in following format:

```
---
title: "<testimonial title>"
linkTitle: "<testimonial link title>"
quote:
    text: "<quote text>"
    author: "<quote author's name>"
logo: "<logo filename (with extension)>"
blocktype: testimonial
---
```
Below frontmatter, put your testimonial content in the following format:

```
#### What was the problem?
<text>

##### How did Apache Airflow help to solve this problem?
<text>

#### What are the results?
<text>

---
```

**Important** - put the logo file in `<ROOT DIRECTORY>/landing-pages/site/usecase-logos/icons/` directory. Then, in the frontmatter,
refer to it just by filename.

Example:

Path to logo file: <ROOT DIRECTORY>/landing-pages/site/static/usecase-logos/my-testimonial.svg

Testimonial in <ROOT DIRECTORY>/landing-pages/site/content/<LANGUAGE VERSION>/use-cases/my-testimonial.md

```
---
title: "<testimonial title>"
linkTitle: "<testimonial link title>"
quote:
    text: "<quote text>"
    author: "<quote author's name>"
logo: "my-testimonial.svg"
---

#### What was the problem?
<text>

##### How did Apache Airflow help to solve this problem?
<text>

#### What are the results?
<text>
```

### How to add a new integration

In order to add a new integration, add an entry in `<ROOT DIRECTORY>/landing-pages/site/static/integrations.json` file,
following the format:
```json
{
  "name": "<integration name>",
  "url": "<url to docs with integration description>",
  "logo": "/integration-logos/<filename with extension>"
}
```

Integrations are displayed in random order, which might be different on each site reload. To search
for your integration, use the search functionality.

Providing an integration logo is **optional**. However, please take note that integrations with logo are be promoted
by being displayed before integrations without a logo.

### How to add a new meetup

In order to add an upcoming meetup, find your group in `<ROOT DIRECTORY>/landing-pages/site/static/meetups.json` file
and put the meetup's date in following format:

`MON, JAN 01, 6:00 PM`

If your meetup group isn't on the list, add it following the format of existing entries.

### Preview changes on pull requests (CI/CD)

1. Github Action has been configured to automatically publish artifacts for pull requests, so we can preview changes from Github Ui.
  ![](https://docs.github.com/assets/images/help/repository/passing-data-between-jobs-in-a-workflow.png)

2. After downloading the artifacts, unpack the archive and start the local HTTP server, run the following command.

  Python 3
  ```bash
  python -m http.server --cgi 8000
  ```
  Python 2.7
  ```bash
  python -m SimpleHTTPServer 8000
  ```


# How to release new documentation

Building documentation for the Apache Airflow project also requires Python3.6 with pip and graphviz. You also need to have additional `apache/airflow` repository available.

### Prerequisite Tasks

You should install and set up all software from "Working with the project/Prerequisite tasks" section.

The following additional application must be installed to use the project:

* python3.6 or newer
* pip
* graphviz

**Debian installation:**

To install graphviz, pip for Debian, run following commands:
```bash
sudo apt install graphviz python3-pip -y
```

You should also add `$HOME/.local/bin` to `$PATH`, run following command:
```bash
export PATH=$HOME/.local/bin:$PATH;
```


### Clone repositories

It is necessary to configure 2 variables that point to directories with repositories and one that describe current Airflow version. The next steps will assume that these variables are available.
```bash
AIRFLOW_REPO=$HOME/airflow
AIRFLOW_SITE_REPO=$HOME/airflow-site
AIRFLOW_VERSION=1.10.9
```

```bash
git clone git@github.com:apache/airflow.git "${AIRFLOW_REPO}"
git clone git@github.com:apache/airflow-site.git "${AIRFLOW_SITE_REPO}"

cd "${AIRFLOW_SITE_REPO}" && git submodule update --init --recursive
```

### Instruction

To release a new documentation, follow these steps:

1.  To prepare and install Sphinx theme, run following commands:
    ```bash
    cd "${AIRFLOW_SITE_REPO}" && bash site.sh build-site
    cd "${AIRFLOW_SITE_REPO}" && bash site.sh prepare-theme
    cd "${AIRFLOW_SITE_REPO}/sphinx_airflow_theme" && pip3 install -e .
    ```
2.  To build documentation, run following commands:
    ```bash
    cd "${AIRFLOW_REPO}" && git checkout "${AIRFLOW_VERSION}"
    cd "${AIRFLOW_REPO}" && breeze build-docs
    ```

3.  Copy generated files from `${AIRFLOW_REPO}/docs/_build/html` to `${AIRFLOW_SITE_REPO}/docs-archive/<version>/`

    ```bash
    mkdir -p "${AIRFLOW_SITE_REPO}/docs-archive/${AIRFLOW_VERSION}"
    cp -r "${AIRFLOW_REPO}/docs/_build/html/." "${AIRFLOW_SITE_REPO}/docs-archive/${AIRFLOW_VERSION}"
    ```

    You can also mark the release as the latest stable version:

    ```bash
    echo "${AIRFLOW_VERSION}" > "${AIRFLOW_SITE_REPO}/docs-archive/stable.txt"
    ```

4.  Make a commit with generated documentation only.

    ```bash
    cd "${AIRFLOW_SITE_REPO}" && git checkout -b "docs-for-${AIRFLOW_VERSION}"
    cd "${AIRFLOW_SITE_REPO}" && git add .
    cd "${AIRFLOW_SITE_REPO}" && git commit -m "Docs for ${AIRFLOW_VERSION}"
    ```
5. To send changes to the remote server:

    ```bash
    cd "${AIRFLOW_SITE_REPO}" && git push origin "docs-for-${AIRFLOW_VERSION}"
    ```

# Publish site on Apache server (CI/CD)

Github Action has been configured to automatically publish artifacts for pull requests, so you can preview changes.

# Publish site on Apache server (manual way)

It is recommended to use Github Action to publish changes to the website, but in case of problems it is also possible to publish changes to the website manually.


## Prerequisite tasks

You should install and set up all software from "Working with the project/Prerequisite tasks" section.

The next steps will assume that these variable are available.
```bash
AIRFLOW_SITE_REPO=$HOME/airflow-site
AIRFLOW_SITE_ASF_SITE_REPO=$HOME/airflow-site-asf-site
```

You need to have the two copy of `apache/airflow-site` repository. The first contains `master` branch checked, the second - `asf-site`. To clone repository run following commands:
```bash
git clone git@github.com:apache/airflow-site.git "${AIRFLOW_SITE_REPO}"
git clone git@github.com:apache/airflow-site.git "${AIRFLOW_SITE_ASF_SITE_REPO}"

cd "${AIRFLOW_SITE_ASF_SITE_REPO}" && git checkout asf-site
cd "${AIRFLOW_SITE_REPO}" && git submodule update --init --recursive
```

*Known issues:*

Git worktree does not work properly with repositories that have submodules. Therefore, do not use this features and make multiple full copies of the repositories.

## Instruction

1. To run build site, run following command

    ```bash
    cd "${AIRFLOW_SITE_REPO}" && bash site.sh build-landing-pages
    cd "${AIRFLOW_SITE_REPO}" && bash site.sh build-site
    ```

2. Remove all files from `asf-site` branch

    ```bash
    cd "${AIRFLOW_SITE_ASF_SITE_REPO}" && git ls-files | xargs -P 16 rm -rf
    ```

3. Copy new release

    ```bash
    cp -vr "${AIRFLOW_SITE_REPO}/dist/." "${AIRFLOW_SITE_ASF_SITE_REPO}"
    ```

4. Commit changes

    ```bash
    cd "${AIRFLOW_SITE_ASF_SITE_REPO}" && git add .
    cd "${AIRFLOW_SITE_ASF_SITE_REPO}" && git commit -m "Update - $(date)"
    ```

5. Push changes

    ```bash
    cd "${AIRFLOW_SITE_ASF_SITE_REPO}" && git push origin asf-site
    ```

# Release and publish documentation in one go

###  Prerequisite tasks

You must have the software discussed in "Working with the project/Prerequisite tasks" and  "How to release new documentation" section installed.

### Instruction

It is necessary to configure 3 variables that point to directories with repositories and one that describe current Airflow version. The next steps will assume that these variables are available.
```bash
AIRFLOW_REPO=$HOME/airflow
AIRFLOW_SITE_REPO=$HOME/airflow-site
AIRFLOW_SITE_REPO_ASF_SITE=$HOME/airflow-site
AIRFLOW_VERSION=1.10.9
```

Run following commands to do a lot of magic in one go.
```bash
# Clone repository
git clone git@github.com:apache/airflow.git "${AIRFLOW_REPO}"
cd "${AIRFLOW_REPO}" && git checkout "${AIRFLOW_VERSION}"
git clone git@github.com:apache/airflow-site.git "${AIRFLOW_SITE_REPO}"
cd "${AIRFLOW_SITE_REPO}" && git submodule update --init --recursive
cd "${AIRFLOW_SITE_REPO}" && git checkout -b "docs-${AIRFLOW_VERSION}"
git clone git@github.com:apache/airflow-site.git "${AIRFLOW_SITE_ASF_SITE_REPO}"
cd "${AIRFLOW_SITE_ASF_SITE_REPO}" && git checkout asf-site

# Install Python dependencies for Airflow
cd "${AIRFLOW_REPO}" && git checkout 1.10.9 && pip3 install  -e .[doc]

# Build image for site environment
cd "${AIRFLOW_SITE_REPO}" && bash site.sh build-image

# Install themes
cd "${AIRFLOW_SITE_REPO}" && bash site.sh build-site
cd "${AIRFLOW_SITE_REPO}" && bash site.sh prepare-theme
cd "${AIRFLOW_SITE_REPO}/sphinx_airflow_theme/" && pip3 install -e .

# Build docs
cd "${AIRFLOW_REPO}/docs/" && bash build.sh

# Copy docs
rm -rf "${AIRFLOW_SITE_REPO}/docs-archive/${AIRFLOW_VERSION}"
mv "${AIRFLOW_REPO}/docs/_build/html" "${AIRFLOW_SITE_REPO}/docs-archive/${AIRFLOW_VERSION}"

# Set current version as stable
echo "${AIRFLOW_VERSION}" > "${AIRFLOW_SITE_REPO}/docs-archive/stable.txt"

# Create commit
cd "${AIRFLOW_SITE_REPO}" && git add .
cd "${AIRFLOW_SITE_REPO}" && git commit -m 'Docs for ${AIRFLOW_VERSION}'

# Push new documentation
cd "${AIRFLOW_SITE_REPO}" && git push origin origin
```

Once it is accepted and merged, wait for Github Action build to publish the changes.

# Additional tips:

## Using VM on GCP

You should set following variable:
```bash
GCP_ZONE="europe-west3-b"
GCP_INSTANCE_NAME="test-airflow-docs-build"
```

If you want to create VM on GCP, you could use following command:
```bash
gcloud compute instances create "${GCP_INSTANCE_NAME}" \
    --custom-memory=32GB \
    --custom-cpu=6 \
    --zone="${GCP_ZONE}" \
    --image-family="debian-10" \
    --image-project="debian-cloud"
```

To connect via SSH and forward local SSH key to VM, forward ports from VM run following command:
```bash
gcloud beta compute \
       ssh \
       --zone "${GCP_ZONE}" \
       "${GCP_INSTANCE_NAME}" \
       -- \
       -A \
       -L "8000:127.0.0.1:8000" \
       -L "3000:127.0.0.1:3000" \
       -L "1313:127.0.0.1:1313"
```

To delete VM, run following command:
```bash
gcloud compute instances delete "${GCP_INSTANCE_NAME}"  --zone="${GCP_ZONE}"
```

## Use RAM disk for build

If you want to create RAM disk, run following command:
```bash
sudo mkdir -p /mnt/ramdisk && sudo mount -t tmpfs -o size=16g tmpfs /mnt/ramdisk
```

To force Python to use RAM disk, run following command:
```bash
rm -rf $HOME/.local/lib/python3.7
mkdir -p $HOME/.local/lib/
mkdir -p /mnt/ramdisk/python3.7
ln -s  /mnt/ramdisk/python3.7 $HOME/.local/lib/python3.7
```

All environment variable used in guide should look as following:
```
AIRFLOW_REPO=/mnt/ramdisk/airflow
AIRFLOW_SITE_REPO=/mnt/ramdisk/airflow-site
AIRFLOW_SITE_ASF_SITE_REPO=/mnt/ramdisk/airflow-site-asf-site
```
