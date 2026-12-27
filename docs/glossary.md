
## Kubernetes, Cloud-Native Security & GitOps

### Arquitectura y Control Plane
* **K3s:** Distribución ligera de Kubernetes certificada por CNCF, empaquetada en un único binario con `containerd` embebido, ideal para edge, IoT y homelabs empresariales.
* **Control Plane:** Conjunto de componentes que gestionan el estado global del clúster (API Server, Scheduler, Controller Manager y datastore).
* **Kubelet:** Agente principal que corre en cada nodo Linux; se comunica con el API Server, asegura que los contenedores de cada Pod estén corriendo y monitorea la salud física del host.
* **Scheduler:** Componente del Control Plane encargado de asignar Pods nuevos (`Pending`) a nodos disponibles según sus recursos libres, afinidades y *taints*.
* **CoreDNS:** Servidor DNS interno del clúster encargado de la resolución de nombres de servicios (ej. `kubernetes.default.svc.cluster.local`).

### Objetos y Gestión de Cargas
* **Namespace:** Partición lógica dentro de un clúster Kubernetes que permite aislar recursos, políticas de acceso y cuotas por entorno o dominio de cumplimiento (ej. `prod-cde`, `argocd`, `monitoring`).
* **Pod:** Unidad mínima desplegable en Kubernetes; encapsula uno o más contenedores que comparten red (IP única) y almacenamiento.
* **Deployment:** Controlador declarativo que gestiona el ciclo de vida y la cantidad de réplicas de Pods *stateless* (sin estado persistente).
* **StatefulSet:** Controlador diseñado para cargas con estado persistente o identidad de red fija (ej. `argocd-application-controller-0`).
* **CRD (Custom Resource Definition):** Extensión de la API nativa de Kubernetes que permite definir tipos de objetos propios (ej. `Application` de ArgoCD o `CiliumNetworkPolicy` de Cilium).

### Resiliencia, Estados y Recursos del Nodo
* **Pod Status — `Pending`:** El Pod fue aceptado por el clúster, pero aún no pudo ser agendado en un nodo (generalmente por falta de CPU/RAM o por un *Taint* activo).
* **Pod Status — `Evicted`:** El Pod fue desalojado forzosamente por Kubelet porque el nodo superó un umbral crítico de consumo de disco o memoria.
* **Pod Status — `CrashLoopBackOff`:** El contenedor inicia, falla con un error interno y Kubernetes lo reinicia con intervalos exponenciales.
* **Taint & Toleration:** Mecanismo de restricción de nodos. Un *Taint* (ej. `node.kubernetes.io/disk-pressure:NoSchedule`) impide que el Scheduler agende Pods nuevos en un nodo enfermo, salvo que el Pod tenga una *Toleration* explícita.
* **MemoryPressure / DiskPressure:** Condiciones de salud del nodo reportadas por Kubelet cuando la RAM libre o el espacio en disco (`nodefs` / `imagefs`) caen por debajo de los umbrales configurados (`eviction-hard`).
* **Inodes (Inodos):** Estructuras de datos del sistema de archivos Linux que almacenan metadatos de cada archivo; si se agotan al 100%, el sistema no puede crear archivos nuevos aunque queden gigabytes libres.

### Networking, eBPF y Seguridad (Zero Trust)
* **CNI (Container Network Interface):** Plugin encargado de asignar direcciones IP a los Pods y gestionar el enrutamiento y filtrado de red dentro del clúster.
* **eBPF (Extended Berkeley Packet Filter):** Tecnología del kernel de Linux que permite ejecutar programas aislados de alta velocidad directamente en el kernel sin cambiar su código fuente; utilizada por Cilium para networking, observabilidad y seguridad sin depender de `iptables`.
* **Cilium:** CNI moderno basado en eBPF que implementa enrutamiento, balanceo de carga y políticas de seguridad de capa 3 a capa 7 (L3-L7).
* **Hubble:** Capa de observabilidad distribuida construida sobre Cilium y eBPF que permite inspeccionar flujos de red entre Pods en tiempo real (`ALLOW` / `DROP`).
* **NetworkPolicy (`netpol`):** Recurso nativo de Kubernetes (`networking.k8s.io/v1`) que actúa como firewall a nivel de Pod (capas 3 y 4: IPs, namespaces, etiquetas y puertos).
* **CiliumNetworkPolicy (`cnp`):** CRD extendido de Cilium (`cilium.io/v2`) que permite reglas de seguridad avanzadas conscientes de identidad y capa de aplicación (L7: rutas HTTP, consultas DNS, Kafka).
* **Default Deny All:** Patrón fundamental de arquitectura *Zero Trust* y cumplimiento PCI DSS que bloquea todo el tráfico entrante (`Ingress`) y saliente (`Egress`) por defecto, habilitando únicamente los flujos explícitamente autorizados.

### GitOps y Gobernanza Continua
* **GitOps:** Modelo operativo donde un repositorio Git actúa como única fuente de verdad (*Single Source of Truth*) para definir tanto la infraestructura como las aplicaciones y políticas de seguridad.
* **ArgoCD:** Motor de entrega continua declarativa (*Continuous Delivery*) para Kubernetes que sincroniza continuamente el estado definido en Git con el estado real del clúster.
* **Configuration Drift:** Desviación entre la configuración deseada almacenada en Git y el estado real en ejecución (por ejemplo, tras un cambio o borrado manual con `kubectl`).
* **Self-Healing (`selfHeal: true`):** Capacidad de ArgoCD de detectar automáticamente un *drift* en el clúster y revertirlo sin intervención humana para restaurar el estado declarado en Git.
* **Prune (`prune: true`):** Política de sincronización que elimina automáticamente del clúster aquellos recursos que fueron borrados del repositorio Git.

