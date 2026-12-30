# Home lab infrastructure

OpenTofu code for the machines of two Talos Linux clusters. Everything that runs inside the clusters comes from [homelab-gitops](https://github.com/vrtexe/homelab-gitops), which Argo CD applies.

| Folder | What it creates |
|---|---|
| `proxmox/vm` | Shell scripts that prepare a fresh Proxmox host for OpenTofu |
| `proxmox/terraform` | The home cluster `talos-cluster`: virtual machines, Talos, Kubernetes, Cilium and Argo CD |
| `oracle/terraform` | The public cluster `talos-oci` in Oracle Cloud: network, machines, Talos, Kubernetes, Cilium and the backup bucket |

[ROADMAP.md](ROADMAP.md) lists what is done and what comes next.

## Plan a change

You need `tofu`, `talosctl` in the version of the cluster, and `kubectl`. The variable files with secrets, the state and the access files are not in this repository.

```sh
cd proxmox/terraform      # or oracle/terraform
tofu init
tofu plan -var-file=proxmox_secret.tfvars -var-file=github_secret.tfvars -var-file=env/main.tfvars
```

For Oracle, the first two files are replaced by `oci_secret.tfvars`.

## Before you apply

- **Read the whole plan.** A plan with `-target` on the Argo CD release also pulls in the machine settings of Talos.
- **A new Cilium version needs a replace.** The rendered Cilium manifest is ignored in later plans, because Helm generates new certificates every time. Plan with `-replace` on the `talos_machine_configuration_apply` of the control plane, apply, and then run `talosctl upgrade-k8s` with the present Kubernetes version.
- **A merged pull request changes only the code.** Versions of Talos, Kubernetes, Cilium and Argo CD reach a cluster through `tofu apply` and `talosctl`.
- **Never run `tofu fmt -diff`** in the two `terraform` folders. It prints the variable files, also those with secrets.

[Renovate](.github/renovate.json5) opens the pull requests for new versions once a day.
