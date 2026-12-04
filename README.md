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

Apache Airflow website
======================

[![Build docs](https://github.com/apache/airflow-site/actions/workflows/build.yml/badge.svg)](https://github.com/apache/airflow-site/actions/workflows/build.yml)

This is a repository of [Apache Airflow website](https://airflow.apache.org).
The repository of Apache Airflow can be found [here](https://github.com/apache/airflow/).

# General directory structure

- docs-archive - directory containing archived documentation versions and shell script generating docs index,
- landing-pages - directory containing the source code of landing pages,
- license-templates - directory containing license templates,
- sphinx_airflow_theme - directory containing source code of sphinx theme for Apache Airflow documentation site.

For more detailed description of directory structure, please refer to [contributor's guide](CONTRIBUTE.md).

# Getting started

The full, step-by-step setup (macOS and Debian/Ubuntu, verification, and troubleshooting) is in the
[contributor's guide](CONTRIBUTE.md#prerequisite-tasks). In short:

1. Install git, Node.js 24.15.0 or later (use [nvm](https://github.com/nvm-sh/nvm)), Hugo >= 0.170.0 and
   [uv](https://docs.astral.sh/uv/). On macOS:

   ```bash
   brew install hugo uv
   nvm install 24 && nvm use 24
   ```

   Sass is installed with the Node dependencies (step 3); there is nothing separate to install.

2. Clone the repository **with its submodules**. The Docsy theme is a git submodule and the site cannot
   build without it:

   ```bash
   git clone --recurse-submodules git@github.com:<your-github-user>/airflow-site.git
   cd airflow-site
   ```

   If you already cloned without `--recurse-submodules`, run `git submodule update --init --recursive`.

3. Install the Node dependencies (installs Yarn if it is missing):

   ```bash
   ./site.sh install-node-deps
   ```

4. Build the site, or preview the landing pages:

   ```bash
   ./site.sh build-site
   ./site.sh preview-landing-pages
   ```

In order to work with documentation theme, please refer to
[Sphinx Airflow theme's readme file](sphinx_airflow_theme/README.md).

For more detailed description of `site.sh` capabilities, please refer to [contributor's guide](CONTRIBUTE.md).

# [Contributor's guide](CONTRIBUTE.md)

If you'd like to contribute to the Apache Airflow website project, read our [contributor's guide](CONTRIBUTE.md)
where you can find detailed instructions on how to work with the website.
