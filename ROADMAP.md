# Homelab Implementation Roadmap

This document tracks the remaining work planned for the two-cluster homelab setup:

- **Proxmox (`talos-cluster`):** Management and internal services cluster (Talos Linux, Envoy Gateway `*.home.vrtexe.com`, Proxmox CSI `proxmox-lvm`, Argo CD, Forgejo, OpenBao, External Secrets Operator, Crossplane, Cluster API).
- **OCI (`talos-oci`):** Public edge cluster (Talos Linux ARM64, Envoy Gateway `*.cloud.vrtexe.com`, Headscale, CloudNativePG, Keycloak, `external-dns` with deSEC, `frps`, Anubis, CrowdSec + Envoy Bouncer).

## Core Architectural Principles

- **Open-source stack:** Prefer community-governed tools (OpenTofu, Talos, Envoy Gateway, Headscale, `frp`, Anubis, CrowdSec, Keycloak, OpenBao, ESO, Forgejo, Argo CD, Crossplane, CAPI, CloudNativePG, deSEC).
- **No Cloudflare Tunnel:** Private admin access runs over Headscale (WireGuard); public apps run through forced-TLS `frp` protected by Anubis and CrowdSec.
- **Subdomain DNS delegation:** `vrtexe.com` stays on Cloudflare; `cloud.vrtexe.com` and `home.vrtexe.com` are delegated to deSEC with DNSSEC enabled.
- **One-way secrets flow:** OpenBao is the source of truth, and External Secrets Operator (ESO) syncs secrets into Kubernetes for Crossplane and applications.

---

## Phase 1 — Autoscaling & Resource Optimization

- [ ] **Pod right-sizing (VPA):** Deploy Vertical Pod Autoscaler using Kubernetes 1.36 native in-place pod resize (`InPlaceOrRecreate`) along with namespace `LimitRange` defaults (`10m` CPU / `32Mi` RAM) so idle services reserve minimal resources.
- [ ] **Runtime memory tuning:** Configure Keycloak JVM G1GC heap shrinking flags (`-XX:MinHeapFreeRatio=10 -XX:MaxHeapFreeRatio=20`) and Go `GOMEMLIMIT` settings where helpful so idle runtimes return RAM to the OS.
- [ ] **Scale-to-zero for idle workloads (KEDA):** Deploy KEDA and the KEDA HTTP Add-on (or Sablier) so occasional-use HTTP apps scale to `0` replicas when idle and wake automatically on first request.
- [ ] **Event-driven CI scaling:** Prepare KEDA scaling (`0 -> N`) for Forgejo Actions runners and batch workers.
- [ ] **OCI burst workers (CAPI + CAPOCI):** Configure Cluster Autoscaler with CAPOCI to burst `0 -> 1..2` ARM worker nodes into the unused 3 OCPU / 18 GB OCI Always Free quota on demand. Defer Proxmox node autoscaling (`CAPMOX`) until a second physical Proxmox host is added. **Blocked:** the Always Free allowance is now 2 OCPU / 12 GB in total and is fully used.

---

## Phase 2 — Git Hygiene, Cleanup & Argo CD Sync

- [x] **Secret hygiene and `.gitignore`:** Untrack `proxmox/.data/talos_config.yaml` and add nested repositories (`gitops/`, `charts/`, `flux/`) to the root `.gitignore`.
- [x] **Manifest consolidation:** Reconcile or remove older duplicate manifests under `proxmox/k8s/` and `oracle/k8s/` so `gitops/manifests/` is the single source of truth.
- [x] **Unused Flux:** Kept installed for possible later use, with all controllers scaled to zero.
- [x] **Commit and push:** Commit and push changes in both `homelab` and `gitops/` so Argo CD `root-app-of-apps` actively reconciles all Proxmox and OCI applications. All applications sync automatically from `main`.

---

## Phase 3 — Complete Secrets Migration & Single-Token Cold Bootstrap

