# Day 02 — Terraform Fundamentals: Plugins, Providers, Versions, Lock File, State

> **Exam:** HashiCorp Terraform Associate (004)
> **Objectives covered:** 2a (install and version providers), 2b (how Terraform uses providers), 2d (how Terraform uses and manages state), plus Terraform version management (part of objective 2 in the official learning path)
> **Time:** ~2 hours (Classes 1–8: 50 min · Labs 3–7: 55 min · Exam check: 15 min)
> **Source:** official HashiCorp docs and tutorials (links at the end), explained in plain words.
> **Lab environment:** Docker in Ubuntu (no LocalStack needed today).

---

## Contents

| # | Class | Exam objective |
| --- | --- | --- |
| 1 | [Terraform Core vs plugins](#class-1--terraform-core-vs-plugins) | 2b |
| 2 | [Providers: what they are and where they come from](#class-2--providers-what-they-are-and-where-they-come-from) | 2b |
| 3 | [The `terraform` block and `required_providers`](#class-3--the-terraform-block-and-required_providers) | 2a |
| 4 | [Version constraints](#class-4--version-constraints) | 2a |
| 5 | [How `terraform init` installs providers](#class-5--how-terraform-init-installs-providers) | 2a, 2b |
| 6 | [The dependency lock file](#class-6--the-dependency-lock-file-terraformlockhcl) | 2a |
| 7 | [Managing the Terraform CLI version](#class-7--managing-the-terraform-cli-version) | 2a |
| 8 | [Why Terraform needs state (deep)](#class-8--why-terraform-needs-state-deep) | 2d |
| L3 | [Lab 3 – Two providers in one config](#lab-3--two-providers-in-one-configuration-labs03-providers) | 2a, 2b |
| L4 | [Lab 4 – Break and fix a version constraint](#lab-4--break-and-fix-a-version-constraint) | 2a |
| L5 | [Lab 5 – `required_version` mismatch](#lab-5--required_version-mismatch) | 2a |
| L6 | [Lab 6 – Look inside the state file](#lab-6--look-inside-the-state-file) | 2d |
| L7 | [Lab 7 – Lock hashes for other platforms + plugin cache](#lab-7--lock-hashes-for-other-platforms--plugin-cache) | 2a |
| ✓ | [Exam check (12 questions)](#exam-check) | all |
| 👥 | [Team and customer angle](#team-and-customer-angle) | — |

---

## Class 1 – Terraform Core vs plugins

Terraform is split into two parts that run as **separate processes** and talk over **RPC**:

```mermaid
flowchart LR
  subgraph CORE["Terraform Core (terraform binary, Go)"]
    A["Read config + modules"] --> B["Build resource graph"]
    B --> C["Make and execute plan"]
    C --> D["Manage state"]
  end
  CORE -- "RPC" --> P["Provider plugin<br/>(e.g. aws, docker, random)<br/>auth + API calls<br/>resources, data sources, functions"]
  CORE -- "RPC" --> V["Provisioner<br/>(run scripts on a resource)"]
  P --> API["Platform API"]
```

| Terraform Core | Plugins |
| --- | --- |
| One statically compiled Go binary: the `terraform` CLI | Separate Go executables that Core starts and calls |
| Reads and interpolates config files and modules | **Provider plugins:** set up API client libraries, handle **authentication**, define **resources**, **data sources** and **functions** |
| Manages state | **Provisioner plugins:** run commands/scripts on a resource after create or before destroy (a few are built in; last resort, Day 13) |
| Builds the dependency graph, executes plans | Each plugin = one platform or service |
| Communicates with plugins over RPC | Know nothing about other plugins |

> **Exam tip:** Core never calls AWS directly. **Providers** do the API calls and authentication.

---

## Class 2 – Providers: what they are and where they come from

- A **provider** is a plugin that lets Terraform work with a cloud, SaaS or other API.
- **Every resource type comes from a provider.** `aws_s3_bucket` → AWS provider, `docker_container` → Docker provider.
  The first word of the resource type (before `_`) is the provider's local name.
- Some providers manage no infrastructure at all, they are **utilities** — e.g. `random` (random names/passwords), `tls`, `local`, `http`.
- Providers are **released separately from Terraform**, with their own version numbers and release cycles.
  Upgrading Terraform does not upgrade providers, and vice versa.
- Main public directory: the **Terraform Registry** (`registry.terraform.io`). Each provider has versioned documentation there
  (Documentation link in the provider header; switch version from the header menu).

**Registry tiers** (who maintains the provider)

| Tier | Maintained by | Example |
| --- | --- | --- |
| **Official** | HashiCorp | `hashicorp/aws`, `hashicorp/azurerm`, `hashicorp/random` |
| **Partner Premier** | Third-party companies meeting extra partner requirements | Large technology partners |
| **Partner** | Companies publishing providers for their own APIs (HashiCorp partner program) | Vendor-owned providers |
| **Community** | Individuals or groups under their own accounts | `kreuzwerker/docker` (used in Lab 2) |
| **Archived** | Official/partner providers no longer maintained | Deprecated APIs |

---

## Class 3 – The `terraform` block and `required_providers`

```hcl
terraform {
  required_version = "~> 1.12.0"          # which Terraform CLI versions may run this code (Class 7)

  required_providers {
    docker = {                            # LOCAL NAME used everywhere else in this module
      source  = "kreuzwerker/docker"      # SOURCE ADDRESS: where to download it
      version = "~> 4.2.0"                # VERSION CONSTRAINT (Class 4)
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "docker" {}                      # PROVIDER CONFIGURATION (settings such as region, endpoint, auth)
```

### Source address

Format: `[<HOSTNAME>/]<NAMESPACE>/<TYPE>`

| Part | Meaning | Example |
| --- | --- | --- |
| HOSTNAME (optional) | Registry host; default **`registry.terraform.io`** | `registry.terraform.io`, `app.terraform.io` (private registry) |
| NAMESPACE | Organisation that publishes it | `hashicorp`, `kreuzwerker` |
| TYPE | Platform it manages; usually the preferred local name | `aws`, `docker`, `random` |

`hashicorp/aws` is short for `registry.terraform.io/hashicorp/aws` (the fully-qualified address).

### Local names

- Unique **within a module**; the rest of the code refers to the provider only by this name.
- Use the provider's preferred name (`aws`, `docker`) so resources don't need a `provider =` argument.
- Two providers with the same type (e.g. two `http` providers)? Use compound names such as `hashicorp-http`, and set `provider =` on each resource.

### Implied providers (when you skip `required_providers`)

- If `source` is omitted, Terraform assumes **`registry.terraform.io/hashicorp/<local name>`**.
  That is why Lab 1 (S3 bucket) worked without a `terraform {}` block — it pulled `hashicorp/aws`.
- This only works for `hashicorp/*` providers; `kreuzwerker/docker` **must** be declared.
- Best practice: always declare `source` and `version` explicitly.

### Built-in `terraform` provider

- Built into Terraform; provides the `terraform_remote_state` data source (Day 18).
- Never declare it in `required_providers` (address `terraform.io/builtin/terraform`).

### Private / in-house providers (awareness)

Run a private registry, or put the binary in a filesystem mirror laid out as
`<hostname>/<namespace>/<type>/<version>/<platform>/` (e.g. `.../linux_amd64/`).

---

## Class 4 – Version constraints

| Operator | Meaning | Example | Allows |
| --- | --- | --- | --- |
| `=` or none | Exactly this version (cannot combine with others) | `= 4.2.0` | 4.2.0 only |
| `!=` | Exclude one version | `!= 4.2.1` | anything except 4.2.1 |
| `>` `>=` | Newer than / at least | `>= 4.0` | 4.0, 5.0, 9.9 ... |
| `<` `<=` | Older than / at most | `< 5.0.0` | below 5.0.0 |
| `~>` | **Only the rightmost component may increase** | see below | |
| `,` | AND — must satisfy all | `">= 4.2.0, < 5.0.0"` | 4.2.0 … 4.x |

**`~>` (pessimistic constraint) — learn by heart**

| Constraint | Allows | Does NOT allow |
| --- | --- | --- |
| `~> 4.2.0` | 4.2.1, 4.2.9 | 4.3.0 |
| `~> 4.2` | 4.3, 4.10 | 5.0 |

**Pre-releases** (`1.2.0-beta`): range operators (`>`, `>=`, `<`, `<=`, `~>`) **never** match them.
Use the exact version (`= 1.2.0-beta`) to select one.

**Best practice (official)**

| Where | Providers | Terraform core (`required_version`) |
| --- | --- | --- |
| **Reusable child module** | Minimum only: `>= 4.0` (no upper bound, so users aren't forced to upgrade many modules at once) | Minimum only: `>= 1.5.0` |
| **Root module** (where you run apply) | Lower **and** upper bound, usually `~>` | Pin major.minor with `~>`, e.g. `~> 1.12.0` |
| Third-party modules | Pin exact versions so updates happen only when you choose | — |

> If `version` is omitted, **any** version is accepted. In production always constrain versions.

---

## Class 5 – How `terraform init` installs providers

`terraform init` reads the configuration, works out which providers are needed, checks what is already
installed, downloads what is missing, **selects versions**, and writes the lock file.

**Selection rules**

1. **Lock file has an entry** → install exactly the recorded version (even if newer acceptable versions exist).
2. **No lock entry** → newest version that matches all constraints is installed and recorded.
3. An acceptable version is already installed → Terraform uses the newest installed one.
4. Provider not in the Registry and not installed locally → `init` **fails**; install it manually / via mirror.

**Where providers go:** `.terraform/providers/<hostname>/<namespace>/<type>/<version>/<os_arch>/`
(per working directory — that is why `.terraform/` is in `.gitignore`).

**`terraform init -upgrade`** → ignore the recorded versions, re-check the Registry and pick the newest
versions allowed by the constraints (can also **downgrade** if you lowered a constraint). Rewrites the lock file.

**Plugin cache (optional):** set `plugin_cache_dir` in the CLI config file (`~/.terraformrc`) so providers
are downloaded once and reused across all your lab folders — saves time and bandwidth (Lab 7).

**HCP Terraform / Terraform Enterprise** install providers on **every run**, using the lock file if present.

**Re-run `terraform init`** whenever you add/change a provider, module source or backend.

---

## Class 6 – The dependency lock file (`.terraform.lock.hcl`)

```hcl
# This file is maintained automatically by "terraform init".
# Manual edits may be lost in future updates.

provider "registry.terraform.io/kreuzwerker/docker" {
  version     = "4.2.0"              # exact version selected
  constraints = "~> 4.2.0"           # constraint from your config at the time
  hashes = [
    "h1:....",                       # preferred: hash of package contents
    "zh:....",                       # legacy: hash of the official .zip (one per platform)
  ]
}
```

| Fact | Detail |
| --- | --- |
| What it locks | **Providers only** — exact version, constraints seen, checksums |
| What it does NOT lock | **Modules** (always newest version that matches; pin modules with an exact version) |
| Location | Root module working directory, next to the `.tf` files |
| Created / updated by | `terraform init` (never edit by hand) |
| Commit to Git? | **Yes** — so the team and CI use identical provider versions; changes get code-reviewed |
| Checksums | Every installed package must match a recorded hash, otherwise `init` fails ("trust on first use") |
| `h1:` vs `zh:` | `h1:` = SHA256 of package contents (preferred, works with mirrors/unpacked); `zh:` = SHA256 of the official zip (legacy) |
| Other platforms | From the registry, signed hashes for all platforms are recorded. From mirrors only the current platform → use `terraform providers lock -platform=...` |
| Provider removed from config **and** state | `init` deletes its entry |

**Upgrade workflow (official):** change constraint if needed → `terraform init -upgrade` → `terraform plan`
(major versions may need code changes) → commit the new lock file **only if plan/apply succeed**.

---

## Class 7 – Managing the Terraform CLI version

```hcl
terraform {
  required_version = "~> 1.12.0"   # 1.12.x only
}
```

- If the installed CLI does not satisfy it, `terraform init` (and other commands) fail with
  **"Unsupported Terraform Core version"**, naming the file and line.
- `terraform version` prints CLI version, platform, provider versions, and says if a newer release exists.

**State and versions**

| Field in `terraform.tfstate` | Meaning | Changes when |
| --- | --- | --- |
| `version` | State **format** version (currently 4) | Only when the format itself changes |
| `terraform_version` | CLI version that last wrote the state | On every apply with a newer CLI |

- Newer patch/minor versions generally read existing state fine.
- An **older** CLI cannot work with state written in a newer format, and there is **no supported way to go back**.
  → In a team, never "try" a newer Terraform against shared state.

**Best practices (official)**

- Pin major.minor with `~>` so everyone can take patch fixes.
- Upgrade minor versions deliberately, read the changelog, run a plan.
- Re-check provider versions whenever you upgrade Terraform (they are versioned separately).
- Agree a team process; HCP Terraform lets you set the Terraform version per workspace.
- Locally we use **tfenv** (`tfenv use 1.12.2`) — it also reads a `.terraform-version` file in the folder.

---

## Class 8 – Why Terraform needs state (deep)

| Reason | Explanation |
| --- | --- |
| **1. Mapping to the real world** | Links each resource in config to its real object ID. Tags can't do this everywhere (not all resources support tags). Each real object must map to **only one** resource instance — importing the same object twice causes unpredictable behaviour. |
| **2. Metadata** | Stores dependencies, so Terraform knows the correct **destroy order** even after you delete the resource from config. Also records which (aliased) provider configuration was used. |
| **3. Performance** | Caches every resource's attributes. Small setups refresh everything on each plan; huge setups may use `-refresh=false` and `-target` to avoid slow API calls / rate limits — then cached state is trusted and may be stale if someone changed things outside Terraform. |
| **4. Syncing (teams)** | Local file doesn't work for teams. Use **remote state** with a backend that supports **locking**, so each run starts from the latest state and concurrent runs are blocked. |

---

## Lab 3 – Two providers in one configuration (`labs/03-providers`)

**Goal:** use an official provider (`hashicorp/random`) and a community provider (`kreuzwerker/docker`)
together, then inspect what `init` downloaded and recorded.

```bash
mkdir -p ~/terraform-learning/labs/03-providers
cd ~/terraform-learning/labs/03-providers
code main.tf
```

```hcl
terraform {
  required_version = "~> 1.12.0"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 4.2.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "docker" {}

# random provider: creates a random two-word name, e.g. "lucky-falcon"
resource "random_pet" "name" {
  length = 2
}

resource "docker_image" "nginx" {
  name         = "nginx:latest"
  keep_locally = true            # keep the image after destroy (faster next labs)
}

resource "docker_container" "web" {
  image = docker_image.nginx.image_id
  name  = "web-${random_pet.name.id}"   # depends on BOTH other resources
  ports {
    internal = 80
    external = 8001
  }
}

output "container_name" {
  value = docker_container.web.name
}
```

```bash
terraform init
```

Expected (shortened):

```
- Finding kreuzwerker/docker versions matching "~> 4.2.0"...
- Finding hashicorp/random versions matching "~> 3.6"...
- Installing kreuzwerker/docker v4.2.x...
- Installing hashicorp/random v3.x.x...
Terraform has created a lock file .terraform.lock.hcl ...
Terraform has been successfully initialized!
```

**Inspect**

```bash
terraform providers            # tree: which provider each part of the config needs
terraform version              # CLI + provider versions in use
cat .terraform.lock.hcl        # two provider blocks: version, constraints, hashes
find .terraform/providers -maxdepth 4 -type d   # registry.terraform.io/hashicorp/random/3.x.x/linux_amd64 ...
```

**Apply and check**

```bash
terraform apply -auto-approve  # Plan: 3 to add → Apply complete! Resources: 3 added
docker ps                      # container web-<random-name> on port 8001
curl -s localhost:8001 | head -n 4
terraform apply -auto-approve  # run again: "No changes." (declarative + idempotent)
```

Note in the first apply: `random_pet` and `docker_image` are created **in parallel** (independent),
then `docker_container` (depends on both).

Keep it running for Lab 6.

---

## Lab 4 – Break and fix a version constraint

**Goal:** see the lock file protect you, then change versions the right way.

1. In `main.tf`, change the docker constraint to an older major version:

   ```hcl
   version = "~> 3.0"
   ```

2. Run:

   ```bash
   terraform init
   ```

   It fails, because the **locked** version (4.2.x) no longer matches the new constraint. The error explains that
   the locked provider does not match the configured constraint and tells you to use `terraform init -upgrade`.

3. Read the message, then **undo** the change (back to `~> 4.2.0`) and run `terraform init` → success.
   (Don't actually downgrade a provider under real infrastructure without a plan and review.)

4. Upgrade practice with `random` (safe): change `version = "~> 3.6"` to `">= 3.0"`, then:

   ```bash
   terraform init              # keeps the locked version (lock file wins)
   terraform init -upgrade     # picks the newest 3.x+ allowed, rewrites the lock file
   git diff .terraform.lock.hcl   # see version/constraints/hashes change (after you commit once)
   terraform plan              # must still be "No changes" before you commit the new lock file
   ```

5. Put the constraint back to `~> 3.6` and run `terraform init -upgrade` again.

**Lesson:** constraints say *what is allowed*; the lock file says *what is used*. `-upgrade` is the only way to move.

---

## Lab 5 – `required_version` mismatch

**Goal:** see the core version guard. You have Terraform 1.12.2 (default) and 1.17.2 installed via tfenv.

1. In `main.tf` set `required_version = "~> 1.17.0"` and run:

   ```bash
   terraform version     # 1.12.2
   terraform validate
   ```

   → **Error: Unsupported Terraform Core version** (shows the file/line and the constraint).

2. Switch CLI and try again — **only `validate`, do NOT apply** (applying with 1.17 would upgrade the state's `terraform_version`):

   ```bash
   tfenv use 1.17.2
   terraform validate    # Success
   tfenv use 1.12.2      # back to the exam version
   ```

3. Restore `required_version = "~> 1.12.0"`.

4. Bonus: pin the CLI per folder for tfenv:

   ```bash
   echo "1.12.2" > .terraform-version
   tfenv list            # tfenv now picks 1.12.2 automatically in this folder
   ```

---

## Lab 6 – Look inside the state file

```bash
sudo apt-get install -y jq          # JSON tool (once)
jq '{version, terraform_version, serial, lineage}' terraform.tfstate
jq -r '.resources[] | "\(.type).\(.name)  provider=\(.provider)"' terraform.tfstate
terraform state list
terraform state show random_pet.name
```

What you see:

| Field | Meaning |
| --- | --- |
| `version` | state format (4) |
| `terraform_version` | `1.12.2` — the CLI that last wrote it |
| `serial` | increases on every state write (run another apply with a change and watch it grow) |
| `lineage` | unique ID of this state's "family" — prevents mixing up two different states |
| `resources[].provider` | full provider address, e.g. `provider["registry.terraform.io/hashicorp/random"]` (metadata, Class 8) |

**Refresh experiment (performance vs accuracy)**

```bash
docker stop $(terraform output -raw container_name)   # change reality outside Terraform
terraform plan -refresh=false     # trusts cached state → "No changes" (stale!)
terraform plan                    # refreshes → notices the container stopped → plans a change (usually replacement)
terraform apply -auto-approve     # back in sync
```

**Clean up**

```bash
terraform destroy -auto-approve   # 3 destroyed (image kept because keep_locally = true)
```

---

## Lab 7 – Lock hashes for other platforms + plugin cache

**Lock for Mac (your future MacBook) and Windows as well as Linux:**

```bash
terraform providers lock \
  -platform=linux_amd64 \
  -platform=darwin_arm64 \
  -platform=windows_amd64
cat .terraform.lock.hcl     # more zh: hashes now — init will verify on all three platforms
```

**Shared plugin cache (download each provider once for all labs):**

```bash
mkdir -p ~/.terraform.d/plugin-cache
cat > ~/.terraformrc <<'EOF'
plugin_cache_dir = "$HOME/.terraform.d/plugin-cache"
EOF
rm -rf .terraform && terraform init      # providers now land in the cache, linked into .terraform/
ls ~/.terraform.d/plugin-cache/registry.terraform.io/
```

**Commit**

```bash
cd ~/terraform-learning
git add labs/03-providers notes/day02.md
git status        # lock file + main.tf + .terraform-version; NOT .terraform/ or *.tfstate
git commit -m "Day 2: providers, versions, lock file, state labs"
git push
```

---

## Exam check

<details><summary><b>1.</b> Which part of Terraform makes the actual API calls to AWS?</summary>

The AWS **provider** plugin. Terraform Core builds the graph/plan and manages state; it talks to providers over RPC.
</details>

<details><summary><b>2.</b> What is the full address of <code>source = "hashicorp/aws"</code>?</summary>

<code>registry.terraform.io/hashicorp/aws</code> (hostname defaults to the public Terraform Registry).
</details>

<details><summary><b>3.</b> A config uses <code>resource "aws_instance"</code> but has no <code>required_providers</code>. What happens on init?</summary>

Terraform infers local name <code>aws</code> and source <code>registry.terraform.io/hashicorp/aws</code>, and installs the newest version (no constraint). Works only for hashicorp-namespace providers; best practice is to declare it.
</details>

<details><summary><b>4.</b> What does <code>version = "~> 2.3.0"</code> allow? And <code>"~> 2.3"</code>?</summary>

<code>~> 2.3.0</code>: 2.3.x only (not 2.4). <code>~> 2.3</code>: 2.3 up to any 2.x (not 3.0).
</details>

<details><summary><b>5.</b> Which constraint style should a reusable module use for providers?</summary>

Minimum only (<code>>=</code>). Root modules add an upper bound (usually <code>~></code>).
</details>

<details><summary><b>6.</b> The lock file says 4.2.0, and 4.2.5 now exists and matches the constraint. What does <code>terraform init</code> install?</summary>

4.2.0 — the locked version. Only <code>terraform init -upgrade</code> moves to 4.2.5.
</details>

<details><summary><b>7.</b> Does <code>.terraform.lock.hcl</code> lock module versions? Should it be committed?</summary>

No, providers only (pin modules with exact versions). Yes, commit it.
</details>

<details><summary><b>8.</b> Where does <code>terraform init</code> store downloaded providers by default?</summary>

In <code>.terraform/providers/</code> inside the working directory (unless a plugin cache / mirror is configured).
</details>

<details><summary><b>9.</b> What error do you get if the Terraform CLI doesn't satisfy <code>required_version</code>?</summary>

"Unsupported Terraform Core version", pointing at the constraint's file and line.
</details>

<details><summary><b>10.</b> Give the four purposes of Terraform state.</summary>

Mapping config to real objects, metadata (dependencies/destroy order, provider used), performance (attribute cache), syncing for teams (remote state + locking).
</details>

<details><summary><b>11.</b> What is the risk of <code>terraform plan -refresh=false</code>?</summary>

Terraform trusts cached state; changes made outside Terraform are not detected, so the plan can be wrong.
</details>

<details><summary><b>12.</b> You upgraded the AWS provider with <code>init -upgrade</code> and the plan now fails. Should you commit the new lock file?</summary>

No. Commit the updated lock file only after plan/apply succeed; fix the code or revert the constraint first.
</details>

---

## Team and customer angle

**What to set up in a real team (talking points for your infra team):**

1. Every root module has a `terraform {}` block with `required_version = "~> 1.x.0"` and `~>` provider constraints.
2. `.terraform.lock.hcl` is committed; provider upgrades are a normal PR: `init -upgrade` → plan → review → merge.
3. CI runs `terraform init` (it respects the lock file) so laptops and pipelines use identical versions.
4. Reusable modules declare **minimum** versions only.
5. A shared plugin cache or internal mirror speeds up CI and works in restricted networks.
6. Upgrades of Terraform itself are planned (changelog, test in a non-prod state first) — state can't be downgraded.

**For customers:** "Version pinning plus the lock file means the code that was tested is exactly the code
that runs in production. No surprise provider upgrade can break a deployment on a Friday evening."

---

## Today's commands

| Command | Purpose |
| --- | --- |
| `terraform init` | Install providers per lock file / constraints; create lock file |
| `terraform init -upgrade` | Pick newest allowed provider versions; rewrite lock file |
| `terraform providers` | Show provider requirements tree |
| `terraform providers lock -platform=...` | Add checksums for other OS/CPU platforms |
| `terraform version` | CLI + provider versions |
| `terraform state list` / `state show <addr>` | Inspect state |
| `terraform plan -refresh=false` | Plan from cached state only (fast, may be stale) |
| `terraform output -raw <name>` | Print one output value without quotes |
| `tfenv use <ver>` / `.terraform-version` | Switch / pin the Terraform CLI |

---

## Sources (official)

- [How Terraform works with plugins](https://developer.hashicorp.com/terraform/plugin/how-terraform-works)
- [Providers overview](https://developer.hashicorp.com/terraform/language/providers)
- [Provider requirements](https://developer.hashicorp.com/terraform/language/providers/requirements)
- [Version constraints](https://developer.hashicorp.com/terraform/language/expressions/version-constraints)
- [Dependency lock file](https://developer.hashicorp.com/terraform/language/files/dependency-lock)
- [Tutorial: Manage Terraform versions](https://developer.hashicorp.com/terraform/tutorials/configuration-language/versions)
- [Tutorial: Lock and upgrade provider versions](https://developer.hashicorp.com/terraform/tutorials/configuration-language/provider-versioning)
- [Purpose of Terraform state](https://developer.hashicorp.com/terraform/language/state/purpose)

**Next:** Day 03 — Core workflow in depth (official Section 3): `init`, `fmt`, `validate`, `plan` (all key flags, saved plans),
`apply`, `destroy`, dependency graph.
