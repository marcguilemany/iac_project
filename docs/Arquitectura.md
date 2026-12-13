# AGENT.md — Arquitectura Multi-Tenant Reverse Proxy SAP Business One (RKE2 + Rancher)

## 1. Propósito del Repositorio
Este proyecto despliega y gestiona mediante **Infraestructura como Código (IaC)** y **GitOps** la plataforma centralizada de Reverse Proxy para **SAP Business One** sobre clústeres **RKE2**, orquestados desde **Rancher** con **Fleet** y **Gitea**.

El objetivo es consolidar la exposición externa de cada cliente en **1 única IP pública** (reduciendo el consumo de 3 IPs a 1 IP) con aislamiento estricto por *tenant*, alta disponibilidad (HA) y enrutamiento validado para SAP B1.

---

## 2. Stack Tecnológico y Topología
* **Orquestación:** RKE2 (3 nodos SLES 15 en HA por región/CPD).
* **CNI & Red Avanzada:**
  * **Cilium (eBPF):** Interfaz primaria (`eth0`) en VLAN DMZ y cumplimiento de `NetworkPolicy`.
  * **Multus CNI:** Segunda interfaz de red (`net1`) conectada directamente a la VLAN LAN para enrutar tráfico privado hacia los backends SAP.
  * **MetalLB:** Asignación de IPs Virtuales (VIP) fijas en capa 2/BGP dentro de la DMZ.
* **Gestión & GitOps:** Rancher Management Server + Rancher Fleet sincronizado contra Gitea.
* **Data Plane (Proxy):** Pods `nginx:1.27-alpine` ejecutándose sin privilegios (`runAsNonRoot: true`, `UID 101`, `readOnlyRootFilesystem: true`).

### Regiones / CPDs
1. **Europa (CPD G):**
   * **VLAN 1009 (DMZ):** `100.72.9.128/25` (VIPs MetalLB, ej. `100.72.9.140`).
   * **VLAN 1008 (LAN):** `100.72.9.0/25` (Gateway `100.72.9.126` hacia VMs SAP en `10.234.104.x` / `100.72.0.0/16`).
2. **USA (CPD W):**
   * **VLAN 1009 (DMZ):** `100.75.9.128/25` (VIPs MetalLB, ej. `100.75.9.140`).
   * **VLAN 1008 (LAN):** `100.75.9.0/25` (Gateway `100.75.9.126` hacia VMs SAP en `10.255.96.x` / `100.75.0.0/16`).

---

## 3. Estructura Esperada del Proyecto
```text
├── charts/
│   └── sap-b1-tenant/           # Helm Chart estándar multi-tenant
│       ├── Chart.yaml
│       ├── values.yaml
│       └── templates/
│           ├── namespace.yaml
│           ├── configmap-nginx.yaml
│           ├── deployment.yaml
│           ├── pdb.yaml
│           ├── service-lb.yaml
│           └── networkpolicy.yaml
├── tenants/
│   ├── europa/
│   │   └── <cliente>/
│   │       └── fleet.yaml       # Definición Fleet por cliente EU
│   └── usa/
│       └── <cliente>/
│           └── fleet.yaml       # Definición Fleet por cliente USA
└── ansible/ / opentofu/         # Provisionamiento base de nodos RKE2, Cilium, Multus y MetalLB
```

---

## 4. Reglas Críticas de Configuración SAP Business One (NGINX)
Al generar o modificar plantillas de `nginx.conf` (`configmap-nginx.yaml`), respeta obligatoriamente estas reglas validadas en producción:

