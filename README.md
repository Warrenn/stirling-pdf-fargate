# Stirling-PDF on AWS Fargate (cost-optimized, scale-to-zero)

A self-hosted [Stirling-PDF](https://github.com/Stirling-Tools/Stirling-PDF) instance on AWS
Fargate, designed for **occasional use** with **cost as the priority**.

- **Idle cost: ~$0** — nothing runs unless you start it (no load balancer, no NAT gateway).
- **Running cost: ~2 cents per 10-minute session** (2 vCPU / 4 GB in af-south-1).
- Reachable over **HTTP** at `http://<task-ip>:8080`, **locked to your public IP**.
- Region: **af-south-1** (Cape Town).

## How it works
The CloudFormation stack creates a VPC with a public subnet, a security group (port 8080 from your
IP only), an ECS cluster, and a Fargate task definition — but **no running service**. You launch a
task on demand with `start.sh`; it gets a public IP printed to your terminal. When you're done,
`stop.sh` terminates it and you're back to $0 compute.

The task's IP **changes each launch** and **nothing persists** between runs (no saved settings or
accounts) — expected tradeoffs for the cost-optimized, stateless design.

## Prerequisites
- AWS CLI v2 configured with credentials (`aws configure`).
- The **af-south-1** region enabled on your account (opt-in region:
  AWS Console → Account → enable "Africa (Cape Town)").
- `bash`, `curl` (and `jq` is not required).

## Usage

```bash
# 1. Deploy the stack (auto-detects and allows your current public IP)
./deploy.sh

# 2. Start Stirling-PDF when you want to use it (~1 min to boot)
./start.sh
#    -> prints  http://<ip>:8080   open it in your browser

# 3. Check what's running / get the URL again
./status.sh

# 4. Stop it when finished (back to $0 compute)
./stop.sh
```

### If your public IP changes
Re-run `./deploy.sh` — it re-detects your IP and updates the security group.

### Tear everything down
```bash
aws cloudformation delete-stack --region af-south-1 --stack-name stirling-pdf
```

## Configuration
Override via environment variables or CloudFormation parameters:

| What | How |
|------|-----|
| Region | `export AWS_REGION=...` before running scripts (default `af-south-1`) |
| Stack name | `export STACK_NAME=...` (default `stirling-pdf`) |
| CPU / memory | edit `TaskCpu` / `TaskMemory` defaults in `stirling-pdf.yaml`, or pass `--parameter-overrides` |
| Force a specific allowed IP | `MYIP=1.2.3.4 ./deploy.sh` |
| Image variant | `ContainerImage` parameter (e.g. `...stirling-pdf:latest-ultra-lite` for a lighter, lower-memory image) |

### Sizing notes
- Fargate bills **per second**, so more CPU finishes work faster at near-identical cost — the
  default `2048` CPU / `4096` MiB is a good "fast for any task" balance.
- To trim memory for lighter use, the **ultra-lite** image runs comfortably at `1024` CPU /
  `2048` MiB. Stirling-PDF needs **≥ 2048 MiB** for the standard image.
- Valid Fargate CPU/memory combinations are constrained — see AWS docs if you change them.

## Security
- Access is restricted to your IP via the security group. Traffic is **plain HTTP** (unencrypted) —
  fine for occasional personal use on your own connection; do not put sensitive documents through it
  over an untrusted network.
- `DISABLE_ADDITIONAL_FEATURES=true` keeps login/account features off (no credentials to manage),
  relying on the IP allowlist for access control.

## Files
| File | Purpose |
|------|---------|
| `stirling-pdf.yaml` | CloudFormation template (all AWS resources) |
| `deploy.sh` | Create/update the stack; sets your IP as the allowed CIDR |
| `start.sh` | Launch a task on demand, print its URL |
| `stop.sh` | Stop all running tasks |
| `status.sh` | Show running tasks and URLs |
