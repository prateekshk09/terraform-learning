# Day 1 — Infrastructure as Code (Exam objective 1, 2d intro)

## Key concepts
- **IaC**: manage infrastructure with configuration files instead of console clicks. Files can be versioned (Git), reviewed, reused and shared → consistent, repeatable infra.
- **Terraform**: HashiCorp's IaC tool. Declarative, human-readable HCL. Manages the full lifecycle (create, update, destroy).
- **Declarative**: describe the end state, not the steps. Terraform works out dependencies and order.
- **Providers**: plugins that call each platform's API (AWS, Azure, GCP, Kubernetes, GitHub, Docker...). 1,000+ in the Terraform Registry.
- **Resources**: single units of infra (bucket, VM, container). **Modules**: reusable groups of resources.
- **State** (`terraform.tfstate`): Terraform's record of real infrastructure, the source of truth. Every plan compares config vs state/real infra.
- **Workflow**: write → `init` → `plan` → `apply` (→ `destroy`).
- **Team work**: remote backend (S3) or HCP Terraform for shared state, locking, VCS-driven runs.

## CloudFormation → Terraform
| CloudFormation | Terraform |
|---|---|
| Template | .tf files |
| Stack | Root module + its state |
| Change set | terraform plan |
| Nested stack | Module |
| Drift detection | plan -refresh-only |
| AWS only | Any provider (multi-cloud, SaaS, on-prem) |

## Use cases (official)
Multi-cloud, multi-tier apps, self-service clusters, policy as code (Sentinel), PaaS setup, software-defined networking, Kubernetes, parallel/disposable environments, software demos.

## Lab done
- `labs/01-first-bucket`: S3 bucket on LocalStack with tflocal (init, plan, apply, destroy).
- `labs/02-docker-nginx`: official Docker tutorial. nginx container on localhost:8000.
  Changing the external port 8000 → 8080 showed `-/+ must be replaced` / `# forces replacement`.
- Commands: `init`, `fmt`, `validate`, `plan`, `apply`, `show`, `state list`, `destroy`.

## Exam check (answers)
1. IaC benefit over console: versioned, reviewable, reusable, repeatable infrastructure.
2. Declarative: you state the desired end state; Terraform decides steps and order.
3. Terraform talks to AWS/Azure/GitHub through providers (plugins calling their APIs).
4. State maps config to real resources; plans are built by comparing against it.
5. Port change forces replacement of the container, so plan shows `-/+`.
6. Multi-cloud: one language, one workflow, one state model across all providers; CloudFormation is AWS only.

## Customer pitch (2 minutes)
Today your infrastructure is built through the console and scripts, so environments drift apart and changes are not recorded.
With Terraform, all infrastructure lives in code: every change is reviewed in Git, the plan shows exactly what will change before it happens,
and the same code builds identical dev, QA and prod environments. One tool covers AWS plus Azure, Kubernetes and SaaS like Cloudflare.
Reusable modules cut new-environment time from days to minutes, and test environments can be destroyed at night to reduce the cloud bill.
