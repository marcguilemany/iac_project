# Lanzador Web de Orquestación — Semaphore UI (`05-launcher-semaphore/`)

Este directorio despliega **Semaphore UI** en Docker sobre WSL2 para ejecutar de forma visual (con botones, inventarios y almacén de claves) los despliegues de **Fase 1 (OpenTofu/Terraform)** y **Fase 3 (Ansible)**, dejando la **Fase 4 (GitOps)** a **Rancher Fleet**.

## Contenido
- `Dockerfile`: extiende `semaphoreui/semaphore:latest` añadiendo `tofu` (OpenTofu + alias `terraform`), `ansible-playbook`, `kubectl`, `jq` y `openssh-client`.
- `docker-compose.yml`: levanta Semaphore UI en `http://localhost:3000` con base de datos embebida **SQLite** persistida en `./data/`, el repositorio montado en `/workspace/rke2-rancher-platform` y las claves SSH del host en modo solo lectura.
- `.env.example`: variables de entorno configurables (usuario admin, contraseña y clave de cifrado).
- `init-project.sh`: inicializa o actualiza (de forma idempotente) mediante la API de Semaphore el proyecto `RKE2-Rancher-Platform`, su Key Store, inventario dinámico y las 5 plantillas de tareas (`Init & Validate`, `Plan`, `Apply`, `Destroy`, `Bootstrap`).
- `scripts/infra-{init,plan,apply,destroy}.sh`: wrappers ejecutados por las Task Templates de Fase 1.

---

## Arranque rápido

```bash
cd 05-launcher-semaphore
cp .env.example .env
# (Opcional) Edita .env para cambiar SEMAPHORE_ADMIN_PASSWORD y SEMAPHORE_ACCESS_KEY_ENCRYPTION

docker compose up -d --build
```

Accede a **http://localhost:3000** con el usuario configurado en `.env` (por defecto `admin` / `ChangeMeLab123!`).

---

## Soporte VirtualBox desde Semaphore (Wrapper SSH)

Como Semaphore UI se ejecuta dentro de un contenedor Docker Linux, no puede invocar directamente `VBoxManage.exe` de Windows. Para resolverlo, la imagen instala [vboxmanage-ssh-wrapper.sh](scripts/vboxmanage-ssh-wrapper.sh) en `/usr/local/bin/VBoxManage`, que delega cada llamada por SSH al host WSL2 o Windows.

### Configuración (modo recomendado: host WSL2)
1. **En tu host WSL2**, asegúrate de tener el symlink a VirtualBox y `sshd` activo con tu clave pública autorizada:
   ```bash
   sudo ln -sf '/mnt/c/Program Files/Oracle/VirtualBox/VBoxManage.exe' /usr/local/bin/VBoxManage
   sudo service ssh start
   cat ~/.ssh/id_ed25519.pub >> ~/.ssh/authorized_keys
   ```
   *(Si prefieres conectar directamente contra el **OpenSSH Server de Windows**, cambia `VBOX_SSH_TARGET_OS=windows` y `VBOX_SSH_REMOTE_BIN="C:\Program Files\Oracle\VirtualBox\VBoxManage.exe"` en `.env`.)*
2. **En `05-launcher-semaphore/.env`**, define tu usuario SSH y (si aplica) puerto/host:
   ```ini
   VBOX_SSH_HOST=host.docker.internal
   VBOX_SSH_PORT=22
   VBOX_SSH_USER=<tu_usuario_wsl2_o_windows>
   VBOX_SSH_TARGET_OS=wsl2
   VBOX_SSH_REMOTE_BIN=/usr/local/bin/VBoxManage
   ```
3. **Reconstruye y reinicia Semaphore UI**:
   ```bash
   cd 05-launcher-semaphore
   docker compose up -d --build
   ```
4. **Verificación rápida desde el contenedor**:
   ```bash
   docker exec rke2-semaphore-ui /usr/local/bin/VBoxManage --version
   ```

---

## Inicialización del proyecto `RKE2-Rancher-Platform`

### Opción A — Automática vía API
Una vez levantado Semaphore UI:

```bash
./05-launcher-semaphore/init-project.sh
```

### Opción B — Configuración manual en la interfaz web
1. Crea el proyecto **`RKE2-Rancher-Platform`**.
2. **Key Store:**
   - Añade tu clave SSH privada (`~/.ssh/id_ed25519`) para el usuario `devops`.
   - Añade credenciales de nube (por ejemplo, JSON de Service Account de GCP o credenciales de vCenter) como *Variable Group* o *Key Store* según el proveedor.
3. **Repositories:** apunta a `/workspace/rke2-rancher-platform` (rama `main`).
4. **Inventory:** crea un inventario de tipo **File** apuntando a `03-platform-rke2/inventory.ini` (generado dinámicamente por Fase 1).
5. **Task Templates (flujo `Init → Plan → Apply → Destroy`):**
   - **`01a - Infra: Init & Validate`**: ejecuta `05-launcher-semaphore/scripts/infra-init.sh` (`tofu init && tofu validate`).
   - **`01b - Infra: Plan (Dry-Run)`**: ejecuta `05-launcher-semaphore/scripts/infra-plan.sh` (`tofu init && tofu validate && tofu plan -out=tfplan`).
   - **`01c - Infra: Apply (Aplica Plan)`**: ejecuta `05-launcher-semaphore/scripts/infra-apply.sh` (aplica el `tfplan` generado y corre `01-infra/scripts/generate-inventory.sh`).
   - **`01d - Infra: Destroy`**: ejecuta `05-launcher-semaphore/scripts/infra-destroy.sh` (`tofu destroy -auto-approve`).
   - **`03 - Platform: Bootstrap Rancher & RKE2`**: ejecuta `ansible-playbook -i 03-platform-rke2/inventory.ini 03-platform-rke2/site.yml`.
