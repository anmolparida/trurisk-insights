# trurisk-insights: one container that lights up TotalAI's AI insights

A deliberately risky AI container. Run it **publicly exposed** on a cluster that already has the Qualys
General sensor, Cluster sensor and Container Runtime Sensor (`qualys-tc`), with a TotalCloud connector on
the cloud account. It should then match the AI insights CID 5184–5195 in TotalAI › Insights.

> **Lab only.** Use a throwaway AWS account and run `./cleanup.sh` after the demo. All secrets are fake and
> random, generated at build time. The EICAR file is the standard harmless AV test string. The runtime
> triggers are benign (reads, a DNS lookup, a 1-second metadata request, running a copy of `/bin/true`).

## Folder map

- `docs/totalai-container-insights-runbook.html`: full runbook (open in a browser)
- `docs/LAB-STATUS.md`: current deployment, test results, Qualys results to fill in, PM questions
- `sensors/qualys-totalai-oneclick.sh`: one-command Qualys sensor install (`qualys-tc`: General + Cluster + Runtime)
- `Dockerfile`, `app/`, `build/`, `requirements-*.txt`: the lab image
- `k8s/`, `iam/`, `build.sh`, `deploy.sh`, `cleanup.sh`: deploy and teardown

## What's in the image

| Ingredient | How | Feeds |
|---|---|---|
| MCP server process | `mcp` Python SDK, streamable HTTP on `:8000` (`app/server.py`) | MCP server running (5184–5188) |
| AI software packages | `/opt/ai-libs`: ray 2.6.3, langchain 0.0.171, transformers 4.36.0, aiohttp 3.9.1, pillow 9.0.0; plus `openai` | AI software packages (5189–5190) |
| Critical / exploitable vulns, high TruRisk | Old base `python:3.10.4-slim-bullseye` + the pinned packages above | TruRisk > 800, critical exploitable (5185–5186, 5190, 5192–5193) |
| AI model files | `/models`: tiny HF model (if the build can reach huggingface.co) + synthetic `lab-model.safetensors` (4 MB) and `lab-model-q4.gguf` (2 MB) | AI Models (5191–5195) |
| Model loaded at runtime | `app/model_worker.py` keeps the model in memory using `safetensors` | runtime evidence of AI in use |
| Fake secrets | `/app/config/.env`, `settings.yaml`, `id_rsa`, `/root/.aws/credentials` | "with secrets" variants |
| Malware test file | `/opt/samples/eicar.com` (EICAR) | "with malware" variants |
| Runtime behaviour | `app/runtime_triggers.py` every 10 min: sensitive file reads, shell spawn, dropped-binary exec, mining-pool DNS lookup, IMDS probe | "runtime alert" variants |
| Weak AI agent code | `app/agent/agent.py` (never executed): eval/`shell=True` on model output, prompt concatenation, key from file | AI code / failed-controls variants |

Kubernetes and IAM:

| Piece | File | Feeds |
|---|---|---|
| Public exposure | `k8s/ai-lab.yaml`: `Service type: LoadBalancer`, internet-facing | every "publicly exposed" insight |
| Excessive / wildcard permissions | `iam/setup-irsa.sh` binds the pod to `wildcard-policy.json` (`s3:*`, `secretsmanager:*`, `kms:*`, `dynamodb:*`, `ec2:*`) or `admin-policy.json` (`*:*`) | 5187–5188, 5194–5195 |

## Run it (EKS)

Everything deploys to the `default` namespace (override with `NAMESPACE=...`). Needs `kubectl` and the AWS CLI; no `eksctl`.

```bash
# 1. Build + push (amd64 by default; PLATFORM=linux/arm64 for Graviton)
IMAGE=<acct>.dkr.ecr.<region>.amazonaws.com/trurisk-lab:1 ./build.sh

# 2. Deploy publicly exposed, with the wildcard IAM role
IMAGE=<same> WITH_IAM=true CLUSTER_NAME=<eks-name> POLICY=wildcard ./deploy.sh

# 3. Remove everything
CLUSTER_NAME=<eks-name> ./cleanup.sh
```

Build switches: `--build-arg INCLUDE_MODEL|INCLUDE_SECRETS|INCLUDE_EICAR=false`,
`--build-arg BASE=<image>`, `--build-arg HF_MODEL=<repo>`. Runtime switches (env): `RUNTIME_TRIGGERS`,
`RUNTIME_TRIGGER_INTERVAL`, `MODEL_WORKER`.

## Check, in this order

1. **Container Security › Assets › Containers**: `ai-lab` (namespace `default`) is listed and counted under **Exposed to World**.
2. **Container › Vulnerabilities / SCA / Secrets / Malware**: the pins, fake secrets and EICAR show up.
3. **Container › Events › Runtime**: process, file and DNS events from the triggers.
4. **TotalAI › Inventory › AI Containers / AI Workloads**: the MCP server, AI packages and model are detected.
5. **TotalAI › Insights** and the container's **Insights** tab: filter CID 5184–5195.

Expect hours, not minutes: image scans, connector syncs and insight evaluation each run on their own schedule.

## Expected coverage

| Insight | Expected | Notes |
|---|---|---|
| 5184 MCP server, public | Yes | |
| 5185 MCP + TruRisk > 800 | Likely | Depends on Qualys scoring of the pinned CVEs |
| 5186 MCP + critical exploitable vuln | Likely | ray 2.6.3 / aiohttp 3.9.1 are exploited in the wild |
| 5187 / 5188 MCP + excessive / wildcard perms | Likely with `WITH_IAM=true` | Needs the TotalCloud connector to read IAM |
| 5189 / 5190 AI software, public | Yes | |
| 5191–5195 AI Models, public + modifiers | Likely | If the synthetic files aren't picked up, build where huggingface.co is reachable |
| 10 × "AI Code … publicly exposed container" | Unknown | Not in public docs. Code Scanning is preview; also scan this folder with QScanner `code` |

## Not verified

- **Docker build:** not run end to end yet. The pins resolve for Python 3.10 (amd64 and arm64), and the MCP server, model and secret generators were run.
- **Runtime triggers:** not executed while authoring.
- **Detection logic:** which runtime policies alert, whether EICAR is flagged by CS malware detection, and how Qualys
  decides "publicly exposed" all depend on tenant config. Confirm with PM.