- [x] **Migrate remaining Proxmox secrets to OpenBao + ESO:** Move `cert-manager/desec-secret`, `csi-proxmox` credentials, `crossplane-system/oci-creds`, `frp/frp-token`, `forgejo/forgejo-admin`, and the Tailscale subnet-router auth key into OpenBao KV v2 with `ExternalSecret` resources. The CSI credentials stay outside OpenBao, because its volume depends on them. The Tailscale key is no longer needed; the router keeps its own identity.
- [x] **Sync OCI cluster secrets from OpenBao:** Replace manually created secrets on `talos-oci` (`keycloak-admin`, `keycloak-db-creds`, `headscale-oidc`, `desec-credentials`, `frp-token`, `anubis-key`, CrowdSec bouncer key) with OpenBao-backed ESO sync. ESO on Proxmox pushes them with `PushSecret`, so nothing extra runs on OCI.
- [x] **Automate OpenBao OIDC setup on cold boot:** Add an idempotent Job that configures `auth/oidc` once Keycloak is reachable so clean-slate rebuilds require no manual `bao` commands. See `manifests/proxmox/openbao` in the GitOps repository.
- [x] **Single-token cold bootstrap (`SECRET_REPO` + SOPS + Age):** Create a private secret repository holding SOPS + Age encrypted Day-0 secrets (`openbao-unseal-key`, OpenBao seed KV bundle, Proxmox/OCI/deSEC credentials) and a single bootstrap script that initializes Proxmox, injects the unseal key, seeds OpenBao if empty, and hands off everything else to Argo CD, ESO, and Crossplane. The private repository `homelab-secrets` holds the encrypted secrets, the script and the runbook. A complete rebuild has not been tested.

---

## Phase 4 — Automated Backups & Disaster Recovery

Target bucket: OCI Object Storage `homelab-backups` (already provisioned via Crossplane).

- [x] **OpenBao Raft snapshots:** Enable the OpenBao Helm chart's built-in `snapshotAgent` CronJob to push scheduled Raft snapshots to `homelab-backups`.
- [x] **CloudNativePG backups:** Configure scheduled backups and WAL archiving for `pg-shared` (Keycloak database) to `homelab-backups`. Move to the Barman Cloud plugin before upgrading the operator to 1.32.
- [x] **Headscale and Forgejo backups:** Add scheduled CronJobs backing up Headscale SQLite and Forgejo data to `homelab-backups`.
- [ ] **PVC-level backups (optional):** Evaluate VolSync for `proxmox-lvm` volume snapshots into `homelab-backups`.
- [x] **Restore drill:** Run at least one end-to-end restore test (OpenBao Raft snapshot and CloudNativePG recovery) to verify backups are usable. Done on 2026-12-25 for OpenBao and the Keycloak database. Forgejo and Headscale were tested in containers with made-up data, and Vaultwarden from the bucket. Forgejo and Headscale are still to be tested from the bucket.
- [x] **Second copy outside OCI:** Copy the encrypted backups to Google Drive every day. Live since 2026-12-25. Still to do: decrypt one copy by hand.
- [ ] **Encrypt backups before upload:** Give every backup job the same `age` encryption as the Google Drive copy.
- [ ] **Loss of the OCI account:** Write and test the recovery of Keycloak, Headscale and the backups from the Google Drive copies.

---

## Phase 5 — Forgejo Mirrors, CI/CD & Dependency Automation

- [ ] **GitHub mirrors:** Configure Forgejo Pull Mirrors (GitHub to Forgejo) or Push Mirrors (Forgejo to GitHub) for `homelab` and `homelab-gitops`. Optionally point Argo CD `root-app-of-apps` at Forgejo with GitHub as the off-site mirror.
- [ ] **Forgejo Actions Runner:** Deploy `act_runner` on Proxmox scaled `0 -> N` by KEDA for local CI (`tofu validate`, Helm template validation, `trivy` scans, container builds).
- [ ] **Private OCI registry:** Enable Forgejo's built-in container and Helm registry (`git.home.vrtexe.com`).
- [ ] **Renovate:** Deploy a self-hosted Renovate CronJob to open automated update PRs for Helm charts and container images.

---

## Phase 6 — OpenTofu Remote State & OCI-as-CRDs Handoff

- [ ] **Remote OpenTofu state:** Migrate OpenTofu state for `proxmox/terraform` and `oracle/terraform` to an OCI Object Storage S3-compatible backend. The bucket, credentials and backend files are ready; the migration is not done.
- [x] **Reconcile OCI OpenTofu state drift:** Import or reconcile missing state entries in `oracle/terraform/terraform.tfstate` (`talos_machine_bootstrap`, kubeconfig outputs, and the Talos custom image reference).
- [ ] **Phase 3 OCI handoff (CAPI + Crossplane):** Move `talos-oci` node and VCN lifecycle into CAPI (`CAPOCI` and Talos providers) and Crossplane OCI CRDs managed from Proxmox so OpenTofu only bootstraps Proxmox.

---

## Phase 7 — Security, Policy & Zero-Trust

