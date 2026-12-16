# Guía Paso a Paso — Despliegue Rápido de Tenants / Pods NGINX (SAP B1)

Esta guía explica de forma sencilla cómo crear y gestionar clientes (*tenants*) como `seidor-argentina`, `mexico`, `colombia` o `chile` en menos de **1 minuto** desde **Semaphore UI**, tanto **todo en un clic** como **paso a paso por separado**.

---

## 0. Preparación Única (solo la primera vez)

### Paso 1 — Reconstruir Semaphore UI (añade `helm` y `openssl`)
Desde tu terminal en `05-launcher-semaphore`:
```bash
cd 05-launcher-semaphore
docker compose up -d --build
```

### Paso 2 — Cargar las 5 nuevas plantillas de Tenants en Semaphore UI
```bash
docker exec -it rke2-semaphore-ui bash 05-launcher-semaphore/init-project.sh
```
En Semaphore UI (`http://localhost:3001`) verás aparecer 5 plantillas nuevas:
- **`04a - Tenant: Crear Namespace y Secret TLS`**
- **`04b - Tenant: Generar Manifiesto GitOps (fleet.yaml)`**
- **`04c - Tenant: Desplegar / Actualizar Pod NGINX (Helm)`**
- **`04d - Tenant: Todo en Uno (Namespace + TLS + fleet.yaml + Pod)`**
- **`04e - Tenant: Eliminar Tenant (Pod + Namespace)`**

### Paso 3 — Guardar el `kubeconfig` de `rke2-prod-cluster`
1. Entra en **Rancher UI** (`https://rancher.192.168.56.110.sslip.io`) cuando `rke2-prod-cluster` esté en estado **`Active`**.
2. Entra en **`rke2-prod-cluster`** y haz clic en el icono de **Download KubeConfig** (arriba a la derecha).
3. Guarda el fichero descargado como:
   ```text
   03-platform-rke2/kubeconfigs/rke2-prod.yaml
   ```
   *(Está ignorado por `.gitignore`, nunca se sube a Git.)*

---

## 1. Opción Rápida — Crear un Tenant completo en 1 clic (`04d`)

Ideal para levantar `mexico`, `colombia`, `chile` o `seidor-argentina` en segundos sin tocar ficheros a mano.

1. En Semaphore UI pulsa **`04d - Tenant: Todo en Uno (Namespace + TLS + fleet.yaml + Pod)`** → **Run**.
2. Rellena el formulario:

| Campo | Ejemplo (`seidor-argentina` en lab) | Ejemplo (`mexico` en lab) |
| :--- | :--- | :--- |
| **Nombre del Tenant** | `seidor-argentina` | `mexico` |
| **Región / CPD** | `europa` | `usa` |
| **Hostname del servidor/proxy** | `sapproxy-argdemo` | `sapproxy-mexico` |
| **Dominio DNS** | `seidor.com.ar` | `seidor.com.mx` |
| **Dominios/IPs extra** *(opcional)* | `sapproxy-argdemo.argdemo.cloud,10.234.104.25` | *(vacío o los suyos)* |
| **VIP MetalLB en DMZ** | `192.168.56.201` *(lab: `.201`–`.250`)* | `192.168.56.202` |
| **IP Backend SAP HANA / SLD** | `10.234.104.2` | `10.255.96.11` |
| **IP Backend SAP Integración** | `10.234.104.3` | `10.255.96.12` |
| **Exponer puerto directo 50000** | `true` | `true` |
| **Activar interfaz LAN Multus** | `false` *(en VirtualBox)* / `true` *(en CPD)* | `false` |
| **Réplicas NGINX HA** | `2` | `2` |

3. Pulsa **Run**. Automáticamente hará:
   1. Crear el Namespace aislado `tenant-<nombre>` + Secret TLS autofirmado `<nombre>-tls`.
   2. Generar `04-product-workloads/tenants/<region>/<nombre>/fleet.yaml`.
   3. Validar y desplegar el Helm Chart `sap-b1-tenant` con 2 réplicas NGINX HA y mostrar los Pods + Service LoadBalancer listos.

---

## 2. Opción Modular — Ejecutar cada pieza por separado

Si prefieres controlar cada paso individualmente:

| Plantilla en Semaphore UI | Qué hace exactamente | Cuándo usarla |
| :--- | :--- | :--- |
| **`04a - Crear Namespace y Secret TLS`** | Crea `tenant-<nombre>` y `<nombre>-tls` (autofirmado o con tu `.crt`/`.key` real). | Cuando quieras cargar un certificado Wildcard real (`Wildcard_seidor2026.crt` / `.key`) o preparar solo el namespace. |
| **`04b - Generar Manifiesto GitOps`** | Crea/actualiza `tenants/<region>/<nombre>/fleet.yaml`. | Cuando quieras dejar el fichero listo en Git para Rancher Fleet sin desplegar todavía con Helm. |
| **`04c - Desplegar / Actualizar Pod NGINX`** | Ejecuta `helm upgrade --install` leyendo el `fleet.yaml` existente. | Cuando modifiques el `nginx.conf` del chart o el `fleet.yaml` de un cliente ya creado (ej. `seidor-argentina`) y quieras aplicar cambios sin caída. |
| **`04e - Eliminar Tenant`** | Ejecuta `helm uninstall` y opcionalmente borra `tenant-<nombre>`. | Para limpiar un escenario de pruebas en segundos. |

---

## 3. Dónde está la configuración real de NGINX del Pod

Toda la configuración que ejecuta el Pod NGINX vive en un único sitio (compartido por todos los tenants y parametrizado por cada `fleet.yaml`):

- **[04-product-workloads/charts/sap-b1-tenant/templates/configmap-nginx.yaml](../04-product-workloads/charts/sap-b1-tenant/templates/configmap-nginx.yaml)**
  - `b1c_proxy_common.conf` → montado en `/etc/nginx/b1c_proxy_common.conf`
  - `b1c_proxy_common_ext.conf` → montado en `/etc/nginx/b1c_proxy_common_ext.conf`
  - `nginx.conf` → montado en `/etc/nginx/nginx.conf` (puertos `80→8080`, `443→8444`, `8443→8443`, `50000→50000`)

Si modificas cualquier `location` en `configmap-nginx.yaml` y relanzas **`04c`** para un tenant, el `Deployment` detecta el cambio mediante `checksum/config` y recicla los Pods uno a uno (`maxUnavailable: 0`) sin cortar el servicio.

---

## 4. Verificación rápida de un Tenant desplegado

```bash
# Ver Pods, VIP y NetworkPolicy del tenant
kubectl --kubeconfig 03-platform-rke2/kubeconfigs/rke2-prod.yaml -n tenant-seidor-argentina get pods,svc,pdb,networkpolicy

# Ver logs de NGINX en tiempo real
kubectl --kubeconfig 03-platform-rke2/kubeconfigs/rke2-prod.yaml -n tenant-seidor-argentina logs -l app.kubernetes.io/instance=seidor-argentina -f

# Probar redirección HTTP 80 -> 443 contra la VIP
curl -I -H "Host: sapproxy-argdemo.seidor.com.ar" http://192.168.56.201
```
