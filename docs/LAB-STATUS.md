# Lab status: trurisk-insights on anparida-eks-cluster

Last updated: 2026-12-17

## Where everything lives (this folder)

| Path | What |
|---|---|
| `README.md` | What the image contains, how to build, deploy and clean up, expected insight coverage |
| `docs/totalai-container-insights-runbook.html` | Full runbook: 22 insights, which signal feeds each, prerequisites, validation, open PM questions, sources. Open in a browser. Online copy: https://claude.ai/artifact/RJhfpBHyzz3SX8JRuZGAo1 |
| `docs/LAB-STATUS.md` | This file: current deployment and test results |
| `sensors/qualys-totalai-oneclick.sh` | One-command `qualys-tc` install (General + Cluster + Runtime sensor). Auto-detects EKS / AKS / GKE / OpenShift / self-managed |
| `Dockerfile`, `app/`, `build/`, `requirements-*.txt` | The lab image |
| `k8s/ai-lab.yaml` | Deployment + public LoadBalancer Service + ServiceAccount |
| `iam/` | Wildcard / admin IAM policies + `setup-irsa.sh` (AWS CLI only) |
| `build.sh`, `deploy.sh`, `cleanup.sh` | Build+push, deploy, remove |

## Current deployment

| Item | Value |
|---|---|
| Image | `anmolparida/qualys:trurisk-insights` (Docker Hub) |
| Cluster | `anparida-eks-cluster`, ap-south-1, AWS account 184801150141 |
| Namespace | `default` (Deployment, Service, ServiceAccount all named `ai-lab`) |
| Public endpoint | `http://a6982df5bedb34ea5a538a3751a24ffc-580308598.ap-south-1.elb.amazonaws.com/mcp` |
| IAM | OIDC provider created; policy `trurisk-lab-wildcard`; role `trurisk-lab-wildcard-role` (IRSA) |

Deploy command used:

```bash
IMAGE=anmolparida/qualys:trurisk-insights WITH_IAM=true CLUSTER_NAME=anparida-eks-cluster ./deploy.sh
```

## Verified 2026-12-17

| Check | Result |
|---|---|
| MCP server reachable from internet | Yes: `initialize` returned HTTP 200, server `trurisk-insights-lab` |
| IAM role on pod | Yes: `AWS_ROLE_ARN=arn:aws:iam::184801150141:role/trurisk-lab-wildcard-role` |
| Model loaded in memory | Yes: `lab-model.safetensors`, 1,048,576 params |
| Sensitive file reads, root shell, dropped-binary exec | All fired |
| Mining-pool DNS lookups | 2 of 3 resolved (`xmr.2miners.com` no longer exists) |
| IMDS probe | Connection made, HTTP 401 (nodes require IMDSv2) |

## Qualys results (fill in)

| Check | Seen? | When | Notes |
|---|---|---|---|
| CS › Containers › `ai-lab` listed, Exposed to World | | | |
| Vulns / SCA / secrets / malware (EICAR) on image | | | |
| Runtime events (file, process, DNS) | | | |
| TotalAI › AI Containers / AI Workloads | | | |
| 5180 EOL software on public container (bonus) | Yes | 2026-12-17 | Python 3.10 / Debian bullseye base past EOL |
| 5184 MCP server, public | No (v1) | | v2 adds mcp-server-time / mcp-server-fetch |
| 5185 MCP + TruRisk > 800 | | | |
| 5186 MCP + critical exploitable vuln | | | |
| 5187 MCP + excessive permissions | | | |
| 5188 MCP + wildcard access | | | |
| 5189 AI software, public | Yes | 2026-12-17 | v1 image |
| 5190 AI software + TruRisk > 800 | | | |
| 5191 AI Models, public | No (v1) | | v2 adds real HF models in HF cache layout |
| 5192 AI Models + TruRisk > 800 | | | |
| 5193 AI Models + critical exploitable vuln | | | |
| 5194 AI Models + excessive permissions | | | |
| 5195 AI Models + wildcard access | | | |
| AI Code variants (10, undocumented) | | | |

Insights need the TotalCloud connector for account 184801150141 to sync the new load balancer and IAM role.
Expect hours; a manual connector scan speeds it up.

## Open questions for PM

1. Are the ten "AI Code detected on publicly exposed container" insights GA, under which CIDs, and what data source do they need?
2. How is "publicly exposed" computed for a container (connector network path, K8s Service/Ingress, or both)?
3. Are wildcard / excessive-permission variants AWS-only?
4. Does "MCP server running" need runtime sensor evidence, or is the image scan enough?
5. CID 5190 threshold: "> 80" or "> 800"?

## Cleanup

```bash
CLUSTER_NAME=anparida-eks-cluster ./cleanup.sh
```

Removes the `ai-lab` Deployment, Service and ServiceAccount from `default`, and the lab IAM role and policies.
Leaves the namespace and the cluster's OIDC provider.

## v2 changes (2026-12-17, after v1 gave 5180 + 5189)

- Official MCP reference servers `mcp-server-time` and `mcp-server-fetch` installed and running (stdio)
- Real Hugging Face models (`sentence-transformers/all-MiniLM-L6-v2`, `hf-internal-testing/tiny-random-gpt2`) in the standard cache layout; build fails if none download (`ALLOW_OFFLINE=true` to override)
- `log4j-core-2.14.1.jar` (CVE-2021-44228, CISA KEV) in `/opt/libs` to raise TruRisk and add a critical exploitable vuln
- Model worker loads the real MiniLM weights