- [ ] **Gateway-level SSO (`SecurityPolicy`):** Configure Envoy Gateway OIDC `SecurityPolicy` so internal apps without native OIDC sit behind Keycloak authentication.
- [x] **Cilium NetworkPolicies:** Enforce least-privilege east-west traffic rules (for example, restrict OpenBao port `8200` to ESO and Envoy, and restrict `pg-shared:5432` to Keycloak). In place for OpenBao and `pg-shared`; other workloads are still open. Forgejo, Vaultwarden and the demo app followed. OCI is in progress.
- [ ] **Admission guardrails:** Deploy Kyverno or native Kubernetes `ValidatingAdmissionPolicy` rules to block `:latest` tags, require memory limits, and restrict privileged namespaces. Native policies are live on both clusters, but they only warn so far.
- [ ] **Vulnerability scanning:** Deploy Trivy Operator for continuous CVE and misconfiguration scanning across both clusters.
- [x] **Firewall cleanup:** Restrict `admin_cidrs` in `oracle/terraform/env/main.tfvars` away from `0.0.0.0/0`.
- [ ] **DNSSEC cleanup:** Delete the orphaned deSEC `DS 26803` record in Spaceship DNSSEC settings (retaining Cloudflare `DS 2371`).
- [ ] **Keycloak hardening:** Parts A and B of the prepared change.
- [ ] **CrowdSec detection:** Parse the Envoy access log.
- [ ] **Firewall on the OCI node:** Evaluate the Talos ingress firewall as a second layer.

---

## Phase 8 — Split-Horizon DNS (Blocky) & Homelab Portal

- [ ] **Blocky DNS:** Deploy Blocky on Proxmox as a declarative, GitOps-managed DNS server for LAN and Headscale clients, providing ad/tracker blocking and local split-horizon resolution for `*.home.vrtexe.com` so internal services remain reachable if WAN connectivity drops. Blocky runs since 2026-12-25, but no device uses it yet.
- [ ] **Homelab Portal:** Deploy `Homepage` (services) and `Glance` (reading) under `*.cloud.vrtexe.com` behind the Keycloak login, with live status widgets for Proxmox, Argo CD, Forgejo, OpenBao, CrowdSec, Blocky, and backups.

---

## Phase 9 — Lightweight Observability & Alerting

- [ ] **Metrics and logs:** Deploy VictoriaMetrics, VictoriaLogs, Fluent Bit (or Grafana Alloy), Grafana (with Keycloak OIDC), and Alertmanager for dashboards and alerts covering Proxmox VMs, Talos nodes, `kube-apiserver` memory, Envoy Gateway, CrowdSec, Blocky, Trivy, and backup jobs.
- [x] **Push notifications:** Deploy `ntfy` for real-time push alerts from Alertmanager, Argo CD, CrowdSec, and backup CronJobs. Live for Gatus and the backup checks. Both phones still have to be set up.
- [x] **Uptime monitoring:** Deploy Gatus or Uptime Kuma to monitor internal and public endpoints and TLS certificate expiry. Gatus is in place.
- [ ] **Outside check for outages at home:** Let Proxmox and OCI each send a regular ping to healthchecks.io, which sends an email when the pings stop. Alerts from the home cluster cannot report its own outage. Alternative without another account: Gatus on OCI with a heartbeat check.

---

## Phase 10 — Personal Self-Hosted Apps (Optional)

- [ ] **Vaultwarden:** Personal password manager (kept separate from OpenBao). Runs since 2026-12-25 with Keycloak login, and its restore was tested.
- [ ] **Paperless-ngx:** Searchable PDF and document OCR archive with Keycloak OIDC (scale-to-zero candidate via Phase 1).
- [ ] **Lightweight productivity tools:** Miniflux (RSS), Karakeep or Linkding (bookmarks), and Stirling-PDF (all lightweight, OIDC-friendly, and scale-to-zero friendly).
- [ ] **Immich:** Self-hosted photo backup once bulk storage is attached to Proxmox.

---

## Quick One-Off Follow-Ups

- [ ] Enable **Enforce HTTPS** for `openagentmap.vrtexe.com` in GitHub Pages once the negative DNS cache clears.
- [ ] Switch the personal laptop (`fedora`) from default Tailscale.com back onto self-hosted Headscale (`https://headscale.cloud.vrtexe.com`) via Keycloak OIDC when ready.
- [ ] Join the Mac and both phones to Headscale, so that the home services are reachable from outside.
- [ ] Plan regular updates of Talos, Kubernetes, Cilium and the Proxmox host.
