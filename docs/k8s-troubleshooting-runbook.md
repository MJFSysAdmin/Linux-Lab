# K3s & GitOps Troubleshooting Runbook (`k8s01`)

Metodología de diagnóstico descendente (Top-Down) ante fallos de sincronización o disponibilidad de pods.

## 1. Capa de Aplicación / GitOps (ArgoCD)
* **Síntoma:** `SYNC STATUS: Unknown` o `Degraded`.
* **Causa probable:** El controlador no puede comparar Git contra el clúster (`argocd-repo-server` caído) o la ruta configurada no tiene manifiestos en su raíz.
* **Comandos de inspección:**
  - Ver estado de los pods internos de ArgoCD:
    `kubectl get pods -n argocd`
  - Ver el mensaje de error exacto de la aplicación:
    `kubectl describe application <nombre-app> -n argocd`

## 2. Capa de Control Plane / Scheduler
* **Síntoma:** Pods en estado `Pending` (no se agendan) o `Evicted` (desalojados por el nodo).
* **Causa probable:** Kubelet detectó presión de recursos en el host (`MemoryPressure` o `DiskPressure`) y aplicó un `Taint` de bloqueo (`NoSchedule`).
* **Comandos de inspección:**
  - Revisar salud del nodo, condiciones activas y taints:
    `kubectl describe node k8s01`
  - Ver los últimos eventos del clúster ordenados por tiempo:
    `kubectl get events -A --sort-by=.lastTimestamp`

## 3. Capa de Sistema Operativo / Host (`10.10.30.60`)
* **Síntoma:** Contradicción entre lo que reporta Kubelet (`DiskPressure`) y la capacidad real del servidor.
* **Causa probable:** Umbrales por defecto de Kubelet (`eviction-hard`) demasiado estrictos para un entorno de laboratorio, o partición LVM sin expandir.
* **Comandos de inspección:**
  - Verificar espacio en disco por montaje:
    `df -h`
  - Verificar disponibilidad de inodos:
    `df -ih`
  - Verificar memoria RAM libre y caché:
    `free -h`
  - Revisar parámetros activos de Kubelet en K3s:
    `cat /etc/rancher/k3s/config.yaml`

## 4. Capa de Red / CNI (Kubernetes vs Cilium)
* **Síntoma:** Una política aplicada no aparece al consultarla por su nombre abreviado.
* **Causa probable:** Confusión entre el recurso nativo de Kubernetes (`NetworkPolicy` / `netpol`, grupo `networking.k8s.io`) y el CRD extendido de Cilium (`CiliumNetworkPolicy` / `cnp`, grupo `cilium.io`).
* **Comandos de inspección:**
  - Listar políticas nativas de Kubernetes:
    `kubectl get netpol -A`
  - Listar políticas extendidas de Cilium:
    `kubectl get cnp -A`
