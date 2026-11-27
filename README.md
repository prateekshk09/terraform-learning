# Terraform Home Lab on Windows (WSL2 + Docker + LocalStack)

A complete, free, local lab for learning Terraform and AWS **without a real AWS account**.
Everything runs on one Windows PC: Ubuntu runs inside WSL2, Docker runs inside Ubuntu, and
LocalStack runs in Docker as a local copy of AWS. Anyone can rebuild it by following this guide from top to bottom.

> Tested on: Windows 11, WSL 3.0.5, Ubuntu 24.04 LTS, Terraform 1.12.2, AWS CLI 2.42.4,
> LocalStack CLI 2026.8.2 (Hobby/free licence). Built on 27 Nov 2026.

---

## Contents

1. [How the pieces connect](#1-how-the-pieces-connect)
2. [Before you start](#2-before-you-start)
3. [Step 1 – Install WSL2 (PowerShell)](#step-1--install-wsl2-powershell)
4. [Step 2 – Install Ubuntu 24.04 (PowerShell)](#step-2--install-ubuntu-2404-powershell)
5. [Step 3 – Limit WSL memory (PowerShell)](#step-3--limit-wsl-memory-powershell)
6. [Step 4 – Install VS Code and connect it to Ubuntu](#step-4--install-vs-code-and-connect-it-to-ubuntu)
7. [Step 5 – Install Docker Engine (Ubuntu)](#step-5--install-docker-engine-ubuntu)
8. [Step 6 – Install Terraform with tfenv (Ubuntu)](#step-6--install-terraform-with-tfenv-ubuntu)
9. [Step 7 – Install AWS CLI v2 (Ubuntu)](#step-7--install-aws-cli-v2-ubuntu)
10. [Step 8 – Install LocalStack, tflocal, awslocal (Browser + Ubuntu)](#step-8--install-localstack-tflocal-awslocal-browser--ubuntu)
11. [Step 9 – First lab: create and destroy an S3 bucket](#step-9--first-lab-create-and-destroy-an-s3-bucket)
12. [Daily routine](#daily-routine)
13. [Troubleshooting](#troubleshooting)
14. [Command cheat sheet](#command-cheat-sheet)
15. [Recommended .gitignore](#recommended-gitignore)

**How to read this guide:** every command block is labelled with where to run it.

| Label | Where | How to open it |
| --- | --- | --- |
| 🪟 **PowerShell (Admin)** | Windows | Start → type "PowerShell" → right-click → *Run as administrator* |
| 🐧 **Ubuntu** | Linux inside WSL | Start → "Ubuntu", or Windows Terminal → Ubuntu-24.04 tab, or `wsl` in PowerShell |
| 🌐 **Browser** | Any browser | — |
| 🧩 **VS Code** | VS Code window | — |

---

## 1. How the pieces connect

```mermaid
flowchart LR
  subgraph WIN["Windows 11 (host)"]
    VSC["VS Code (UI)"]
    PS["PowerShell"]
  end
  subgraph WSL["WSL2 lightweight VM"]
    subgraph UB["Ubuntu 24.04"]
      VSS["VS Code Server<br/>+ Terraform extension"]
      TF["Terraform 1.12.2<br/>(via tfenv)"]
      TFL["tflocal / awslocal"]
      AWS["AWS CLI v2"]
      subgraph DK["Docker Engine"]
        LS["LocalStack container<br/>localhost:4566<br/>(fake AWS: S3, IAM, VPC...)"]
      end
    end
  end
  VSC <-- "WSL extension" --> VSS
  PS -- "wsl / wsl --shutdown" --> WSL
  TFL --> TF
  TF -- "AWS API calls" --> LS
  AWS -- "AWS API calls" --> LS
  LS -. "licence check" .-> CLOUD["app.localstack.cloud"]
```

**In plain words**

| Piece | What it is | Why we need it |
| --- | --- | --- |
| **WSL2** | Windows Subsystem for Linux: a small Linux VM managed by Windows | Terraform, Docker and DevOps tools are Linux-first. WSL gives real Linux without dual-boot |
| **Ubuntu 24.04** | The Linux distribution running inside WSL2 | Our main working OS. LTS = supported until 2029 |
| **VS Code + WSL extension** | VS Code runs on Windows, but a "VS Code Server" runs inside Ubuntu | You edit files that live in Linux, and the terminal inside VS Code is Ubuntu |
| **HashiCorp Terraform extension** | Syntax colours, autocomplete, formatting for `.tf` files | Must be installed **inside WSL**, because the files and Terraform live there |
| **Docker Engine** | Runs containers | LocalStack is a container. We install Docker *inside* Ubuntu (not Docker Desktop): lighter, free, works on older Windows builds |
| **tfenv** | Terraform version manager | Switch between versions with one command (exam uses 1.12, projects may use newer) |
| **Terraform** | The Infrastructure-as-Code tool | What we are learning |
| **AWS CLI v2** | Command-line client for AWS | Check what Terraform created |
| **LocalStack** | A container that pretends to be AWS on `localhost:4566` | Practise AWS + Terraform for free, no bill, no real account |
| **tflocal / awslocal** | Small wrappers around `terraform` / `aws` | Automatically point Terraform and the AWS CLI at LocalStack instead of real AWS |

---

## 2. Before you start

- Windows 10 22H2 or Windows 11, 16 GB RAM recommended, ~20 GB free SSD space.
- **Virtualization must be ON**: Task Manager → Performance → CPU → "Virtualization: Enabled".
  If disabled, turn on Intel VT-x / AMD-V (SVM) in BIOS.
- Internet connection (Docker images and tools are downloaded).
- Keep Windows updated (Settings → Windows Update). Very old builds (e.g. 21H2 / 22000) can block Docker Desktop and newer WSL features.

---

## Step 1 – Install WSL2 (PowerShell)

**Why:** WSL2 is the Linux layer everything else runs on. Older Windows builds ship an *old built-in WSL*
that cannot install new Ubuntu versions and does not support `wsl --version`. We need the new WSL (2.x or newer).

🪟 **PowerShell (Admin)** – turn on the Windows features:

```powershell
dism.exe /online /enable-feature /featurename:Microsoft-Windows-Subsystem-Linux /all /norestart
dism.exe /online /enable-feature /featurename:VirtualMachinePlatform /all /norestart
Restart-Computer
```

🪟 **PowerShell (Admin)** – after the restart, check the WSL version:

```powershell
wsl --version
```

- ✅ Shows `WSL version: 2.x` or higher → go to Step 2.
- ❌ Prints a long help text or an error → you have the old WSL. Install the new one:
  1. *(If present)* Control Panel → Programs → uninstall **"Windows Subsystem for Linux Update"** (an old 5.10 kernel package) and **"Windows Subsystem for Linux WSLg Preview"**.
  2. Install the new WSL, any one of:
     - Microsoft Store → search **"Windows Subsystem for Linux"** → Get
     - `winget install --id Microsoft.WSL -e --source winget`
     - Download `wsl.<version>.x64.msi` from <https://github.com/microsoft/WSL/releases> (Assets of the *Latest* release) and double-click it
  3. Restart the PC and run `wsl --version` again.

---

## Step 2 – Install Ubuntu 24.04 (PowerShell)

**Why:** Ubuntu 24.04 LTS is the most widely tested distro for Docker, HashiCorp and LocalStack tooling.

🪟 **PowerShell (Admin)**

```powershell
wsl --set-default-version 2        # every new distro uses WSL2
wsl --list --online                # shows the distros you can install
wsl --install -d Ubuntu-24.04      # the name is CASE-SENSITIVE (capital U)
```

When Ubuntu opens for the first time it asks for a **username** and **password**.
Pick a short username. The password is used for `sudo`; nothing is shown on screen while typing (normal).

🪟 **PowerShell** – verify:

```powershell
wsl -l -v
```

Expected:

```
  NAME            STATE           VERSION
* Ubuntu-24.04    Running         2
```

🐧 **Ubuntu** – update the system:

```bash
sudo apt update && sudo apt upgrade -y
lsb_release -a          # should say Ubuntu 24.04
```

---

## Step 3 – Limit WSL memory (PowerShell)

**Why:** by default WSL2 can take up to half (or more) of your RAM. Capping it keeps Windows responsive.
The file `C:\Users\<you>\.wslconfig` controls this.

🪟 **PowerShell**

```powershell
@"
[wsl2]
memory=8GB
processors=4
"@ | Out-File -Encoding ascii "$env:USERPROFILE\.wslconfig"

wsl --shutdown        # restart WSL so the new limit applies
```

Open Ubuntu again afterwards. (16 GB PC → 8 GB for WSL is a good balance.)

---

## Step 4 – Install VS Code and connect it to Ubuntu

**Why:** VS Code is the editor. With the **WSL extension**, the window runs on Windows but the files, terminal
and extensions run inside Ubuntu, so everything behaves like a real Linux workstation.

🪟 **PowerShell**

```powershell
winget install --id Microsoft.VisualStudioCode
```

> If `winget` asks to accept the Store agreement, type `Y`.
> If it says *"No package found"*, check the spelling/case: `Microsoft.VisualStudioCode`.
> Or download from <https://code.visualstudio.com> (tick **"Add to PATH"** during install).

🧩 **VS Code** – install the WSL extension:

1. Open VS Code → press **Ctrl+Shift+X** (Extensions).
2. Search **"WSL"** (publisher: Microsoft) → **Install**.

🐧 **Ubuntu** – create the work folder and open it in VS Code:

```bash
mkdir -p ~/terraform-learning/{notes,labs}   # creates the folder and two sub-folders
cd ~/terraform-learning
code .                                       # opens VS Code connected to Ubuntu
```

The first time, it prints *"Installing VS Code Server for Linux"* and downloads for 1–2 minutes.
After that, the bottom-left corner of VS Code shows **`WSL: Ubuntu-24.04`**.

> If you get `code: command not found`, close the Ubuntu tab and open a new one (PATH is refreshed),
> or in VS Code press **F1 → "WSL: Connect to WSL"** and use *File → Open Folder* → `/home/<user>/terraform-learning`.

🧩 **VS Code** – trust the folder (leave Restricted Mode):

1. Click **Manage** in the blue bar at the top (or **Restricted Mode** at the bottom-left).
2. Click **Trust** → **Yes, I trust the authors**.

**Why:** in Restricted Mode VS Code disables extensions for safety. This is your own folder, so trusting it is safe.

🧩 **VS Code** – install the Terraform extension **inside WSL**:

1. Extensions → search **"HashiCorp Terraform"** (blue tick, publisher HashiCorp).
2. Click **"Install in WSL: Ubuntu-24.04"**.
3. Check: the section **"WSL: Ubuntu-24.04 – Installed"** now lists HashiCorp Terraform.

**Why inside WSL:** extensions that read your code (language servers) must run where the code lives.
An extension installed only on the Windows side shows *"disabled in this workspace"*.

> **Golden rule:** keep all project files inside Ubuntu (`~/...`), never on `C:\` or `/mnt/c/...`.
> Cross-filesystem access is much slower for Terraform, Docker and Git.

---

## Step 5 – Install Docker Engine (Ubuntu)

**Why:** LocalStack (and later kind/Kubernetes, Vault) run as containers. We install the official
Docker Engine **inside Ubuntu** instead of Docker Desktop: it is free for all use, lighter, and does not
depend on the Windows version.

🐧 **Ubuntu** – add Docker's official repository and install (copy the whole block):

```bash
# 1. Tools needed to add a new apt repository
sudo apt-get update
sudo apt-get install -y ca-certificates curl

# 2. Docker's GPG key (proves packages really come from Docker)
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc

# 3. Add the Docker repository for this Ubuntu version
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

# 4. Install Docker Engine, CLI and the compose/buildx plugins
sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# 5. Allow your user to run docker without sudo
sudo usermod -aG docker $USER
```

**Why step 5 + restart:** group membership is only read at login. Until WSL restarts you get
`permission denied ... /var/run/docker.sock`.

🪟 **PowerShell**

```powershell
wsl --shutdown
```

🐧 **Ubuntu** (open a new Ubuntu tab)

```bash
groups                  # the list must contain: docker
docker run hello-world  # must print "Hello from Docker!"
```

> Do **not** work as root (`sudo -i`). Files created as root cause permission problems later.
> If you are in a root shell (`root@...#`), type `exit`.

Ubuntu 24.04 on WSL uses systemd, so Docker starts automatically. If you ever see
*"Cannot connect to the Docker daemon"*, run `sudo systemctl start docker`.

---

## Step 6 – Install Terraform with tfenv (Ubuntu)

**Why tfenv:** real projects pin a Terraform version. tfenv installs several versions side by side and
switches between them with one command. The Terraform Associate (004) exam tests **1.12**, so that is our default.

🐧 **Ubuntu**

```bash
sudo apt-get install -y git unzip

# Install tfenv into your home folder and add it to PATH
git clone --depth=1 https://github.com/tfutils/tfenv.git ~/.tfenv
echo 'export PATH="$HOME/.tfenv/bin:$PATH"' >> ~/.bashrc
source ~/.bashrc

# Install and select Terraform
tfenv install 1.12.2
tfenv use 1.12.2
terraform version
```

Expected: `Terraform v1.12.2 on linux_amd64`.
The message *"Your version of Terraform is out of date"* is only a notice; ignore it while studying for the exam.

Useful tfenv commands:

```bash
tfenv list            # installed versions (* = active)
tfenv install latest  # newest version (e.g. 1.17.x)
tfenv use 1.17.2      # switch
tfenv use 1.12.2      # switch back to the exam version
```

---

## Step 7 – Install AWS CLI v2 (Ubuntu)

**Why:** to inspect what Terraform created (`aws s3 ls`, `aws ec2 describe-...`).
We create a **`localstack` profile** with dummy keys, because LocalStack accepts any keys.

🐧 **Ubuntu**

```bash
cd /tmp
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o awscliv2.zip
unzip -q awscliv2.zip
sudo ./aws/install
cd ~
aws --version
```

Expected: `aws-cli/2.x ... exe/x86_64.ubuntu.24`.

🐧 **Ubuntu** – dummy profile for LocalStack:

```bash
aws configure --profile localstack
```

| Prompt | Answer |
| --- | --- |
| AWS Access Key ID | `test` |
| AWS Secret Access Key | `test` |
| Default region name | `ap-south-1` |
| Default output format | `json` |

Credentials are stored in `~/.aws/credentials` and `~/.aws/config`. Never commit these files.

---

## Step 8 – Install LocalStack, tflocal, awslocal (Browser + Ubuntu)

**Why:** LocalStack emulates AWS services (S3, IAM, VPC, Lambda, DynamoDB, SQS, SNS, Secrets Manager, ...)
on `http://localhost:4566`. Since March 2026 LocalStack needs a **free auth token** (Hobby plan, non-commercial).

🌐 **Browser** – get the token:

1. Go to <https://app.localstack.cloud> and sign up (choose the free **Hobby** plan).
2. **Getting Started** (or Settings → Auth Tokens) → **COPY TOKEN** next to *Personal Auth Token*.
3. Treat the token like a password: never paste it in screenshots, Git or chat.

🐧 **Ubuntu** – install the tools with pipx (isolated Python apps):

```bash
sudo apt-get install -y pipx
pipx ensurepath
source ~/.bashrc

pipx install localstack        # starts/stops the LocalStack container
pipx install terraform-local   # provides "tflocal"  = terraform pointed at LocalStack
pipx install awscli-local      # provides "awslocal" = aws CLI pointed at LocalStack
```

🐧 **Ubuntu** – activate and start:

```bash
localstack auth set-token <YOUR_TOKEN>   # stored once in your LocalStack profile
localstack start -d                      # -d = run in background (detached)
```

The first start pulls the `localstack/localstack-pro` image (~1 GB, a few minutes). Expected log lines:
*"Successfully requested and activated new license ... freemium"*, *"download complete"*, *"starting container"*.

🐧 **Ubuntu** – check (wait 30–60 seconds after start):

```bash
localstack status services   # list of services with ✓ available
docker ps                    # container "localstack-main" is Up
```

> **About the warnings:** the `localstack` and `awslocal` commands print *"deprecated, use 'lstk'"*.
> They still work and are fine for learning. LocalStack's new CLI is `lstk`
> (<https://docs.localstack.cloud/aws/developer-tools/running-localstack/lstk/>); you can migrate later.

> **Free plan limits:** core services (S3, IAM, VPC, Lambda, DynamoDB, SQS, SNS, Secrets Manager, ...) are available.
> Some services (e.g. RDS, ECS, EKS, ElastiCache) may need a paid plan or a real AWS account.
> EC2 instances are emulated: they "exist" but do not boot a real server.

### How the LocalStack account is used (and what it is not)

```mermaid
sequenceDiagram
  participant You as tflocal / awslocal (Ubuntu)
  participant LS as LocalStack container (localhost:4566)
  participant Cloud as app.localstack.cloud
  LS->>Cloud: On start: check auth token, activate licence (Hobby / freemium)
  Cloud-->>LS: Licence OK, list of allowed services
  You->>LS: AWS API call (e.g. CreateBucket) with dummy keys test/test
  LS-->>You: Fake AWS response, resource stored inside the container
```

- The **account and token only unlock the software**. Nothing is created in any cloud, and no AWS account is involved.
- `tflocal` rewrites every AWS endpoint in Terraform to `http://localhost:4566` and uses dummy keys.
  `awslocal` does the same for the AWS CLI. That is why plain `terraform` / `aws` must **not** be used against LocalStack.
- Resources live only in the container's memory. `localstack stop` wipes them (persistence is a paid feature).
- The licence is checked at start-up, so LocalStack needs internet when it starts.

### LocalStack plans (as listed on localstack.cloud/pricing, Oct–Nov 2026; check before buying)

| Plan | Price | AWS services | Notes |
| --- | --- | --- | --- |
| **Hobby** (what this lab uses) | Free | 30+ | 1 personal sandbox, CI under fair use, **non-commercial use only**, telemetry on |
| Base | $39 / licence / month (annual), $45 monthly | 55+ | Commercial use, basic IAM policy enforcement |
| Ultimate | $89 / licence / month (annual) | 110+ | Broad coverage, advanced features |
| Enterprise | Custom | All | Large teams |

**Do you need a paid plan for this learning path?** No.
- Hobby covers the core of the Terraform Associate exam and most labs (S3, IAM, VPC, state, modules, loops, import, secrets).
- For the few labs Hobby cannot do (ALB, RDS, EKS, real EC2, OIDC pipelines) a real **AWS Free plan account** (up to $200 credits for new customers) is better value than $39/month.
- Hobby is for personal, non-commercial learning. For office or client work, the company needs a paid plan.

### Free alternative: AWS Emulator (official, by AWS)

AWS released **AWS Emulator** on 11 Nov 2026: a free, local emulator of the AWS APIs that needs no AWS account and no token.
It listens on `https://127.0.0.1:9297`, writes its own credentials to `~/.aws/emulator/9297/`, and runs on Linux (DEB/RPM) or Docker.
AWS says it is not for production or IAM/security testing, and its code was written by AI agents.
It is worth trying as a second backend; this lab has not been tested with it yet.
Docs: <https://aws.amazon.com/blogs/aws/test-your-applications-against-aws-locally-with-aws-emulator/>

---

## Step 9 – First lab: create and destroy an S3 bucket

**Why:** proves the full chain works: Terraform → tflocal → LocalStack → AWS CLI.

🐧 **Ubuntu**

```bash
mkdir -p ~/terraform-learning/labs/01-first-bucket
cd ~/terraform-learning/labs/01-first-bucket

cat > main.tf <<'EOF'
provider "aws" {
  region = "ap-south-1"
}

resource "aws_s3_bucket" "first" {
  bucket = "prateek-first-bucket"
}

output "bucket_name" {
  value = aws_s3_bucket.first.bucket
}
EOF

tflocal init                  # downloads the AWS provider, writes .terraform.lock.hcl
tflocal plan                  # expect: Plan: 1 to add, 0 to change, 0 to destroy
tflocal apply -auto-approve   # expect: Apply complete! Resources: 1 added
awslocal s3 ls                # expect: prateek-first-bucket
tflocal destroy -auto-approve # expect: Destroy complete! Resources: 1 destroyed
```

| Command | What it does |
| --- | --- |
| `init` | Prepares the folder: downloads providers/modules, sets up the backend |
| `plan` | Shows what will change (`+` create, `~` update, `-` destroy, `-/+` replace) |
| `apply` | Makes the changes and prints outputs |
| `destroy` | Deletes everything this folder created |

> **Rule:** `tflocal` / `awslocal` → LocalStack. Plain `terraform` / `aws` → **real AWS** (only when you have a real account).

---

## Daily routine

🐧 **Start**

```bash
cd ~/terraform-learning
localstack start -d
localstack status services     # wait until services show "available"
code .                         # VS Code connected to WSL
```

🐧 **Stop**

```bash
tflocal destroy -auto-approve  # inside each lab folder you used
localstack stop
```

🪟 **Free all WSL memory (optional)**

```powershell
wsl --shutdown
```

By default LocalStack does not keep data after `stop`, so every session starts clean.

**Ways to open Ubuntu**

- Start menu → **Ubuntu 24.04**
- Windows Terminal → ˅ → **Ubuntu-24.04** (tip: Settings → set Ubuntu as *Default profile*)
- PowerShell → `wsl`
- VS Code terminal (**Ctrl+`**) when connected to WSL

---

## Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| `Invalid distribution name: 'ubuntu-24.04'` | Name is case-sensitive, or old WSL with an old distro list | Use `Ubuntu-24.04`; if not in `wsl --list --online`, install the new WSL (Step 1) |
| `wsl --version` prints help text | Old built-in WSL | Install new WSL from Store / winget / GitHub `.msi` (Step 1) |
| Old Ubuntu list (16.04/18.04/20.04 only) | Old built-in WSL | Same as above |
| `wsl -l -v` → *"no installed distributions"* | Nothing installed yet | `wsl --install -d Ubuntu-24.04` |
| winget → *"No package found matching input criteria"* | Wrong ID / case with `-e` | `winget install --id Microsoft.VisualStudioCode` |
| `code: command not found` | VS Code not installed or terminal opened before install | Install VS Code, open a new Ubuntu tab |
| Terraform extension *"disabled ... workspace is not trusted"* | Restricted Mode | **Manage → Trust** |
| Terraform extension *"install the extension in WSL"* | Installed only on Windows side | Click **Install in WSL: Ubuntu-24.04** |
| `cd: too many arguments` | Two commands pasted on one line | Run one command per line, or join with `&&` |
| `permission denied ... /var/run/docker.sock` | User added to `docker` group but session not restarted | `wsl --shutdown`, reopen Ubuntu, check `groups` (quick fix: `newgrp docker`) |
| Prompt shows `root@...#` | You ran `sudo -i` | `exit` – always work as your normal user |
| `Cannot connect to the Docker daemon` | Docker service not running | `sudo systemctl start docker` |
| `localstack: command not found` | Not installed / PATH not refreshed | `pipx install localstack`, then `source ~/.bashrc` |
| `could not connect to LocalStack health endpoint` right after start | Container still booting | Wait 30–60 s, run `localstack status services` again |
| Health check still fails after waiting | Router/ISP DNS blocks `localhost.localstack.cloud` (resolves to 127.0.0.1) | `echo "127.0.0.1 localhost.localstack.cloud" \| sudo tee -a /etc/hosts` |
| LocalStack container exits | Licence/token or resource problem | `docker logs localstack-main --tail 30` |

Health checks:

```bash
docker ps                                          # localstack-main Up?
curl -s http://localhost:4566/_localstack/health   # JSON with service status
getent hosts localhost.localstack.cloud            # should print 127.0.0.1
aws configure list --profile localstack
tfenv list
```

---

## Command cheat sheet

**🪟 PowerShell (Windows side)**

| Command | Purpose |
| --- | --- |
| `wsl --version` | WSL version (must be 2.x+) |
| `wsl --list --online` | Distros available to install |
| `wsl --install -d Ubuntu-24.04` | Install Ubuntu 24.04 |
| `wsl --set-default-version 2` | Use WSL2 for new distros |
| `wsl -l -v` | Installed distros and their WSL version |
| `wsl` | Open the default distro in this terminal |
| `wsl --shutdown` | Stop WSL completely (applies `.wslconfig`, group changes; frees RAM) |
| `wsl --unregister <Name>` | Delete a distro **and all its data** |
| `winget install --id <Id>` | Install Windows apps from the command line |

**🐧 Ubuntu (Linux side)**

| Command | Purpose |
| --- | --- |
| `sudo apt update && sudo apt upgrade -y` | Update packages |
| `mkdir -p dir && cd dir` | Create a folder (no error if it exists) and enter it |
| `code .` | Open the current folder in VS Code |
| `groups` | Show your groups (should include `docker`) |
| `docker run hello-world` / `docker ps` / `docker logs <name>` | Test Docker / list containers / container logs |
| `tfenv list` / `tfenv use <ver>` | Terraform versions |
| `localstack start -d` / `status services` / `stop` | Control LocalStack |
| `tflocal init / plan / apply / destroy` | Terraform against LocalStack |
| `awslocal s3 ls` | AWS CLI against LocalStack |

---

## Recommended .gitignore

Put this in the root of your learning repo **before** the first commit:

```gitignore
# Terraform working files
.terraform/
*.tfstate
*.tfstate.*
*.tfplan
crash.log
crash.*.log

# Variable files often hold secrets
*.tfvars
*.tfvars.json
!example.tfvars

# Override files
override.tf
override.tf.json
*_override.tf
*_override.tf.json

# Local tooling
.terraformrc
terraform.rc
.env
```

Commit `.terraform.lock.hcl` (it pins provider versions for everyone).
Never commit `~/.aws/`, LocalStack tokens or any `.tfvars` with real secrets.

---

## Next steps

- [ ] Push this repo to GitHub (`terraform-learning`) with the `.gitignore` above
- [ ] Optional tools: `tflint`, `checkov`, `kind` + `kubectl` (Kubernetes), Vault dev container
- [ ] Later: a separate AWS **Free plan** account with MFA and budget alerts, for labs LocalStack's free plan cannot cover (ALB, RDS, EKS, OIDC pipelines)
- [ ] Optional: try AWS Emulator as a second local backend
