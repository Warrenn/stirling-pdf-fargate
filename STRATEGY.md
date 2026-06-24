# STRATEGY — Stirling-PDF on AWS Fargate (cost-optimized, scale-to-zero)

## Goal
Run a functional, self-hosted [Stirling-PDF](https://github.com/Stirling-Tools/Stirling-PDF)
instance on AWS Fargate for **occasional** use (a few minutes at a time), with **cost as the top
priority**. No custom domain required. Deploy via CloudFormation.

## Requirements (confirmed with user)
- Region: **af-south-1** (Africa, Cape Town) — opt-in region; user has it enabled.
- Cost model: **scale-to-zero, on-demand start** — $0 compute when idle.
- Protocol: **HTTP** (no HTTPS) — acceptable for occasional personal use.
- Access control: **locked to the user's public IP** via security group.
- Performance: fast enough to finish any task in a few minutes.

## Key decisions & rationale
- **No Application Load Balancer.** An ALB costs ~$16–18/mo fixed regardless of use — the single
  biggest avoidable cost. Instead the task gets a public IP directly.
- **No NAT Gateway.** Task runs in a **public subnet** with `assignPublicIp=ENABLED`, so it pulls
  the image and reaches the internet via the Internet Gateway for free. NAT would add ~$32/mo.
- **On-demand `run-task`, no long-lived ECS service.** Nothing runs (and nothing bills) until the
  start script launches a task. Truly scale-to-zero with nothing to forget at a non-zero count.
- **On-demand Fargate, NOT Fargate Spot.** Fargate Spot is **not available in af-south-1**, and for
  a few minutes/month the Spot savings are fractions of a cent — not worth interruption risk.
- **2 vCPU / 4 GB default.** Per-second billing means more CPU finishes the job faster at
  near-identical cost; 4 GB covers OCR on large docs. Parameterized so it can be reduced.
- **Stateless / no EFS.** No persistent volume — avoids cost/complexity. Settings & accounts do not
  persist between runs (acceptable for occasional stateless PDF work).
- **Image:** `docker.stirlingpdf.com/stirlingtools/stirling-pdf:latest` (avoids Docker Hub rate
  limits), port 8080.
- **IP allowlist via deploy parameter.** `deploy.sh` auto-detects the caller's public IP and passes
  it as `AllowedCidr`. Re-running `deploy.sh` is how you update the allowed IP.

### Parallelism assessment
Single tightly-coupled deliverable (one CloudFormation template + a small set of helper scripts that
all reference the same stack outputs). Not decomposable into file-disjoint parallel units — execute
serially.

## Cost summary
- **Idle:** ~$0/mo (CloudWatch Logs retention only — cents).
- **Active:** ~$0.12/hr at 2 vCPU / 4 GB in af-south-1 ≈ **~2 cents per 10-minute session**.

## Implementation steps
1. `stirling-pdf.yaml` — CloudFormation: VPC + public subnet + IGW + route, security group
   (8080 from `AllowedCidr`), CloudWatch log group, ECS cluster, task execution role, Fargate task
   definition. Outputs: cluster name, task def, subnet, security group.
2. `deploy.sh` — auto-detect public IP, `aws cloudformation deploy` with `AllowedCidr=<ip>/32`.
3. `start.sh` — `run-task`, wait for RUNNING, resolve ENI public IP, print `http://<ip>:8080`.
4. `stop.sh` — stop any running tasks in the cluster.
5. `status.sh` — show running tasks and their URLs.
6. `README.md` — setup + usage + cost notes.

## Test / validation strategy
IaC + shell, no unit-test framework. Validate in place:
- `shellcheck` on every `.sh` script.
- `aws cloudformation validate-template` on the YAML (falls back to documenting if creds absent).
- Manual smoke test: `deploy.sh` → `start.sh` → open URL → run a PDF op → `stop.sh`.

## Progress
- [x] Step 1 — CloudFormation template — completed 2026-06-24
- [x] Step 2 — deploy.sh — completed 2026-06-24
- [x] Step 3 — start.sh — completed 2026-06-24
- [x] Step 4 — stop.sh — completed 2026-06-24
- [x] Step 5 — status.sh — completed 2026-06-24
- [x] Step 6 — README.md — completed 2026-06-24
- [x] Validation — shellcheck clean; YAML structural check passed; `aws ... validate-template`
      deferred (no AWS creds in this env — runs server-side on first deploy) — 2026-06-24
