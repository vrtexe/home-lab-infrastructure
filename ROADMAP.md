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

- [ ] **Pod right-sizing:** Compare the reserved memory of every workload with its real use before anything changes. A first report with KRR ran at the end of December 2026; the next one follows when more history exists (from 2027-01-08). The Vertical Pod Autoscaler stays an option after that.
- [ ] **Runtime memory tuning:** Configure Keycloak JVM G1GC heap shrinking flags (`-XX:MinHeapFreeRatio=10 -XX:MaxHeapFreeRatio=20`) and Go `GOMEMLIMIT` settings where helpful so idle runtimes return RAM to the OS.
- [ ] **Scale-to-zero for idle workloads (KEDA):** Evaluate KEDA with its HTTP Add-on, or Sablier, for apps that are rarely used. Not started, because the gain is small while most idle apps use little memory.
- [x] **CI runners on demand:** Forgejo workflows run in a new pod for every job, so no runner waits in memory. KEDA was not needed.
- [ ] **OCI burst workers (CAPI + CAPOCI):** On hold. The Always Free allowance is 2 OCPU and 12 GB in total and is fully used since the worker `node-1` joined on 2026-12-26. Node autoscaling on Proxmox (`CAPMOX`) waits for a second physical host.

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
- [x] **Second copy outside OCI:** A job copies the encrypted backups to Google Drive every day. Live since 2026-12-25, and copies were restored from there on 2026-12-27.
- [x] **Encrypt backups before upload:** Every backup job encrypts with `age` before the upload. OpenBao snapshots are encrypted by OpenBao itself.
- [ ] **Loss of the OCI account:** The recovery of Keycloak, Headscale and the backups from Google Drive is written. Still to do: test it as a whole.

---

## Phase 5 — Forgejo Mirrors, CI/CD & Dependency Automation

- [x] **GitHub mirrors:** Forgejo pulls copies of `homelab` and `homelab-gitops` from GitHub. Argo CD keeps reading from GitHub.
- [x] **Forgejo Actions Runner:** Runs on Proxmox with the label `home` for one private organisation. Every job gets its own pod.
- [ ] **Private OCI registry:** Use the container and Helm registry of Forgejo (`git.home.vrtexe.com`) for own images. Before the first image, decide how the backup treats them.
- [x] **Renovate:** Runs in GitHub Actions every day and opens update pull requests in both repositories. Pull requests are merged by hand.

---

## Phase 6 — OpenTofu Remote State & OCI-as-CRDs Handoff

- [ ] **Remote OpenTofu state:** Migrate OpenTofu state for `proxmox/terraform` and `oracle/terraform` to an OCI Object Storage S3-compatible backend. The bucket, credentials and backend files are ready; the migration is not done.
- [x] **Reconcile OCI OpenTofu state drift:** Import or reconcile missing state entries in `oracle/terraform/terraform.tfstate` (`talos_machine_bootstrap`, kubeconfig outputs, and the Talos custom image reference).
- [ ] **Phase 3 OCI handoff (CAPI + Crossplane):** Move `talos-oci` node and VCN lifecycle into CAPI (`CAPOCI` and Talos providers) and Crossplane OCI CRDs managed from Proxmox so OpenTofu only bootstraps Proxmox.

---

## Phase 7 — Security, Policy & Zero-Trust

- [x] **Gateway-level SSO (`SecurityPolicy`):** Envoy Gateway asks for the Keycloak login in front of internal apps without their own OIDC login.
- [ ] **Cilium NetworkPolicies:** Enforce least-privilege traffic rules. In place for all newer apps, the databases and OpenBao. Older workloads follow.
- [ ] **Admission guardrails:** Deploy Kyverno or native Kubernetes `ValidatingAdmissionPolicy` rules to block `:latest` tags, require memory limits, and restrict privileged namespaces. Native policies are live on both clusters, but they only warn so far.
- [ ] **Vulnerability scanning:** The Trivy Operator scans the images on Proxmox every week, with a dashboard in Grafana. Still to do: OCI and the machines themselves.
- [x] **Firewall cleanup:** Restrict `admin_cidrs` in `oracle/terraform/env/main.tfvars` away from `0.0.0.0/0`.
- [ ] **DNSSEC cleanup:** Delete the orphaned deSEC `DS 26803` record in Spaceship DNSSEC settings (retaining Cloudflare `DS 2371`).

---

## Phase 8 — Split-Horizon DNS (Blocky) & Homelab Portal

- [x] **Blocky DNS:** Two Blocky servers block ads and trackers: one on OCI for all VPN devices, one on Proxmox for devices at home that choose it. Neither stores which sites are visited.
- [x] **Homelab Portal:** An own start page at `start.home.vrtexe.com` behind the Keycloak login shows all apps, the checks, the backups and the use of the servers.

---

## Phase 9 — Lightweight Observability & Alerting

- [x] **Metrics and logs:** VictoriaMetrics, VictoriaLogs and Grafana (with Keycloak login) collect metrics and logs of both clusters and of the Proxmox host. Alerts come from Grafana and Gatus.
- [x] **Push notifications:** `ntfy` sends the alerts of Gatus, Grafana and the backup checks to the phone.
- [x] **Uptime monitoring:** Deploy Gatus or Uptime Kuma to monitor internal and public endpoints and TLS certificate expiry. Gatus is in place.
- [ ] **Outside check for outages at home:** Alerts from the home cluster cannot report its own outage. Preferred: a small second Gatus on OCI. Alternative: regular pings to healthchecks.io.

---

## Phase 10 — Personal Self-Hosted Apps (Optional)

- [x] **Vaultwarden:** Personal password manager (kept separate from OpenBao), with Keycloak login. Its restore was tested.
- [x] **Paperless-ngx:** Searchable archive for PDFs and scans with Keycloak login. Single documents can be shared through `docs.cloud.vrtexe.com`.
- [x] **Reading:** Miniflux and ReactFlux for news feeds, RSS-Bridge for sites without a feed, Readeck for saved articles, changedetection.io for changes on web pages.
- [x] **Files and documents:** FileBrowser with private, shared and public folders, BookStack as wiki, BentoPDF for PDF tools.
- [x] **Small helpers:** IT-Tools and Receipt Wrangler.
- [ ] **Mail server:** Stalwart runs on OCI. The move of the main domain to it is not finished.
- [ ] **Photos:** Immich or Ente Photos, once a large disk is attached to Proxmox.

---

## Quick One-Off Follow-Ups

- [x] Enable **Enforce HTTPS** for `openagentmap.vrtexe.com` in GitHub Pages.
- [x] Switch the personal laptop from the default Tailscale service to the self-hosted Headscale.
- [x] Join the Mac, the phones and the tablet to Headscale, so that the home services are reachable from outside.
- [x] Update Talos, Kubernetes, Cilium and the Proxmox host. Done on 2026-12-27 and 2026-12-28; the steps are written down.
- [ ] Update Envoy Gateway to the current release on both clusters (January 2027).
- [ ] Move the home cluster to Talos 1.14, which newer Kubernetes releases need.
