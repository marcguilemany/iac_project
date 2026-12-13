# AGENT.md — Arquitectura Multi-Tenant Reverse Proxy SAP Business One (RKE2 + Rancher)

## 1. Propósito del Repositorio
Este proyecto despliega y gestiona mediante **Infraestructura como Código (IaC)** y **GitOps** la plataforma centralizada de Reverse Proxy para **SAP Business One** sobre clústeres **RKE2**, orquestados desde **Rancher** con **Fleet** y **Gitea**.

El objetivo es consolidar la exposición externa de cada cliente en **1 única IP pública** (reduciendo el consumo de 3 IPs a 1 IP) con aislamiento estricto por *tenant*, alta disponibilidad (HA) y enrutamiento validado para SAP B1.

---
## 2. Convenciones para el Agente
* **Idioma:** Documentación, comentarios en YAML/Ansible y mensajes de commit en **español**.