# Day 01 — Infrastructure as Code and How Terraform Works

> **Exam:** HashiCorp Terraform Associate (004)
> **Objectives covered:** 1a (define IaC), 1b (benefits of IaC patterns), 1c (multi-cloud, hybrid, service-agnostic workflows), 2d intro (state)
> **Time:** ~2 hours (Classes 1–8: 50 min · Labs: 50 min · Exam check + pitch: 20 min)
> **Source:** official HashiCorp tutorials and docs (links at the end), explained in plain words.
> **Lab environment:** see the repo [README](../README.md) (WSL2 + Docker + LocalStack).

---

## Contents

| # | Class | Exam objective |
| --- | --- | --- |
| 1 | [What is Infrastructure as Code](#class-1--what-is-infrastructure-as-code) | 1a |
| 2 | [Why IaC: the problems it solves and its benefits](#class-2--why-iac-problems-and-benefits) | 1b |
| 3 | [Types of IaC tools and where Terraform fits](#class-3--types-of-iac-tools-and-where-terraform-fits) | 1a, 1b |
| 4 | [What Terraform is: core, providers, HCL](#class-4--what-terraform-is-core-providers-hcl) | 1c, 2b |
| 5 | [The Terraform workflow, step by step](#class-5--the-terraform-workflow-step-by-step) | 3a (preview) |
| 6 | [State: Terraform's memory](#class-6--state-terraforms-memory) | 2d |
| 7 | [Working as a team](#class-7--working-as-a-team) | 8 (preview) |
| 8 | [Use cases, multi-cloud and CloudFormation comparison](#class-8--use-cases-multi-cloud-and-cloudformation) | 1c |
| L1 | [Lab 1 – S3 bucket on LocalStack](#lab-1--s3-bucket-on-localstack-labs01-first-bucket) | 3 (preview) |
| L2 | [Lab 2 – Official Docker tutorial: nginx](#lab-2--official-docker-tutorial-nginx-labs02-docker-nginx) | 3 (preview) |
| ✓ | [Exam check (10 questions)](#exam-check) | all |
| 🎤 | [Customer pitch](#customer-pitch-2-minutes) | — |

---

## Class 1 – What is Infrastructure as Code

**Definition (1a):** Infrastructure as Code (IaC) means managing infrastructure — servers, networks,
load balancers, databases, DNS, permissions — through **configuration files** instead of a graphical
console or one-off manual commands.

Because the definition lives in files:

- it can be **versioned** (Git: who changed what, when, why),
- it can be **reviewed** before it runs (pull request),
- it can be **reused** (same code → dev, QA, prod; same module → many teams),
- it can be **shared** and it **documents itself** (the code shows what exists).

**Before IaC vs with IaC**

| Activity | Manual (console / ad hoc) | With IaC |
| --- | --- | --- |
| Create a new environment | Hours or days of clicks, from memory or a runbook | `terraform apply` in minutes |
| Know what exists | Look around the console, ask people | Read the code + state |
| Make a change | Click and hope; no record | PR → plan → review → apply; full history in Git |
| Repeat in another region/account | Do it all again, slightly differently | Same code, different variables |
| Recover from a disaster | Rebuild from memory | Re-apply the code |
| Audit / compliance | Screenshots, spreadsheets | Git log + plan output + policies |

> **Key idea:** with IaC the *code* is the source of truth for what infrastructure *should* look like.

---

## Class 2 – Why IaC: problems and benefits

### Problems of manual infrastructure

| Problem | What it means | Real example |
| --- | --- | --- |
| **Configuration drift** | Environments slowly become different | "It works in QA but not in prod" |
| **Snowflake servers** | Each server is unique, nobody knows exactly how it was built | Fear of rebooting or replacing an old server |
| **No audit trail** | Nobody knows who changed a security group and why | Incident investigations take days |
| **Slow and error-prone** | Human steps get skipped or done wrong | A missed route table entry breaks a release |
| **Knowledge in people's heads** | Only one engineer knows how it was built | Leave or vacation = risk |

### Benefits of IaC patterns (1b) — learn this table for the exam

| Benefit | Explanation |
| --- | --- |
| **Consistency / repeatability** | Same code → same result, every time, in every environment |
| **Version control** | Every change tracked; easy to see history and roll the *code* back |
| **Collaboration and review** | Changes go through PRs; the `plan` shows impact before anything changes |
| **Reusability** | Modules capture standards once and reuse them everywhere |
| **Speed and automation** | Whole environments in minutes; can run in CI/CD pipelines |
| **Self-documentation** | The code describes the infrastructure |
| **Reduced risk** | Fewer manual steps, predictable changes, easier disaster recovery |
| **Cost control** | Disposable environments (create in the morning, destroy at night) |

---

## Class 3 – Types of IaC tools and where Terraform fits

| Type | What it does | Examples | Typical question it answers |
| --- | --- | --- | --- |
| Ad hoc scripts | Step-by-step commands | Bash, PowerShell, Python + boto3 | "Run these 20 steps" |
| Configuration management | Installs and configures software **on existing servers** | Ansible, Chef, Puppet | "Install nginx and set this config on 50 servers" |
| Server templating | Builds machine/container **images** | Packer, Docker | "Bake a golden AMI / container image" |
| Orchestration | Runs and scales containers | Kubernetes, ECS | "Keep 5 copies of this container running" |
| **Provisioning** | **Creates the infrastructure itself** | **Terraform**, CloudFormation, Pulumi, ARM/Bicep | "Create the VPC, subnets, ALB, RDS, IAM" |

Tools are often **combined**: Packer builds the image → **Terraform** creates the servers/cluster from it →
Kubernetes runs the containers → Ansible configures what is left.

### Declarative vs procedural (very important)

**Procedural (imperative)** = you write the **steps**. You must handle "what if it already exists?" yourself.

```bash
# Procedural: create 3 buckets (run twice and you get errors or duplicates)
for i in 1 2 3; do
  aws s3api create-bucket --bucket "app-logs-$i" --region ap-south-1 \
    --create-bucket-configuration LocationConstraint=ap-south-1
done
```

**Declarative** = you describe the **end state**. The tool compares it with reality and does only what is needed.

```hcl
# Declarative: "there should be 3 buckets"
resource "aws_s3_bucket" "logs" {
  count  = 3
  bucket = "app-logs-${count.index + 1}"
}
```

Run it once → 3 buckets created. Run it again → **no changes**. Change `count` to 2 → Terraform destroys only bucket 3.
This property (running again gives the same result) is called **idempotency**.

> **Terraform is declarative.** You describe *what*; Terraform works out *how* and *in which order*.

---

## Class 4 – What Terraform is: core, providers, HCL

**Terraform** is HashiCorp's IaC tool. It uses **HCL (HashiCorp Configuration Language)**, a declarative,
human-readable language, and manages the full lifecycle of resources: create, read, update, delete.

According to HashiCorp, its main advantages are: it works across **multiple cloud platforms**, the language is
**quick to write**, its **state** tracks changes across deployments, and configuration can live in **version control**
for safe collaboration.

### Architecture

```mermaid
flowchart LR
  CFG[".tf files (HCL)<br/>desired state"] --> CORE["Terraform Core<br/>(the terraform binary)"]
  ST[("terraform.tfstate<br/>current known state")] <--> CORE
  CORE -- "plugin protocol (RPC)" --> P1["AWS provider"]
  CORE -- "plugin protocol (RPC)" --> P2["Docker provider"]
  CORE -- "plugin protocol (RPC)" --> P3["Azure / GitHub / ... provider"]
  P1 -- "AWS API" --> R1["AWS (or LocalStack)"]
  P2 -- "Docker API" --> R2["Docker Engine"]
  P3 -- "API" --> R3["Other platforms"]
  REG["Terraform Registry<br/>registry.terraform.io"] -. "terraform init downloads" .-> P1
```

| Part | What it is | Remember |
| --- | --- | --- |
| **Terraform Core** | The `terraform` binary. Reads config + state, builds the dependency graph, makes the plan | Knows nothing about AWS by itself |
| **Providers** | Separate plugins that translate Terraform's requests into real API calls | 1,000+ in the Registry (AWS, Azure, GCP, Kubernetes, GitHub, Docker, Datadog, Cloudflare, VMware...); anyone can write one |
| **Terraform Registry** | Public catalogue of providers and modules | `terraform init` downloads providers from here |
| **Resource** | One infrastructure object managed by Terraform | `resource "aws_s3_bucket" "first" { ... }` |
| **Data source** | Reads something that already exists (does not create it) | `data "aws_ami" "latest" { ... }` (Day 7+) |
| **Module** | A reusable group of resources (a folder of `.tf` files) | Like a CloudFormation nested stack (Day 15+) |
| **State** | Terraform's record of what it manages | Class 6 |

### Anatomy of a resource block

```hcl
resource "aws_s3_bucket" "first" {
#  ^         ^              ^
#  |         |              └─ local NAME you choose (unique within the module)
#  |         └─ resource TYPE (prefix "aws_" = comes from the aws provider)
#  └─ block type
  bucket = "prateek-first-bucket"   # ARGUMENT: a setting you provide
}

# Address of this resource:  aws_s3_bucket.first
# Reference an ATTRIBUTE:    aws_s3_bucket.first.arn   (value known after apply)
```

---

## Class 5 – The Terraform workflow, step by step

HashiCorp's workflow: **scope → author → init → plan → apply** (and `destroy` when finished).

| Step | Command | What happens inside | Files touched |
| --- | --- | --- | --- |
| Write | (editor) | You describe the desired state in `.tf` files | `*.tf` |
| Format | `terraform fmt` | Rewrites files into the standard style (indent, alignment) | `*.tf` |
| Initialize | `terraform init` | Reads `required_providers`, downloads providers/modules, sets up the backend | creates `.terraform/`, `.terraform.lock.hcl` |
| Validate | `terraform validate` | Checks syntax and internal consistency. **No API calls** | none |
| Plan | `terraform plan` | Refreshes state against real infra, compares with config, prints the changes. **Changes nothing** | none (can save with `-out`) |
| Apply | `terraform apply` | Shows the plan, asks `yes`, calls provider APIs in dependency order, writes state | `terraform.tfstate`, `terraform.tfstate.backup` |
| Destroy | `terraform destroy` | Plans deletion of everything in state, asks `yes`, deletes in reverse dependency order | state becomes empty |

### Reading a plan

| Symbol | Meaning |
| --- | --- |
| `+` | create |
| `-` | destroy |
| `~` | update in place (resource stays, a setting changes) |
| `-/+` | destroy, then create a replacement (default replacement order) |
| `+/-` | create the replacement first, then destroy the old (`create_before_destroy`, Day 12) |
| `<=` | read a data source |
| `# forces replacement` | marks the argument that cannot be changed in place |
| `(known after apply)` | value only exists after the real object is created (IDs, ARNs, IPs) |

Last line of every plan: `Plan: X to add, Y to change, Z to destroy.` — read it before typing `yes`.

### Important behaviours (exam favourites)

- `plan` never changes infrastructure.
- `apply` without a saved plan **creates a new plan** and asks for confirmation (`-auto-approve` skips the question).
- If `apply` fails half-way, **Terraform does not roll back automatically** (unlike CloudFormation).
  Resources already created stay, and are recorded in state. You fix the code and apply again.
- Independent resources are created **in parallel** (default 10 at a time); dependent ones wait.

---

## Class 6 – State: Terraform's memory

Terraform keeps a **state file** (`terraform.tfstate`, JSON). HashiCorp calls it the record of your real
infrastructure and the **source of truth** Terraform compares your configuration against.

**Why state is needed**

| Purpose | Explanation |
| --- | --- |
| **Mapping** | Links `aws_s3_bucket.first` in code to the real object (`id = prateek-first-bucket`) |
| **Metadata** | Remembers dependencies, so it can destroy in the right order even if code is deleted |
| **Performance** | Caches attribute values, so large setups don't query every API every time |
| **Change detection** | Plan = config vs state (refreshed from real infra) |

**What is inside** (open it after Lab 2 with `terraform show` or `cat terraform.tfstate`):
Terraform version, a `serial` number (increases each write), a `lineage` ID, and one entry per resource with
**all its attributes** — including secrets such as database passwords, in plain text.

**Rules to remember**

- Never edit state by hand; use `terraform state ...` commands (Day 18).
- Never commit `*.tfstate` to Git (our `.gitignore` blocks it) — it can contain secrets.
- Local state (default) = a file in the folder: fine for learning, wrong for teams.
- Teams use a **remote backend** (S3, HCP Terraform) with **locking** (Class 7, Day 18).
- `terraform.tfstate.backup` = the previous version, written automatically by local state.

---

## Class 7 – Working as a team

| Need | Solution |
| --- | --- |
| Everyone uses the same state | **Remote backend** (S3, Azure Storage, GCS, HCP Terraform) |
| Two people must not apply at once | **State locking** (S3 lock file, HCP Terraform built in) |
| Review before change | Git PR + plan output |
| Consistent place to run | CI/CD pipeline or **HCP Terraform** remote runs |

**HCP Terraform** (HashiCorp's hosted service, formerly Terraform Cloud): shared state, a stable run
environment, protection against two people changing things at the same time, and VCS integration — connect
GitHub/GitLab and it proposes changes (plans) automatically on commits. The official intro page says it is free
for up to five users. **Terraform Enterprise** is the self-hosted version. (Deep dive: Days 23–26.)

---

## Class 8 – Use cases, multi-cloud and CloudFormation

### Official use cases (customer talking points)

| Use case | In one line |
| --- | --- |
| Multi-cloud deployment | One workflow across clouds; manages cross-cloud dependencies; better fault tolerance |
| Application infrastructure | Deploy, scale, monitor multi-tier apps; DB before web tier automatically |
| Self-service clusters | Platform team publishes modules with standards; product teams self-serve (ServiceNow integration in HCP Terraform) |
| Policy compliance | Policy as code (Sentinel) checks changes **before** apply, instead of slow ticket reviews |
| PaaS setup | Heroku apps, add-ons, DNS, Cloudflare CDN — no web console |
| Software-defined networking | Network follows app needs; Consul-Terraform-Sync automates updates |
| Kubernetes | Create clusters and manage what runs inside (deployments, services) |
| Parallel environments | Create/destroy dev, test, QA quickly → lower cost |
| Software demos | Spin up demo environments on any cloud, at any size |

### Objective 1c in one paragraph

Terraform is **provider-based**. Because providers exist for public clouds (AWS, Azure, GCP), private/on-prem
platforms (VMware, OpenStack) and SaaS/services (GitHub, Datadog, Cloudflare, Kubernetes), the **same language
(HCL), same workflow (init → plan → apply) and same state model** work for **multi-cloud**, **hybrid**
(on-prem + cloud) and **service-agnostic** setups. One configuration can even use several providers at once.

### CloudFormation → Terraform (your 16 years of AWS experience, translated)

| CloudFormation | Terraform | Difference to remember |
| --- | --- | --- |
| Template (YAML/JSON) | `.tf` files (HCL) | HCL supports loops, functions, modules more naturally |
| Stack | Root module folder + its state | You manage where state lives |
| Parameters | Input variables | Day 9 |
| Outputs | Outputs | Day 9 |
| Mappings / Conditions | Maps + conditional expressions | Day 10–11 |
| Nested stacks | Modules | Day 15 |
| Change set | `terraform plan` | Plan is always shown before apply |
| Stack drift detection | `terraform plan -refresh-only` | Day 19 |
| Automatic rollback on failure | **No automatic rollback** | Fix code and re-apply |
| State stored by AWS | State stored by you (S3 / HCP Terraform) | Must secure and lock it |
| AWS only | Any provider | Multi-cloud, SaaS, on-prem |

### Licence note (interview question)

In August 2023 HashiCorp changed Terraform's licence from open source (MPL) to the Business Source License (BSL).
The community forked the last open version as **OpenTofu** (Linux Foundation). IBM completed its acquisition of
HashiCorp in 2025. Terraform remains free to use for managing your own infrastructure; the exam is about Terraform.

---

## Lab 1 – S3 bucket on LocalStack (`labs/01-first-bucket`)

**Goal:** prove the chain Terraform → tflocal → LocalStack works. *(Done during setup.)*

```hcl
provider "aws" {                       # which provider to use and how to configure it
  region = "ap-south-1"                # Mumbai
}

resource "aws_s3_bucket" "first" {     # type aws_s3_bucket, local name "first"
  bucket = "prateek-first-bucket"      # argument: bucket name (must be globally unique on real AWS)
}

output "bucket_name" {                 # value printed after apply
  value = aws_s3_bucket.first.bucket   # reference: <TYPE>.<NAME>.<ATTRIBUTE>
}
```

```bash
localstack start -d
cd ~/terraform-learning/labs/01-first-bucket
tflocal init                   # AWS provider downloaded; .terraform/ + .terraform.lock.hcl created
tflocal plan                   # Plan: 1 to add, 0 to change, 0 to destroy
tflocal apply -auto-approve    # Apply complete! Resources: 1 added ... Outputs: bucket_name = "prateek-first-bucket"
awslocal s3 ls                 # prateek-first-bucket
tflocal destroy -auto-approve  # Destroy complete! Resources: 1 destroyed
localstack stop
```

> We did not write a `terraform { required_providers { ... } }` block here, so Terraform picked the latest
> `hashicorp/aws` automatically. In real projects always pin versions (Lab 2 shows how; Day 3 goes deep).

---

## Lab 2 – Official Docker tutorial: nginx (`labs/02-docker-nginx`)

**Goal:** run HashiCorp's official first tutorial ("Get Started – Docker") fully on your PC: create an nginx
web server container, view it in a browser, change it, inspect state, destroy it. No LocalStack needed —
use plain `terraform`, because the target is your local Docker, not AWS.

### Step 1 – Code

```bash
mkdir -p ~/terraform-learning/labs/02-docker-nginx
cd ~/terraform-learning/labs/02-docker-nginx
code main.tf
```

```hcl
terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"   # <namespace>/<type> in the Terraform Registry
      version = "~> 4.2.0"             # allow 4.2.x only (not 4.3)
    }
  }
}

provider "docker" {}                   # empty = use the local Docker socket (/var/run/docker.sock)

resource "docker_image" "nginx" {
  name         = "nginx:latest"        # image to pull from Docker Hub
  keep_locally = false                 # delete the image on destroy
}

resource "docker_container" "nginx" {
  image = docker_image.nginx.image_id  # REFERENCE → implicit dependency: image first, then container
  name  = "tutorial"                   # container name shown in `docker ps`
  ports {                              # nested block
    internal = 80                      # nginx listens on 80 inside the container
    external = 8000                    # reachable on your PC at port 8000
  }
}
```

| Concept seen | Where |
| --- | --- |
| `terraform` block + `required_providers` | provider source + version constraint (`~>`) |
| Third-party provider | `kreuzwerker/docker` (not `hashicorp/`) — providers come from many publishers |
| Two resources, one dependency | `docker_container` references `docker_image.nginx.image_id` |
| Nested block | `ports { ... }` |

### Step 2 – Core workflow

```bash
terraform init       # Installing kreuzwerker/docker v4.2.x ... Terraform has been successfully initialized!
terraform fmt        # prints nothing if already formatted; prints file names it fixed
terraform validate   # Success! The configuration is valid.
terraform apply      # Plan: 2 to add, 0 to change, 0 to destroy. → type: yes
```

Expected: `Apply complete! Resources: 2 added, 0 changed, 0 destroyed.`
Open **http://localhost:8000** in the Windows browser → *"Welcome to nginx!"*
(WSL2 forwards `localhost` ports to Windows automatically.)

**Files now in the folder**

| File / folder | What it is | Commit to Git? |
| --- | --- | --- |
| `main.tf` | Your code | ✅ |
| `.terraform.lock.hcl` | Exact provider version + checksums chosen by `init` | ✅ |
| `.terraform/` | Downloaded provider binaries | ❌ (re-created by `init`) |
| `terraform.tfstate` | State | ❌ (may contain secrets) |
| `terraform.tfstate.backup` | Previous state | ❌ |

### Step 3 – Inspect state

```bash
terraform state list   # docker_container.nginx
                       # docker_image.nginx
terraform show         # all attributes of both resources, read from terraform.tfstate
docker ps              # the same container "tutorial", seen by Docker itself
```

Terraform's state and Docker agree → state is Terraform's map of reality.

### Step 4 – Change something and watch a replacement

Edit `main.tf`: `external = 8000` → `external = 8080`, save, then:

```bash
terraform apply
```

In the plan look for:

```
  # docker_container.nginx must be replaced
-/+ resource "docker_container" "nginx" {
      ...
      ~ ports { # forces replacement
          ~ external = 8000 -> 8080 # forces replacement
...
Plan: 1 to add, 0 to change, 1 to destroy.
```

A container's port mapping cannot be changed while it runs, so the provider must **destroy and recreate** it.
The image is untouched. Type `yes`, then open **http://localhost:8080**.

*Experiment:* change `name = "tutorial"` to `"tutorial-2"` and plan again — also a replacement. Change it back.

### Step 5 – Destroy

```bash
terraform destroy      # Plan: 0 to add, 0 to change, 2 to destroy. → yes
docker ps              # empty: container gone
terraform state list   # empty: state has nothing
```

Order: container first, then image (reverse of creation), because of the dependency.

### Step 6 – Save the work to GitHub

```bash
cd ~/terraform-learning
git add .
git status             # only .tf, .terraform.lock.hcl, notes — no .terraform/ or *.tfstate
git commit -m "Day 1: IaC notes + docker lab"
git push
```

---

## Exam check

Answer without looking, then compare.

<details><summary><b>1.</b> What is Infrastructure as Code?</summary>

Managing infrastructure through configuration files instead of manual/console steps, so it can be versioned, reviewed, reused and shared.
</details>

<details><summary><b>2.</b> Name four benefits of IaC patterns.</summary>

Consistency/repeatability, version control and audit trail, review before change (plan), reusability (modules), speed/automation, self-documentation, lower risk, cost control.
</details>

<details><summary><b>3.</b> Terraform is declarative. What does that mean in practice?</summary>

You describe the desired end state; Terraform compares it with state/real infra and decides which actions are needed and in what order. Re-running with no code changes produces no changes (idempotent).
</details>

<details><summary><b>4.</b> How does Terraform talk to AWS, Azure, Docker and GitHub?</summary>

Through providers: plugins that Terraform Core calls, which translate requests into each platform's API calls. They are downloaded from the Terraform Registry by <code>terraform init</code>.
</details>

<details><summary><b>5.</b> Why does Terraform need a state file?</summary>

To map resources in code to real objects, store metadata such as dependencies, cache attributes for performance, and detect changes by comparing configuration against it.
</details>

<details><summary><b>6.</b> Which command downloads providers, and which file records their exact versions?</summary>

<code>terraform init</code>; <code>.terraform.lock.hcl</code> (commit it to Git).
</details>

<details><summary><b>7.</b> Does <code>terraform validate</code> contact the cloud provider?</summary>

No. It checks syntax and internal consistency only. <code>plan</code> is the command that talks to real infrastructure.
</details>

<details><summary><b>8.</b> In the lab, why did changing the external port show <code>-/+</code>?</summary>

The port mapping cannot be updated in place, so the provider marks it <code># forces replacement</code>: Terraform destroys the old container and creates a new one.
</details>

<details><summary><b>9.</b> An apply fails after creating 3 of 5 resources. What does Terraform do?</summary>

It stops. It does not roll back automatically. The 3 created resources stay and are recorded in state. You fix the problem and run apply again; Terraform creates only what is missing.
</details>

<details><summary><b>10.</b> Why is Terraform suited to multi-cloud and hybrid setups compared with CloudFormation?</summary>

Providers exist for all major clouds, on-prem platforms and SaaS, so one language, one workflow and one state model manage everything — even several providers in one configuration. CloudFormation only manages AWS.
</details>

---

## Customer pitch (2 minutes)

Practise saying this out loud in your own words.

> "Today your infrastructure is built through the console and scripts, so environments slowly drift apart and
> changes are not recorded. With Terraform, all infrastructure lives in code. Every change goes through Git
> review, the plan shows exactly what will change before anything happens, and the same code builds identical
> dev, QA and production environments. One tool covers AWS, and also Azure, Kubernetes and services like
> Cloudflare or Datadog. Reusable modules turn a new environment from days of work into minutes, policies can
> block risky changes automatically, and test environments can be destroyed every night to cut the cloud bill."

**Three numbers to prepare from your own projects** (makes the pitch real):
1. How long a new environment takes today (manual) → target with Terraform.
2. How many incidents/escalations last year came from manual or undocumented changes.
3. Monthly cost of non-prod environments running 24×7 → saving if they run only in working hours.

---

## Today's commands

| Command | Purpose |
| --- | --- |
| `terraform init` | Download providers/modules, set up backend, write lock file |
| `terraform fmt` | Format code to the standard style |
| `terraform validate` | Check syntax and consistency (no API calls) |
| `terraform plan` | Preview changes (no changes made) |
| `terraform apply` | Make the changes (asks for `yes`) |
| `terraform show` | Show current state in readable form |
| `terraform state list` | List resource addresses in state |
| `terraform destroy` | Delete everything in this state |
| `tflocal ...` / `awslocal ...` | Same commands, pointed at LocalStack |

---

## Sources (official)

- [What is Infrastructure as Code with Terraform?](https://developer.hashicorp.com/terraform/tutorials/aws-get-started/infrastructure-as-code)
- [Terraform use cases](https://developer.hashicorp.com/terraform/intro/use-cases)
- [Get Started – Docker: Build infrastructure](https://developer.hashicorp.com/terraform/tutorials/docker-get-started/docker-build)
- [Terraform Associate (004) learning path](https://developer.hashicorp.com/terraform/tutorials/certification-004/associate-study-004)
- [Terraform Associate (004) exam content list](https://developer.hashicorp.com/terraform/tutorials/certification-004/associate-review-004)

**Next:** Day 02 — Terraform fundamentals (official Section 2): providers and plugins, provider requirements,
version constraints, the dependency lock file, managing Terraform versions.