## Kubernetes, Cloud-Native Security & GitOps

### Arquitectura y Control Plane
* **K3s:** Distribución ligera de Kubernetes certificada por CNCF, empaquetada en un único binario con `containerd` embebido, ideal para edge, IoT y homelabs empresariales.
* **Control Plane:** Conjunto de componentes que gestionan el estado global del clúster (API Server, Scheduler, Controller Manager y datastore).
* **Kubelet:** Agente principal que corre en cada nodo Linux; se comunica con el API Server, asegura que los contenedores de cada Pod estén corriendo y monitorea la salud física del host.
* **Scheduler:** Componente del Control Plane encargado de asignar Pods nuevos (`Pending`) a nodos disponibles según sus recursos libres, afinidades y *taints*.
* **CoreDNS:** Servidor DNS interno del clúster encargado de la resolución de nombres de servicios (ej. `kubernetes.default.svc.cluster.local`).

### Objetos y Gestión de Cargas
* **Namespace:** Partición lógica dentro de un clúster Kubernetes que permite aislar recursos, políticas de acceso y cuotas por entorno o dominio de cumplimiento (ej. `prod-cde`, `argocd`, `monitoring`).
* **Pod:** Unidad mínima desplegable en Kubernetes; encapsula uno o más contenedores que comparten red (IP única) y almacenamiento.
* **Deployment:** Controlador declarativo que gestiona el ciclo de vida y la cantidad de réplicas de Pods *stateless* (sin estado persistente).
* **StatefulSet:** Controlador diseñado para cargas con estado persistente o identidad de red fija (ej. `argocd-application-controller-0`).
* **CRD (Custom Resource Definition):** Extensión de la API nativa de Kubernetes que permite definir tipos de objetos propios (ej. `Application` de ArgoCD o `CiliumNetworkPolicy` de Cilium).

### Resiliencia, Estados y Recursos del Nodo
* **Pod Status — `Pending`:** El Pod fue aceptado por el clúster, pero aún no pudo ser agendado en un nodo (generalmente por falta de CPU/RAM o por un *Taint* activo).
* **Pod Status — `Evicted`:** El Pod fue desalojado forzosamente por Kubelet porque el nodo superó un umbral crítico de consumo de disco o memoria.
* **Pod Status — `CrashLoopBackOff`:** El contenedor inicia, falla con un error interno y Kubernetes lo reinicia con intervalos exponenciales.
* **Taint & Toleration:** Mecanismo de restricción de nodos. Un *Taint* (ej. `node.kubernetes.io/disk-pressure:NoSchedule`) impide que el Scheduler agende Pods nuevos en un nodo enfermo, salvo que el Pod tenga una *Toleration* explícita.
* **MemoryPressure / DiskPressure:** Condiciones de salud del nodo reportadas por Kubelet cuando la RAM libre o el espacio en disco (`nodefs` / `imagefs`) caen por debajo de los umbrales configurados (`eviction-hard`).
* **Inodes (Inodos):** Estructuras de datos del sistema de archivos Linux que almacenan metadatos de cada archivo; si se agotan al 100%, el sistema no puede crear archivos nuevos aunque queden gigabytes libres.

### Networking, eBPF y Seguridad (Zero Trust)
* **CNI (Container Network Interface):** Plugin encargado de asignar direcciones IP a los Pods y gestionar el enrutamiento y filtrado de red dentro del clúster.
* **eBPF (Extended Berkeley Packet Filter):** Tecnología del kernel de Linux que permite ejecutar programas aislados de alta velocidad directamente en el kernel sin cambiar su código fuente; utilizada por Cilium para networking, observabilidad y seguridad sin depender de `iptables`.
* **Cilium:** CNI moderno basado en eBPF que implementa enrutamiento, balanceo de carga y políticas de seguridad de capa 3 a capa 7 (L3-L7).
* **Hubble:** Capa de observabilidad distribuida construida sobre Cilium y eBPF que permite inspeccionar flujos de red entre Pods en tiempo real (`ALLOW` / `DROP`).
* **NetworkPolicy (`netpol`):** Recurso nativo de Kubernetes (`networking.k8s.io/v1`) que actúa como firewall a nivel de Pod (capas 3 y 4: IPs, namespaces, etiquetas y puertos).
* **CiliumNetworkPolicy (`cnp`):** CRD extendido de Cilium (`cilium.io/v2`) que permite reglas de seguridad avanzadas conscientes de identidad y capa de aplicación (L7: rutas HTTP, consultas DNS, Kafka).
* **Default Deny All:** Patrón fundamental de arquitectura *Zero Trust* y cumplimiento PCI DSS que bloquea todo el tráfico entrante (`Ingress`) y saliente (`Egress`) por defecto, habilitando únicamente los flujos explícitamente autorizados.

### GitOps y Gobernanza Continua
* **GitOps:** Modelo operativo donde un repositorio Git actúa como única fuente de verdad (*Single Source of Truth*) para definir tanto la infraestructura como las aplicaciones y políticas de seguridad.
* **ArgoCD:** Motor de entrega continua declarativa (*Continuous Delivery*) para Kubernetes que sincroniza continuamente el estado definido en Git con el estado real del clúster.
* **Configuration Drift:** Desviación entre la configuración deseada almacenada en Git y el estado real en ejecución (por ejemplo, tras un cambio o borrado manual con `kubectl`).
* **Self-Healing (`selfHeal: true`):** Capacidad de ArgoCD de detectar automáticamente un *drift* en el clúster y revertirlo sin intervención humana para restaurar el estado declarado en Git.
* **Prune (`prune: true`):** Política de sincronización que elimina automáticamente del clúster aquellos recursos que fueron borrados del repositorio Git.
