# NFD — Node Feature Discovery for RKE2 + SmartNIC

Automates node labeling for CPU capabilities and PCI device inventory on RKE2 clusters.

## What gets labeled

### CPU labels (via `cpu-features.yaml`)
| Label | Meaning |
|---|---|
| `cpu.feature.node.kubernetes.io/avx2` | AVX2 SIMD support |
| `intel.feature.node.kubernetes.io/avx512` | Full AVX-512 suite |
| `cpu.feature.node.kubernetes.io/aes-ni` | Hardware AES acceleration |
| `cpu.feature.node.kubernetes.io/hyperthreading` | SMT enabled |
| `cpu.feature.node.kubernetes.io/dpdk-ready` | SSE4.2 + RDRAND (DPDK minimum) |

### SmartNIC / DPU labels (via `pci-smartnic.yaml`)
| Label | Meaning |
|---|---|
| `smartnic.feature.node.kubernetes.io/present` | Any SmartNIC detected |
| `smartnic.feature.node.kubernetes.io/vendor` | `mellanox` / `marvell` / `netronome` / `pensando` / `intel-ipu` |
| `smartnic.feature.node.kubernetes.io/model` | `bluefield2` / `bluefield3` |
| `network.feature.node.kubernetes.io/sriov-capable` | SR-IOV capable NIC present |

### PCI class labels (via `pci-classes.yaml`)
| Label | Meaning |
|---|---|
| `gpu.feature.node.kubernetes.io/present` | GPU detected |
| `fpga.feature.node.kubernetes.io/present` | FPGA detected |
| `storage.feature.node.kubernetes.io/nvme` | NVMe controller present |
| `crypto.feature.node.kubernetes.io/accelerator` | Crypto accelerator present |

NFD also auto-generates raw PCI labels:
```
feature.node.kubernetes.io/pci-0200_15b3.present=true   # Mellanox Ethernet
feature.node.kubernetes.io/pci-0207_15b3.present=true   # Mellanox Infiniband
```

## Deploy

### Option A — Helm (recommended)
```bash
# Set kubeconfig for RKE2
export KUBECONFIG=/etc/rancher/rke2/rke2.yaml

chmod +x helm/install.sh
./helm/install.sh
```

### Option B — Helm manually
```bash
export KUBECONFIG=/etc/rancher/rke2/rke2.yaml

helm upgrade --install nfd \
  oci://registry.k8s.io/nfd/charts/node-feature-discovery \
  --version 0.18.3 \
  --namespace node-feature-discovery \
  --create-namespace \
  --values helm/values.yaml

# Apply NodeFeatureRules separately (CRD must exist first)
kubectl apply -f nodefeaturerules/
```

### Option C — NodeFeatureRules only (NFD already installed)
```bash
kubectl apply -f nodefeaturerules/
```

## Verify labels

```bash
# Check SmartNIC nodes
kubectl get nodes -l smartnic.feature.node.kubernetes.io/present=true

# Check CPU capabilities
kubectl get nodes -l cpu.feature.node.kubernetes.io/dpdk-ready=true

# Dump all NFD labels for a node
kubectl get node <node-name> -o json \
  | jq '.metadata.labels | to_entries[] | select(.key | startswith("feature.node.kubernetes.io"))'

# Check raw PCI labels
kubectl get node <node-name> --show-labels \
  | tr ',' '\n' | grep pci
```

## Use in Pod scheduling

```yaml
# Schedule only on nodes with a Mellanox SmartNIC
nodeSelector:
  smartnic.feature.node.kubernetes.io/vendor: mellanox

# Require AVX-512 + SmartNIC (affinity example)
affinity:
  nodeAffinity:
    requiredDuringSchedulingIgnoredDuringExecution:
      nodeSelectorTerms:
        - matchExpressions:
            - key: intel.feature.node.kubernetes.io/avx512
              operator: Exists
            - key: smartnic.feature.node.kubernetes.io/present
              operator: Exists
```

## Customization

### Add a custom PCI device
Edit `nodefeaturerules/pci-smartnic.yaml` and add a new rule with your vendor/device IDs.
PCI IDs can be looked up at https://pci-ids.ucw.cz/

### Add a custom CPU feature flag
Edit `nodefeaturerules/cpu-features.yaml`. CPUID flag names must match what NFD exposes —
run `kubectl logs -n node-feature-discovery -l app=nfd-worker | grep cpuid` to see available flags.

## File structure

```
nfd/
├── helm/
│   ├── values.yaml          # NFD Helm chart configuration
│   └── install.sh           # One-shot deploy script
├── nodefeaturerules/
│   ├── cpu-features.yaml    # CPU ISA + topology labels
│   ├── pci-smartnic.yaml    # SmartNIC/DPU vendor detection
│   └── pci-classes.yaml     # GPU, FPGA, NVMe, crypto labels
└── kustomize/
    ├── base/                # Namespace + NodeFeatureRules
    └── overlays/rke2/       # RKE2-specific patches
```