1. **Mapeo de Puertos (Externo -> Contenedor no-root):**
   * **80 -> 8080:** Redirección permanente `301` hacia `https://$host$request_uri`. * **443 -> 8444:** Exclusivo para **Web Client (Fiori)** (`https://<dominio>/`), incluyendo sus rutas internas `/auth/auth/`, `/auth/sp/`, `/webx`, `/sapui5`, `/tcli`, `/gate` y `/anly` apuntando al upstream `WebClient` (`:443`). Nunca apuntar `/auth` del puerto `443` hacia Keycloak (`:40020`). * **8443 -> 8443:** Concentrador oficial de servicios centrales de plataforma: * `/ControlCenter` -> estáticos extraídos de `SLDControlCenter.war` con `root /usr/share/nginx/html;` (directorio padre, nunca duplicando `/ControlCenter`). * `/sld` y `/ExtensionManager` -> `SLDService` (`:40000`). * `/auth/` (`location ^~ /auth/`) -> `B1as` / Keycloak (`:40020`) con `rewrite ^/auth/auth/(.*)$ /auth/$1 break;`, `Host` ajustado al puerto externo (`8443`) y `proxy_pass https://B1as;` sin barra final.
     * `/b1s` -> `ServiceLayer` (`:50000`) con timeouts de `300s`.
     * `/Enablement`, `/IMCC`, `/sap`, `/DemandPlanning`, `/b1a-lib` -> `AnalyticService` (`:40003`).
     * `/dispatcher`, `/dispatcher/WebSocketService`, `/help` -> `BASService` (`:8100`).
     * `/B1iXcellerator` -> `B1iService` (`:8443` interno).
     * `/mobileservice` -> `MobileService` (`:40005`).
2. **Buffers OIDC / SAML:** Mantener siempre `client_max_body_size 100M;`, `proxy_buffer_size 128k;`, `proxy_buffers 4 256k;` y `proxy_busy_buffers_size 256k;` para evitar errores `502 Bad Gateway` con tokens grandes de Keycloak.
3. **WebSockets:** Habilitar `proxy_http_version 1.1`, `Upgrade` y `Connection "upgrade"` en Web Client, BAS y `/auth/`.
4. **Cifrado y Seguridad:** Solo `TLSv1.2 TLSv1.3`, `ssl_reject_handshake on` en el servidor por defecto sin SNI, y bloqueo de extensiones `.exe`, `.sh` y archivos ocultos excepto `/.well-known` (`location ~* \.(exe|sh)$|/\.(?!well-known) { deny all; }`).

---

## 5. Reglas de Seguridad y Alta Disponibilidad (Kubernetes)
* **Aislamiento Zero Cross-Tenant:** Cada cliente vive en su propio `Namespace` (`tenant-<nombre>`). Toda `NetworkPolicy` debe denegar el tráfico Este-Oeste entre namespaces y permitir `egress` **únicamente** hacia CoreDNS (`kube-system:53`) y las IPs y puertos SAP declarados en los `values` del cliente.
* **Alta Disponibilidad:**
  * `replicas: 2` como mínimo por tenant.
  * `podAntiAffinity` obligatorio por `kubernetes.io/hostname`.
  * `PodDisruptionBudget` con `minAvailable: 1` y `RollingUpdate` con `maxUnavailable: 0`.
* **Inmutabilidad y Secretos:**
  * Nunca commitear claves privadas (`.key`), certificados (`.crt`) ni contraseñas en texto plano en Git; referenciar siempre objetos `Secret` de Kubernetes (`tls.secretName` y `sap-internal-ca`).
  * Incluir anotación `checksum/config` en el `Deployment` para forzar el reciclaje ordenado de pods ante cambios en el `ConfigMap`.

---

## 6. Convenciones para el Agente
* **Idioma:** Documentación, comentarios en YAML/Ansible y mensajes de commit en **español**.
* **Validación antes de finalizar cambios:**
  * Ejecutar `helm lint charts/sap-b1-tenant` y `helm template` contra los `fleet.yaml` de ejemplo (`argdemo` y `piloto-us`) para verificar que no existan errores de sintaxis ni puertos privilegiados (`< 1024`) asignados al contenedor NGINX no-root.
  * Verificar que toda nueva variable añadida a los templates tenga un valor por defecto documentado en `charts/sap-b1-tenant/values.yaml`.