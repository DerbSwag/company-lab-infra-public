# Comprehensive Security Audit Report

**Target Repository:** [`proxmox-k8s-infra`](https://github.com/DerbSwag/proxmox-k8s-infra)  
**Audit Reference Ref:** `master` (Commit `e90bef3`)  
**Audit Date:** 2026-09-17  
**Audit Type:** Static Code Analysis & Infrastructure Security Review (Read-only, Zero Live Probe)  
**Standard & Framework:** Cloudflare Security Review Framework / CIS Kubernetes & Linux Benchmark / MITRE ATT&CK for Containers  

---

## 1. Executive Summary (บทสรุปสำหรับผู้บริหาร)

การตรวจสอบความมั่นคงปลอดภัยทางไซเบอร์แบบครอบคลุม (Comprehensive Security Audit) สำหรับคลังโค้ด `proxmox-k8s-infra` ดำเนินการในรูปแบบ **Static Architecture & Configuration Review (Read-only)** โดยไม่มีการส่งทราฟฟิกหรือเจาะระบบไปยัง Production/Live infrastructure

### สรุปภาพรวมความเสี่ยง (Overall Security Posture)
โครงสร้างพื้นฐานนี้ถูกออกแบบขึ้นมาเพื่อใช้งานในลักษณะ Proxmox Virtual Environment ร่วมกับ Kubernetes (K3s), GitOps (ArgoCD), และระบบ Monitoring (Prometheus/Grafana/Zabbix) แม้ว่าจะมีการเพิ่มมาตรการ Hardening บางส่วนในภายหลัง (เช่น Audit logging และ K3s Secrets Encryption at Rest) แต่ยังคงพบ **ช่องโหว่ระดับวิกฤต (Critical) และระดับสูง (High) หลายประการ** ที่ส่งผลกระทบต่อทั้งคลัสเตอร์และเครื่องโฮสต์ Hypervisor โดยตรง

### สถิติข้อตรวจพบจำแนกตามความรุนแรง (Findings by Severity)

| Severity | Count | Primary Impact |
| :--- | :---: | :--- |
| 🔴 **Critical** | 4 | Hypervisor takeover, Remote Code Execution (RCE) on nodes, Secrets & topology leak in git history, Vault master key compromise |
| 🟠 **High** | 5 | Unauthenticated NodePort access to cluster metrics/dashboards, World-readable kubeconfig, Network isolation gaps, TLS disabled on Hypervisor API & Vault, Unsafe CI/CD supply chain |
| 🟡 **Medium** | 5 | Containers running as root, Insecure SNMP v2c ("REDACTED_COMMUNITY"), SSH MITM risk, ArgoCD untrusted auto-sync with `:latest` tags, Missing namespace ResourceQuotas |
| 🔵 **Low** | 2 | Missing `.gitignore` patterns, Ignored `.terraform.lock.hcl`, Leftover debug scripts |
| **Total** | **16** | |

---

## 2. Assessment Scope & Methodology (ขอบเขตและวิธีวิทยาการตรวจประเมิน)

การตรวจประเมินครอบคลุม 5 มิติหลักตามข้อกำหนด:
1. **Source Code, Hardcoded Secrets & Credentials:** ตรวจสอบรหัสผ่าน, API tokens, Unseal keys, Database credentials ทั้งใน source code, configuration files, และ template files
2. **Infrastructure as Code & Automation:** ตรวจสอบ Terraform (`terraform/`), Ansible (`ansible/`), Docker Compose (`docker/`), Kubernetes manifests (`k8s/`), และ Helm charts (`helm/`)
3. **Network, TLS/SSL & Isolation:** ตรวจสอบ NetworkPolicies, NodePort bindings, Ingress/Egress controls, TLS termination, และการตั้งค่าโปรโตคอลความปลอดภัย
4. **Permissions & Least Privilege:** ตรวจสอบ RBAC, ServiceAccounts, Container SecurityContexts, Sudoers permissions, และ OS file permissions
5. **Git Commit History Analysis:** ขุดค้นประวัติ Git ย้อนหลังตั้งแต่ commit แรก (`cf42234`) จนถึงปัจจุบัน เพื่อระบุข้อมูลความลับหรือข้อมูลเครือข่ายภายในที่เคยหลุดเข้าสู่ Version Control

---

## 3. Summary Matrix of Findings (ตารางสรุปข้อตรวจพบ)

| ID | Title | Severity | Category | Target Component |
| :--- | :--- | :---: | :--- | :--- |
| **SEC-CRIT-01** | Plaintext Credentials, Default Passwords & Real Topology Leaked in Git History | 🔴 Critical | Information Leak | Git Commits (`cf42234`, `e9ae866`) |
| **SEC-CRIT-02** | Hypervisor Host Compromise via Shared SSH Key & NOPASSWD Sudo | 🔴 Critical | PrivEsc / Lateral Movement | `scripts/k3s-backup.sh` |
| **SEC-CRIT-03** | Remote Code Execution (RCE) via Unauthenticated Zabbix Agent with Remote Commands Enabled | 🔴 Critical | Remote Code Execution | `ansible/playbook-zabbix-agent.yaml` |
| **SEC-CRIT-04** | Vault Compromise: Single Key Share, Plaintext HTTP Auto-Unseal & Exposed Root Token | 🔴 Critical | Cryptography / Secret Mgmt | `scripts/bootstrap-vault.sh`, `k8s/vault/` |
| **SEC-HIGH-01** | Plaintext Default Passwords & NodePort Exposure of Sensitive Management UIs | 🟠 High | Broken Authentication | `helm/kube-prometheus-stack/`, `helm/zabbix/` |
| **SEC-HIGH-02** | World-Readable Cluster Admin Kubeconfig Permissions (`0644`) | 🟠 High | Privilege Escalation | `ansible/playbook-k3s.yaml` |
| **SEC-HIGH-03** | Missing Network Isolation: No Default Deny for Critical Namespaces (`vault`, `default`) | 🟠 High | Network Security | `k8s/network-policies/` |
| **SEC-HIGH-04** | Proxmox Provider TLS Certificate Verification Disabled (`insecure = true`) | 🟠 High | Transport Security | `terraform/main.tf` |
| **SEC-HIGH-05** | Insecure CI/CD Pipeline: Unverified Binary Downloads & Lack of Secret Scanning | 🟠 High | Supply Chain Security | `.github/workflows/validate.yml` |
| **SEC-MED-01** | Workload Security Context Omissions (Containers Running as Root UID 0) | 🟡 Medium | Workload Hardening | `k8s/`, `helm/` |
| **SEC-MED-02** | Hardcoded Weak SNMP v2c Community String (`public`) | 🟡 Medium | Insecure Protocol | `scripts/zabbix-readd-hosts.sh`, `scripts/fix-zabbix-problems.py` |
| **SEC-MED-03** | Ansible SSH Host Key Verification Disabled (`host_key_checking = False`) | 🟡 Medium | Transport Security | `ansible/ansible.cfg`, `scripts/k3s-backup.sh` |
| **SEC-MED-04** | ArgoCD Unrestricted AppProject & Automated Deployment of Mutable `:latest` Images | 🟡 Medium | GitOps / Integrity | `argocd/apps/applications.yaml` |
| **SEC-MED-05** | Missing ResourceQuotas, LimitRanges, and Pod Disruption Budgets | 🟡 Medium | Availability / DoS | `k8s/namespaces/namespaces.yaml` |
| **SEC-LOW-01** | Incomplete `.gitignore` and Excluded Terraform Provider Lockfile | 🔵 Low | Configuration Hygiene | `.gitignore` |
| **SEC-LOW-02** | Leftover Temporary Debug Scripts and Cluster Runtime Metadata in Repo | 🔵 Low | Information Disclosure | `scripts/_dns_tmp.sh`, `k8s/namespaces/` |

---

## 4. Detailed Findings (รายละเอียดข้อตรวจพบ)

---

### [SEC-CRIT-01] Plaintext Credentials, Default Passwords & Real Topology Leaked in Git History

- **Severity:** 🔴 Critical
- **CVSS v3.1:** 9.8 (CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H)
- **Category:** Sensitive Data Exposure / Git History Leak
- **File & Line Numbers:**
  - Commit [`cf42234bc905c87fb6acbebd0891c2ea088034da`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra) (Initial Commit)
  - Commit [`e9ae8660fd194600a9a939f8c6abf8cf4355bbb6`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra) (`scripts/fix-zabbix-problems.py`, `scripts/zabbix-readd-hosts.sh`)
  - Commit [`10dd5eea5e64731f7bc51da8b32fe5e22560dbce`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra) / [`f33c3c9525f22a536df5408136eb521e8025f58e`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra)

#### Description & Evidence
การตรวจสอบประวัติ Git commit ย้อนหลังพบว่า ใน commit แรก `cf42234` มีการ commit ไฟล์ที่บรรจุความลับและข้อมูลโครงสร้างระบบจริงแบบ Plaintext:
1. `scripts/fix-zabbix-problems.py`, `scripts/suppress-noise-triggers.py`, `scripts/zabbix-check.py` บรรจุ Credential ของระบบ Zabbix:
   ```python
   token = api("user.login", {"username": "REDACTED_USER", "password": "REDACTED_PASSWORD"})
   ```
2. `scripts/zabbix-readd-hosts.sh` บรรจุโครงสร้าง IP จริงและชื่อเครื่องจริงขององค์กร:
   - Hypervisor hosts: `pve01` (`192.0.2.1`), `pve02` (`192.0.2.2`), Proxmox UI (`https://192.0.2.95:8006`)
   - Windows Servers: `SRV-FILE` (`203.0.113.10`), `SRV-APP01` (`203.0.113.23`), `SRV-ERP` (`198.51.100.9`), `SRV-PLAN` (`198.51.100.11`), `SRV-HR` (`198.51.100.13`)
   - CCTV Cameras: `CCTV-01` (`203.0.113.9`), `CCTV-03` (`198.51.100.139`)
   - Internal DNS Zone: `lab.local` และ reverse lookup zone `101.168.192.in-addr.arpa`
3. แม้ว่าใน commit `e9ae866` และ `f33c3c9` จะมีการแก้โค้ดใน Working Directory เป็น RFC 5737 documentation IPs (`192.0.2.x`, `198.51.100.x`) แต่ **Git History ยังคงเก็บข้อมูลจริงและ Password ไว้อย่างครบถ้วน** บน Public GitHub

#### Threat & Impact
ผู้ไม่ประสงค์ดีที่เข้าถึง Public GitHub Repository สามารถ Clone และเรียกดู `git log -p cf42234` เพื่อเก็บข้อมูลแผนผังเครือข่ายภายใน (Reconnaissance), ชื่อเซิร์ฟเวอร์ระบบบัญชี/HR/ERP และรหัสผ่านเริ่มต้น สำหรับนำไปใช้โจมตีแบบเจาะจงเป้าหมาย (Targeted Attack / Lateral Movement)

#### Remediation Steps
1. **Rotate Credentials ทันที:** เปลี่ยนรหัสผ่าน Zabbix Admin, Proxmox Root, Database Passwords และ SSH keys ทั้งหมดที่เคยถูกใช้งาน
2. **Purge Git History:** ใช้เครื่องมือ `git-filter-repo` หรือ `BFG Repo-Cleaner` ลบประวัติ commit ที่มีข้อมูลหลุดออกจาก Git tree ทั้งหมดอย่างถาวร:
   ```bash
   git filter-repo --replace-text <(echo 'zabbix==>REDACTED')
   ```
   หรือสร้าง Fresh Repository ใหม่โดยไม่นำเอา Git history เดิมที่มี sensitive data ขึ้นไป
3. **ติดตั้ง Secret Scanner ใน CI:** บังคับใช้ `gitleaks` หรือ `trufflehog` ใน pre-commit hook และ GitHub Actions เพื่อบล็อกไม่ให้ commit ความลับขึ้นไปอีกในอนาคต

---

### [SEC-CRIT-02] Hypervisor Host Compromise via Shared SSH Key & NOPASSWD Sudo

- **Severity:** 🔴 Critical
- **CVSS v3.1:** 9.9 (CVSS:3.1/AV:L/AC:L/PR:L/UI:N/S:C/C:H/I:H/A:H)
- **Category:** Virtualization Boundary Violation / Privilege Escalation
- **File & Line Numbers:**
  - [`scripts/k3s-backup.sh#L4`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/scripts/k3s-backup.sh#L4)
  - [`scripts/k3s-backup.sh#L17-L23`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/scripts/k3s-backup.sh#L17-L23)

#### Description & Evidence
ในสคริปต์สำรองข้อมูล [`scripts/k3s-backup.sh`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/scripts/k3s-backup.sh):
```bash
# Line 4:
# Local root-only reads use `sudo -n` (master has NOPASSWD; workers have a scoped rule).
# Line 17:
DEST_HOST=admin@192.0.2.1          # hypervisor-01 (separate disk from the k8s VMs)
# Line 21-23:
SSHKEY=/home/devops/.ssh/id_ed25519    # devops key (has access to hypervisor-01 + workers)
SSH="ssh -i $SSHKEY -o ConnectTimeout=8 -o StrictHostKeyChecking=no"
SCP="scp -i $SSHKEY -o ConnectTimeout=8 -o StrictHostKeyChecking=no"
```
สคริปต์นี้ระบุว่าผู้ใช้ `devops` บน VM master node มีสิทธิ์ `sudo NOPASSWD` และที่สำคัญคือ **ใช้ Private Key เดียวกัน (`/home/devops/.ssh/id_ed25519`) ในการล็อกอินระดับ Admin เข้าเครื่อง Proxmox Hypervisor (`admin@192.0.2.1`)**

#### Threat & Impact
เกิดการทำลาย **Trust Boundary** ระหว่าง Guest VM และ Physical Hypervisor โดยสิ้นเชิง:
หากผู้โจมตีเจาะระบบเข้ามายัง Pod ใดๆ บนคลัสเตอร์และทำ Container Escape หรือยึดบัญชี `devops` บน Master Node ได้ ผู้โจมตีสามารถดึง SSH Key `/home/devops/.ssh/id_ed25519` แล้ว SSH ทะลุออกไปยังเครื่อง Proxmox Hypervisor ได้ทันที ส่งผลให้ผู้โจมตีสามารถควบคุมเซิร์ฟเวอร์กายภาพทั้งหมด เข้าถึงดิสก์ของทุก VM (รวมถึง VM ฝั่ง Windows/ERP/HR) และทำลายระบบสำรองข้อมูลทั้งหมด

#### Remediation Steps
1. **แยกสิทธิ์ SSH Key อย่างเด็ดขาด:** ห้ามนำ Private Key ที่มีสิทธิ์เข้าถึง Hypervisor มาเก็บไว้บน Guest VM
2. **เปลี่ยนสถาปัตยกรรมการ Backup เป็นแบบ Pull:** ให้เครื่อง Hypervisor (หรือเซิร์ฟเวอร์ Backup แยกต่างหาก) เป็นผู้ดึงข้อมูลสำรองจาก Kubernetes VM ผ่าน Read-Only API หรือ Scoped Agent โดยที่ VM ไม่มีสิทธิ์เชื่อมต่อกลับมายัง Hypervisor
3. **ยกเลิก `NOPASSWD: ALL`:** จำกัดคำสั่ง sudo ของผู้ใช้ `devops` ให้เฉพาะเจาะจงเท่าที่จำเป็น และบังคับใส่รหัสผ่าน

---

### [SEC-CRIT-03] Remote Code Execution (RCE) via Unauthenticated Zabbix Agent with Remote Commands Enabled

- **Severity:** 🔴 Critical
- **CVSS v3.1:** 9.8 (CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H)
- **Category:** Remote Code Execution / Host Hardening
- **File & Line Numbers:**
  - [`ansible/playbook-zabbix-agent.yaml#L7`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/ansible/playbook-zabbix-agent.yaml#L7)
  - [`ansible/playbook-zabbix-agent.yaml#L30-L33`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/ansible/playbook-zabbix-agent.yaml#L30-L33)

#### Description & Evidence
ใน Playbook ติดตั้ง Zabbix Agent บนโหนด Kubernetes:
```yaml
# Line 7:
    zabbix_agent_allow: "192.0.2.10,<POD_CIDR>"
# Line 30-33:
          Server={{ zabbix_agent_allow }}
          ServerActive={{ zabbix_server_active }}
          Hostname={{ inventory_hostname }}
          EnableRemoteCommands=1
```
1. เปิดการทำงานของ `EnableRemoteCommands=1` บน Zabbix Agent
2. อนุญาตให้ `<POD_CIDR>` เชื่อมต่อเข้ามายัง Agent บนพอร์ต `10050`
3. ไม่มีการกำหนดค่าการเข้ารหัส TLS หรือ Pre-Shared Key (PSK) ในการสื่อสาร

#### Threat & Impact
พารามิเตอร์ `EnableRemoteCommands=1` อนุญาตให้ Zabbix Server ส่งคำสั่งเชลล์ไปรันบนเครื่อง Agent ได้โดยตรง เมื่อรวมกับการที่ระบบไม่ได้เปิดใช้ TLS/PSK และเปิดรับการเชื่อมต่อจาก `<POD_CIDR>` หมายความว่า Pod ใดๆ ในคลัสเตอร์ที่ถูกบุกรุก หรือผู้โจมตีที่สามารถส่ง TCP packet ไปยังพอร์ต 10050 ของเครื่อง Master/Worker สามารถสั่ง Execute คำสั่งเชลล์บนระบบปฏิบัติการของโหนด Kubernetes ได้ทันที

#### Remediation Steps
1. **ปิด Remote Commands:** แก้ไข configuration ให้เป็น `EnableRemoteCommands=0` (ปิดการรับคำสั่งรีโมททั้งหมด)
2. **เปิดใช้ TLS/PSK Encryption:** บังคับให้การสื่อสารระหว่าง Zabbix Server และ Agent ต้องมี TLS Certificate หรือ PSK กำกับเสมอ
3. **ตัด `<POD_CIDR>` ออกจาก Server allowlist:** อนุญาตเฉพาะ IP เดี่ยวของ Zabbix Server เท่านั้น

---

### [SEC-CRIT-04] Vault Compromise: Single Key Share, Plaintext HTTP Auto-Unseal & Exposed Root Token

- **Severity:** 🔴 Critical
- **CVSS v3.1:** 9.1 (CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:N)
- **Category:** Cryptography & Secrets Management
- **File & Line Numbers:**
  - [`scripts/bootstrap-vault.sh#L21`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/scripts/bootstrap-vault.sh#L21)
  - [`scripts/bootstrap-vault.sh#L36-L37`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/scripts/bootstrap-vault.sh#L36-L37)
  - [`scripts/bootstrap-vault.sh#L41-L44`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/scripts/bootstrap-vault.sh#L41-L44)
  - [`helm/vault/values.yaml#L19`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/helm/vault/values.yaml#L19)
  - [`k8s/vault/auto-unseal-cronjob.yaml#L41-L47`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/k8s/vault/auto-unseal-cronjob.yaml#L41-L47)

#### Description & Evidence
ระบบจัดการความลับ HashiCorp Vault มีจุดบกพร่องทางสถาปัตยกรรมความปลอดภัยขั้นรุนแรงหลายชั้น:
1. **Shamir's Secret Sharing ถูกทำลาย:** ใน `bootstrap-vault.sh` บรรทัด 21 ใช้คำสั่ง:
   ```bash
   kx vault operator init -key-shares=1 -key-threshold=1 -format=json > "$KEYS_FILE"
   ```
   ทำให้ Vault มี Unseal Key เพียงชุดเดียว ส่งผลให้หากคีย์นี้รั่วไหล ระบบความลับทั้งหมดจะถูกถอดรหัสได้ทันที
2. **ปิดการเข้ารหัส TLS:** ใน `helm/vault/values.yaml` บรรทัด 19 ตั้งค่า `tls_disable = 1` ทำให้ API ทำงานผ่าน HTTP ธรรมดา
3. **Auto-Unseal ส่ง Plaintext Key ทุก 2 นาที:** ใน `auto-unseal-cronjob.yaml` มีการรัน CronJob ทุก 2 นาที โดยอ่าน Unseal Key จาก Plaintext K8s Secret และส่งผ่าน HTTP ไปยัง `http://vault.vault.svc:8200`
4. **ปิด JWT Issuer Validation:** ใน `bootstrap-vault.sh` บรรทัด 41 ตั้งค่า `disable_iss_validation=true`
5. **Root Token หลุดใน Process List:** ใน `bootstrap-vault.sh` บรรทัด 37 ส่ง `export VAULT_TOKEN="..."` เข้าไปใน command string ของ `kubectl exec` ซึ่งปรากฏใน process table (`/proc/$PID/cmdline`)

#### Threat & Impact
ความลับทั้งหมดขององค์กรที่เก็บใน Vault (รวมถึงรหัสผ่าน Database, API keys) ตกอยู่ในความเสี่ยงสูงสุด ผู้โจมตีที่ดักฟังทราฟฟิกในเครือข่าย หรือเข้าถึง Kubernetes Secret ใน namespace `vault` สามารถนำ Unseal key ไปถอดรหัส Vault datastore ได้โดยตรง

#### Remediation Steps
1. **เปิดใช้ TLS บน Vault:** ตั้งค่า `tls_disable = 0` และติดตั้งใบรับรอง TLS ให้กับ Vault listener
2. **ปรับปรุง Unseal Mechanism:** เลิกใช้ Plaintext Secret ในการ Unseal ให้เปลี่ยนไปใช้ Cloud KMS (AWS/GCP/Azure) หรือ Transit Auto-unseal จาก Vault คลัสเตอร์ภายนอก
3. **เปิด Issuer Validation:** แก้ไขเป็น `disable_iss_validation=false`
4. **แบ่ง Key Shares:** กำหนด Key shares อย่างน้อย 5 ชุด และ Threshold 3 ชุด ตามมาตรฐานความปลอดภัย

---

### [SEC-HIGH-01] Plaintext Default Passwords & NodePort Exposure of Sensitive Management UIs

- **Severity:** 🟠 High
- **CVSS v3.1:** 8.2 (CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:L/A:N)
- **Category:** Broken Authentication / Security Misconfiguration
- **File & Line Numbers:**
  - [`helm/kube-prometheus-stack/values.yaml#L65-L66`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/helm/kube-prometheus-stack/values.yaml#L65-L66) (Alertmanager NodePort 31093)
  - [`helm/kube-prometheus-stack/values.yaml#L73-L76`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/helm/kube-prometheus-stack/values.yaml#L73-L76) (Grafana adminPassword: `CHANGE_ME`, NodePort 31000)
  - [`helm/kube-prometheus-stack/values.yaml#L92-L93`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/helm/kube-prometheus-stack/values.yaml#L92-L93) (Prometheus NodePort 31090)
  - [`helm/zabbix/values.yaml#L21-L23`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/helm/zabbix/values.yaml#L21-L23) (Zabbix Web NodePort 30080)
  - [`docker/linux-lab-monitoring/docker-compose.yml#L25`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/docker/linux-lab-monitoring/docker-compose.yml#L25) (`GF_SECURITY_ADMIN_PASSWORD=CHANGE_ME`)
  - [`docs/secret-rotation-plan.md#L20-L22`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/docs/secret-rotation-plan.md#L20-L22)

#### Description & Evidence
1. Grafana ถูกกำหนดค่ารหัสผ่านเริ่มต้นเป็นค่าคงที่ `CHANGE_ME` ใน `helm/kube-prometheus-stack/values.yaml` และเปิดให้บริการผ่าน NodePort `31000`
2. Prometheus Web/API (NodePort `31090`) และ Alertmanager (NodePort `31093`) ถูกเปิดออกสู่ภายนอกโหนดโดย **ไม่มีการตั้ง Authentication หรือรหัสผ่านใดๆ**
3. Zabbix Web Interface เปิดออกสู่โหนดผ่าน NodePort `30080` แบบ HTTP ธรรมดา (ไม่มี TLS)
4. เอกสาร [`docs/secret-rotation-plan.md`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/docs/secret-rotation-plan.md) แนะนำให้แอดมินแก้ไขรหัสผ่านใหม่ลงใน Git ตรงๆ ด้วย `sed -i`

#### Threat & Impact
ใครก็ตามในเครือข่ายสามารถเปิดหน้าเว็บ Grafana และล็อกอินด้วยสิทธิ์ Admin (`admin` / `CHANGE_ME`) สามารถเข้าถึง Prometheus เพื่อดึง Metric และค่า Configuration ภายในทั้งหมด หรือเข้าถึง Alertmanager เพื่อสั่ง Silence การแจ้งเตือนภัยคุกคามทางไซเบอร์ได้

#### Remediation Steps
1. **ยกเลิก NodePort สำหรับ Management Tools:** เปลี่ยน Service type เป็น `ClusterIP` แล้วให้เข้าถึงผ่าน Ingress Controller ที่บังคับใช้ TLS ร่วมกับระบบยืนยันตัวตนกลาง (OAuth2-Proxy / OIDC)
2. **นำ Secret ออกจาก Helm Values:** อ้างอิงรหัสผ่าน Grafana จาก Kubernetes Secret (`adminPasswordSecret`)
3. **เปิดใช้ Basic Auth หรือ mTLS บน Prometheus / Alertmanager**

---

### [SEC-HIGH-02] World-Readable Cluster Admin Kubeconfig Permissions (`0644`)

- **Severity:** 🟠 High
- **CVSS v3.1:** 7.8 (CVSS:3.1/AV:L/AC:L/PR:L/UI:N/S:U/C:H/I:H/A:H)
- **Category:** Excessive File Permissions / Privilege Escalation
- **File & Line Numbers:**
  - [`ansible/playbook-k3s.yaml#L46`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/ansible/playbook-k3s.yaml#L46)

#### Description & Evidence
ใน `ansible/playbook-k3s.yaml` บรรทัด 46:
```bash
curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION={{ k3s_version }} sh -s - server \
  --disable traefik \
  --write-kubeconfig-mode 644
```
อาร์กิวเมนต์ `--write-kubeconfig-mode 644` สั่งให้ K3s สร้างไฟล์ `/etc/rancher/k3s/k3s.yaml` ด้วยสิทธิ์อนุญาตแบบ World-Readable (`-rw-r--r--`)

#### Threat & Impact
ไฟล์ `/etc/rancher/k3s/k3s.yaml` บรรจุ Client Certificate และ Private Key ของกลุ่ม `system:masters` ซึ่งมีสิทธิ์สูงสุดระดับ `cluster-admin` การเปิดสิทธิ์ `644` ทำให้ผู้ใช้ระดับต่ำ (Unprivileged User) หรือ Service/Daemon ใดๆ ที่ทำงานอยู่บนโหนด Master สามารถอ่านไฟล์นี้ และยึดการควบคุมคลัสเตอร์ Kubernetes ได้ทั้งหมดโดยไม่ต้องผ่านการใส่รหัสผ่าน sudo

#### Remediation Steps
1. นำแฟล็ก `--write-kubeconfig-mode 644` ออก และปรับปรุงสิทธิ์ของไฟล์ให้เป็น `0600` เป็นเจ้าของโดย `root:root`:
   ```bash
   sudo chmod 600 /etc/rancher/k3s/k3s.yaml
   sudo chown root:root /etc/rancher/k3s/k3s.yaml
   ```
2. หากต้องการให้ผู้ใช้ทั่วไปรัน `kubectl` ให้สร้าง Kubeconfig แยกเฉพาะบุคคลพร้อมผูก Scoped RBAC Role แทนการแชร์ไฟล์ master config

---

### [SEC-HIGH-03] Missing Network Isolation: No Default Deny for Critical Namespaces (`vault`, `default`)

- **Severity:** 🟠 High
- **CVSS v3.1:** 7.5 (CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:C/C:H/I:N/A:N)
- **Category:** Network Security & Micro-segmentation
- **File & Line Numbers:**
  - [`k8s/network-policies/policies.yaml#L1-L103`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/k8s/network-policies/policies.yaml#L1-L103)
  - [`k8s/network-policies/egress-policies.yaml#L1-L254`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/k8s/network-policies/egress-policies.yaml#L1-L254)

#### Description & Evidence
1. ใน [`k8s/network-policies/policies.yaml`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/k8s/network-policies/policies.yaml) มีการสร้าง `default-deny-ingress` เฉพาะใน namespace `monitoring`, `zabbix`, และ `infra` แต่ **ไม่มี Default Deny Ingress สำหรับ namespace `vault` และ `default`**
2. ใน [`k8s/network-policies/egress-policies.yaml`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/k8s/network-policies/egress-policies.yaml) **ไม่มี Egress NetworkPolicy สำหรับ namespace `vault` และ `argocd` เลย** ทำให้ Pod ใน namespace เหล่านี้สามารถส่งข้อมูลออกไปยังภายนอกหรือเครือข่ายย่อยอื่นๆ ได้อย่างไร้การควบคุม
3. ใน `allow-egress-monitoring` มีการอนุญาต Egress พอร์ต 443 ไปยัง `0.0.0.0/0` แบบเปิดกว้าง

#### Threat & Impact
หาก Pod ธรรมดาในคลัสเตอร์ถูกโจมตี ผู้โจมตีสามารถสแกนและเชื่อมต่อตรงไปยัง HashiCorp Vault ใน namespace `vault` บนพอร์ต 8200 ได้ทันทีเนื่องจากไม่มี Ingress rule สกัดกั้น และหาก Pod ใน Vault ถูกบุกรุก ผู้โจมตีสามารถ Exfiltrate ความลับออกสู่อินเทอร์เน็ตได้โดยไม่มี Egress filtering

#### Remediation Steps
1. สร้าง **Default Deny ทั้ง Ingress และ Egress** ให้กับทุก Namespace โดยไม่มีข้อยกเว้น:
   ```yaml
   apiVersion: networking.k8s.io/v1
   kind: NetworkPolicy
   metadata:
     name: default-deny-all
     namespace: vault
   spec:
     podSelector: {}
     policyTypes:
       - Ingress
       - Egress
   ```
2. กำหนด NetworkPolicy แบบ Whitelist เจาะจงเฉพาะคู่ Service ที่จำเป็นต้องคุยกันเท่านั้น (เช่น FastAPI ใน `default` คุยกับ Vault พอร์ต 8200)

---

### [SEC-HIGH-04] Proxmox Provider TLS Certificate Verification Disabled (`insecure = true`)

- **Severity:** 🟠 High
- **CVSS v3.1:** 7.4 (CVSS:3.1/AV:A/AC:H/PR:N/UI:N/S:U/C:H/I:H/A:N)
- **Category:** Transport Security / MITM Vulnerability
- **File & Line Numbers:**
  - [`terraform/main.tf#L14`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/terraform/main.tf#L14)
  - [`terraform/variables.tf#L5-L11`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/terraform/variables.tf#L5-L11)

#### Description & Evidence
ใน `terraform/main.tf` บรรทัด 14:
```hcl
provider "proxmox" {
  endpoint = var.proxmox_url
  username = var.proxmox_user
  password = var.proxmox_password
  insecure = true
}
```
Terraform Proxmox Provider ถูกตั้งค่า `insecure = true` พร้อมทั้งระบุ default user เป็น `root@pam` ใน `variables.tf`

#### Threat & Impact
การปิดการตรวจสอบความถูกต้องของใบรับรอง TLS (`insecure = true`) เปิดช่องให้ผู้โจมตีที่อยู่ในเครือข่าย LAN เดียวกันสามารถทำ Man-in-the-Middle (MITM) ดักจับ Credential ระดับ `root@pam` ขณะรัน `terraform plan/apply` รวมถึงสามารถปลอมแปลงการส่งข้อมูลคอนฟิก VM ดิสก์อิมเมจ และการฉีดคีย์ SSH เข้าเครื่องเป้าหมายได้

#### Remediation Steps
1. ติดตั้งใบรับรอง SSL/TLS ที่ถูกต้องบน Proxmox VE (เช่น Let's Encrypt หรือ Internal CA)
2. แก้ไข `insecure = false` ใน Terraform configuration
3. เปลี่ยนจากการใช้รหัสผ่าน `root@pam` ไปใช้ **Proxmox API Token** ที่จำกัดสิทธิ์เฉพาะการจัดการ VM (`PVEVMAdmin`) แทนสิทธิ์ระดับ Full Root

---

### [SEC-HIGH-05] Insecure CI/CD Pipeline: Unverified Binary Downloads & Lack of Secret Scanning

- **Severity:** 🟠 High
- **CVSS v3.1:** 7.5 (CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:N/I:H/A:N)
- **Category:** CI/CD & Supply Chain Security
- **File & Line Numbers:**
  - [`.github/workflows/validate.yml#L21`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/.github/workflows/validate.yml#L21)
  - [`.github/workflows/validate.yml#L35-L36`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/.github/workflows/validate.yml#L35-L36)

#### Description & Evidence
ใน GitHub Actions workflow `.github/workflows/validate.yml`:
1. บรรทัด 35-36 มีการดาวน์โหลดไบนารีผ่าน `curl` และแตกไฟล์เข้า `/usr/local/bin` โดยตรง โดย **ไม่มีการตรวจสอบ Checksum หรือ GPG Signature**:
   ```bash
   curl -sL https://github.com/yannh/kubeconform/releases/download/v0.6.6/kubeconform-linux-amd64.tar.gz | \
     tar xz -C /usr/local/bin
   ```
2. บรรทัด 21: `pip install yamllint` ไม่มีการ Lock version หรือระบุ hash
3. ไม่มี Step สำหรับตรวจจับ Hardcoded Secrets หรือ SAST scanning ใน Pipeline
4. ไม่มีการจำกัดสิทธิ์ `permissions: read-all` ทำให้ Runner ได้รับ default write token permissions

#### Threat & Impact
หาก URL ต้นทางหรือ Release Asset บน GitHub ถูกบุกรุก/สับเปลี่ยน (Supply Chain Poisoning) ไคเนติกโค้ดอันตรายจะถูกนำไปรันบน CI runner ทันที นอกจากนี้ การขาดกระบวนการสแกน Secret อัตโนมัติเป็นสาเหตุหลักที่ทำให้ Secrets หลุดเข้า Git History มาตั้งแต่อดีต

#### Remediation Steps
1. ตรวจสอบ SHA256 Checksum ของไบนารีที่ดาวน์โหลดเสมอก่อนแตกไฟล์
2. ระบุ `permissions: contents: read` ที่ระดับบนสุดของ Workflow
3. เพิ่ม Action สำหรับสแกน Secret เช่น `gitleaks/gitleaks-action` ใน Pipeline

---

### [SEC-MED-01] Workload Security Context Omissions (Containers Running as Root UID 0)

- **Severity:** 🟡 Medium
- **CVSS v3.1:** 6.5 (CVSS:3.1/AV:L/AC:L/PR:L/UI:N/S:C/C:L/I:L/A:L)
- **Category:** Container Security / Privilege Escalation
- **File & Line Numbers:**
  - [`k8s/dns/bind9/deployment.yaml#L18-L43`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/k8s/dns/bind9/deployment.yaml#L18-L43)
  - [`helm/fastapi/templates/deployment.yaml#L17-L30`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/helm/fastapi/templates/deployment.yaml#L17-L30)
  - [`k8s/lab-nginx-gitops/deployment.yaml#L16-L21`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/k8s/lab-nginx-gitops/deployment.yaml#L16-L21)
  - [`k8s/vault/auto-unseal-cronjob.yaml#L34-L58`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/k8s/vault/auto-unseal-cronjob.yaml#L34-L58)

#### Description & Evidence
Workloads หลักในคลัสเตอร์ (BIND9 DNS, FastAPI, Nginx, และ Vault Auto-unseal CronJob) ไม่มีการกำหนดค่า `securityContext`:
1. ไม่ได้กำหนด `runAsNonRoot: true` ทำให้โปรเซสภายในคอนเทนเนอร์ทำงานด้วยสิทธิ์ Root (UID 0)
2. ไม่ได้กำหนด `allowPrivilegeEscalation: false`
3. ไม่ได้กำหนด `readOnlyRootFilesystem: true`
4. ไม่ได้สั่ง `capabilities: drop: ["ALL"]`
5. ServiceAccount tokens ถูกเมานต์เข้าไปในคอนเทนเนอร์โดยอัตโนมัติ (`automountServiceAccountToken` ไม่ได้ถูกปิดเป็น `false`)

#### Threat & Impact
หากแอปพลิเคชัน (เช่น BIND9 หรือ FastAPI) มีช่องโหว่ประเภท Remote Code Execution ผู้โจมตีจะได้สิทธิ์ root ในคอนเทนเนอร์ สามารถติดตั้งเครื่องมือเจาะระบบเพิ่มเติม แก้ไขไฟล์ระบบ หรือเข้าถึง K8s ServiceAccount token เพื่อนำไปสำรวจ Kubernetes API ต่อไป

#### Remediation Steps
กำหนด SecurityContext ตามมาตรฐาน **CIS Kubernetes Benchmark / Restricted Pod Security Standard**:
```yaml
securityContext:
  runAsNonRoot: true
  runAsUser: 10001
  allowPrivilegeEscalation: false
  readOnlyRootFilesystem: true
  capabilities:
    drop:
      - ALL
automountServiceAccountToken: false
```

---

### [SEC-MED-02] Hardcoded Weak SNMP v2c Community String (`public`)

- **Severity:** 🟡 Medium
- **CVSS v3.1:** 5.3 (CVSS:3.1/AV:A/AC:L/PR:N/UI:N/S:U/C:L/I:L/A:N)
- **Category:** Insecure Management Protocol
- **File & Line Numbers:**
  - [`scripts/zabbix-readd-hosts.sh#L36`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/scripts/zabbix-readd-hosts.sh#L36)
  - [`scripts/fix-zabbix-problems.py#L38-L41`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/scripts/fix-zabbix-problems.py#L38-L41)

#### Description & Evidence
ในสคริปต์ `zabbix-readd-hosts.sh` บรรทัด 36 และ `fix-zabbix-problems.py` บรรทัด 38-41 มีการกำหนดค่า Macro ของระบบ Zabbix `{$SNMP_COMMUNITY}` ให้มีค่าเป็นค่าเริ่มต้นสาธารณะคือ `"REDACTED_COMMUNITY"` สำหรับใช้ดึงข้อมูลอุปกรณ์กล้องวงจรปิด (CCTV/Camera) ผ่านโพรโทคอล SNMP v2c

#### Threat & Impact
SNMP v2c ส่งข้อมูล Community String เป็น Plaintext ผ่าน UDP พอร์ต 161 โดยไม่มีการเข้ารหัส การใช้ค่าเริ่มต้น `"REDACTED_COMMUNITY"` เปิดโอกาสให้อุปกรณ์หรือบุคคลใดๆ ในเครือข่ายสามารถ Query ข้อมูลฮาร์ดแวร์ อุณหภูมิ สถานะกล้อง และการตั้งค่าอุปกรณ์เครือข่ายได้โดยไม่ต้องยืนยันตัวตน

#### Remediation Steps
1. เปลี่ยนไปใช้งานโพรโทคอล **SNMP v3** ซึ่งรองรับการยืนยันตัวตน (SHA-256) และการเข้ารหัสข้อมูล (AES)
2. หากจำเป็นต้องใช้ SNMP v2c ชั่วคราว ให้เปลี่ยน Community string จาก `"REDACTED_COMMUNITY"` เป็นสตริงสุ่มที่มีความยาวไม่ต่ำกว่า 16 ตัวอักษร และจำกัด IP ต้นทางผ่าน Firewall

---

### [SEC-MED-03] Ansible SSH Host Key Verification Disabled (`host_key_checking = False`)

- **Severity:** 🟡 Medium
- **CVSS v3.1:** 5.9 (CVSS:3.1/AV:A/AC:H/PR:N/UI:N/S:U/C:H/I:H/A:N)
- **Category:** Cryptographic Verification Omission
- **File & Line Numbers:**
  - [`ansible/ansible.cfg#L3`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/ansible/ansible.cfg#L3)
  - [`scripts/k3s-backup.sh#L22-L23`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/scripts/k3s-backup.sh#L22-L23)

#### Description & Evidence
ใน `ansible/ansible.cfg` บรรทัด 3 ตั้งค่า `host_key_checking = False` และในสคริปต์สำรองข้อมูล `scripts/k3s-backup.sh` มีการใช้แฟล็ก `-o StrictHostKeyChecking=no`

#### Threat & Impact
การปิด Host Key Checking ทำให้ Ansible และคำสั่ง SSH ไม่ตรวจสอบความถูกต้องของ Public Key ของเซิร์ฟเวอร์ปลายทาง หากมีผู้โจมตีทำ ARP Spoofing หรือ DNS Poisoning ในเครือข่าย LAN ผู้โจมตีสามารถสวมรอยเป็นเซิร์ฟเวอร์ปลายทางเพื่อดักจับ SSH Private Key หรือหลอกล่อให้ Ansible นำ Configuration ไปรันบนเครื่องของผู้โจมตีได้

#### Remediation Steps
1. เปิดการตรวจสอบ Host Key ใน `ansible.cfg`: `host_key_checking = True`
2. จัดเก็บ Fingerprint ของโฮสต์ลงใน `~/.ssh/known_hosts` ล่วงหน้าให้ครบถ้วนก่อนการรัน Automation

---

### [SEC-MED-04] ArgoCD Unrestricted AppProject & Automated Deployment of Mutable `:latest` Images

- **Severity:** 🟡 Medium
- **CVSS v3.1:** 5.5 (CVSS:3.1/AV:N/AC:L/PR:H/UI:N/S:U/C:N/I:H/A:L)
- **Category:** GitOps & Deployment Integrity
- **File & Line Numbers:**
  - [`argocd/apps/applications.yaml#L7`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/argocd/apps/applications.yaml#L7)
  - [`argocd/apps/applications.yaml#L26-L29`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/argocd/apps/applications.yaml#L26-L29)
  - [`argocd/apps/applications.yaml#L10`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/argocd/apps/applications.yaml#L10)

#### Description & Evidence
1. ทุกแอปพลิเคชันใน ArgoCD ถูกกำหนดให้อยู่ใต้ `project: default` โดยไม่มีการสร้าง AppProject เพื่อจำกัด Whitelist ของ Namespaces, Clusters, หรือ Resource types
2. ทุกแอปพลิเคชันติดตาม `targetRevision: HEAD` และเปิดใช้งาน `selfHeal: true`
3. แอปพลิเคชัน FastAPI กำหนดค่าให้ `argocd-image-updater` ตรวจจับและ Deploy อิมเมจใหม่ด้วยกลยุทธ์ `update-strategy: latest`

#### Threat & Impact
การใช้แท็ก `:latest` ขาดคุณสมบัติ Immutability หาก Registry บัญชี GitHub Container Registry ถูกแฮกเกอร์ Push อิมเมจที่มี Backdoor เข้าไป ArgoCD จะดึงอิมเมจอันตรายนั้นมารันบนคลัสเตอร์โดยอัตโนมัติทันทีโดยไม่มีการตรวจสอบ Signature (Cosign) หรือการรีวิวจากมนุษย์

#### Remediation Steps
1. สร้าง AppProject แยกตามสภาพแวดล้อม และจำกัดขอบเขต Resources ที่แต่ละ Project สามารถแก้ไขได้
2. ยกเลิกการใช้แท็ก `:latest` ให้เปลี่ยนไปใช้ Semantic Versioning หรือ Git Commit SHA ที่ไม่สามารถเปลี่ยนแปลงย้อนหลังได้
3. บังคับใช้การตรวจรับรองความถูกต้องของอิมเมจ (Image Signature Verification) ด้วย Kyverno หรือ Sigstore Cosign

---

### [SEC-MED-05] Missing ResourceQuotas, LimitRanges, and Pod Disruption Budgets

- **Severity:** 🟡 Medium
- **CVSS v3.1:** 5.3 (CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:N/I:N/A:L)
- **Category:** Resource Management & Denial of Service (DoS)
- **File & Line Numbers:**
  - [`k8s/namespaces/namespaces.yaml#L1-L109`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/k8s/namespaces/namespaces.yaml#L1-L109)

#### Description & Evidence
ใน `k8s/namespaces/namespaces.yaml` ไม่มีการประกาศ `ResourceQuota` หรือ `LimitRange` ให้กับ Namespace ใดๆ ในคลัสเตอร์ (`default`, `monitoring`, `zabbix`, `infra`)

#### Threat & Impact
แอปพลิเคชันที่เกิดปัญหา Memory Leak หรือถูกโจมตีแบบ DoS ใน namespace หนึ่ง สามารถกินทรัพยากร CPU และ RAM ของโหนดจนหมด ส่งผลให้ Pod สำคัญของระบบ (เช่น CoreDNS หรือ K3s API server) หยุดทำงาน Cluster-wide (สอดคล้องกับประวัติ Incident ในอดีต `2026-05-09-worker-nodes-disk-full.md`)

#### Remediation Steps
1. สร้าง `LimitRange` เพื่อกำหนดค่า default request และ limit สำหรับ Pod ทุกตัวในแต่ละ Namespace
2. กำหนด `ResourceQuota` เพื่อจำกัดเพดานรวมของ CPU, Memory และ Storage ในแต่ละ Namespace

---

### [SEC-LOW-01] Incomplete `.gitignore` and Excluded Terraform Provider Lockfile

- **Severity:** 🔵 Low
- **CVSS v3.1:** 3.3 (CVSS:3.1/AV:L/AC:L/PR:L/UI:N/S:U/C:L/I:N/A:N)
- **Category:** Configuration Hygiene
- **File & Line Numbers:**
  - [`.gitignore#L20`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/.gitignore#L20)

#### Description & Evidence
1. ใน `.gitignore` บรรทัด 20 มีการ Ignore ไฟล์ `terraform/.terraform.lock.hcl`
2. ขาดการกำหนด Ignore รูปแบบไฟล์สำคัญ เช่น `*.pem`, `*.key`, `*.crt`, `*.pfx`, `id_rsa*`, `id_ed25519*`, และ `*kubeconfig*`

#### Threat & Impact
การไม่ Commit `.terraform.lock.hcl` ขัดแย้งกับ Terraform Best Practices ทำให้แต่ละเครื่องที่รันอาจได้ Provider version หรือ binary hash ที่แตกต่างกัน เพิ่มความเสี่ยงด้าน Supply Chain นอกจากนี้ การไม่มี pattern สกัดไฟล์คีย์ SSH อาจทำให้แอดมินเผลอ Commit ไฟล์ Credentials ในอนาคต

#### Remediation Steps
1. ลบ `terraform/.terraform.lock.hcl` ออกจาก `.gitignore` และ commit lockfile เข้า Git
2. เพิ่มรูปแบบไฟล์ที่มีความอ่อนไหวลงใน `.gitignore`:
   ```gitignore
   *.key
   *.pem
   *.crt
   *.pfx
   id_*
   *kubeconfig*
   *.db
   vault-init-keys.json
   ```

---

### [SEC-LOW-02] Leftover Temporary Debug Scripts and Cluster Runtime Metadata in Repo

- **Severity:** 🔵 Low
- **CVSS v3.1:** 2.6 (CVSS:3.1/AV:L/AC:H/PR:L/UI:N/S:U/C:L/I:N/A:N)
- **Category:** Information Disclosure / Code Hygiene
- **File & Line Numbers:**
  - [`scripts/_dns_tmp.sh`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/scripts/_dns_tmp.sh)
  - [`scripts/_dns2_tmp.sh`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/scripts/_dns2_tmp.sh)
  - [`k8s/namespaces/namespaces.yaml#L6-L11`](file:///C:/Users/USER/Downloads/_PROJECTS/proxmox-k8s-infra/k8s/namespaces/namespaces.yaml#L6-L11)

#### Description & Evidence
1. สคริปต์ทดสอบชั่วคราว `_dns_tmp.sh` และ `_dns2_tmp.sh` ถูก commit ทิ้งไว้ใน repository
2. ไฟล์ `k8s/namespaces/namespaces.yaml` มีลักษณะเป็นการ export สดจากคลัสเตอร์ โดยมี metadata เช่น `uid`, `resourceVersion`, `creationTimestamp` ติดมาด้วย

#### Threat & Impact
การทิ้งสคริปต์ชั่วคราวและ metadata ของคลัสเตอร์จริงไว้ใน Version Control เปิดเผยขั้นตอนและสภาพแวดล้อมภายในแก่นักโจมตีโดยไม่จำเป็น

#### Remediation Steps
1. ลบสคริปต์ชั่วคราว `_dns_tmp.sh` และ `_dns2_tmp.sh`
2. ทำความสะอาดไฟล์ `namespaces.yaml` ให้เป็น Declarative YAML บริสุทธิ์ (ตัด `uid`, `resourceVersion`, `status` ออก)

---

## 5. Strategic Recommendations & Remediation Roadmap (แผนการดำเนินงานแก้ไข)

```mermaid
flowchart TD
    subgraph Phase1["Phase 1: Immediate Containment (Day 0 - 7)"]
        P1_1["Rotate All Leaked Passwords & Tokens"]
        P1_2["Disable EnableRemoteCommands on Zabbix Agents"]
        P1_3["Remove Proxmox SSH Key from K8s Master VM"]
        P1_4["Change Kubeconfig Permissions to 0600"]
    end
    subgraph Phase2["Phase 2: Network & Access Hardening (Week 2 - 4)"]
        P2_1["Enable TLS on Vault & Proxmox Provider"]
        P2_2["Remove NodePort Bindings for Management Dashboards"]
        P2_3["Apply Default-Deny NetworkPolicies to All Namespaces"]
        P2_4["Enforce Non-Root SecurityContexts across all Pods"]
    end
    subgraph Phase3["Phase 3: CI/CD & Long-term Governance (Month 2+)"]
        P3_1["Implement Gitleaks / TruffleHog in CI Pipeline"]
        P3_2["Purge Git Commit History of Leaked Secrets"]
        P3_3["Pin Image Digests & Enforce Cosign Signatures in ArgoCD"]
        P3_4["Establish Namespace LimitRanges & ResourceQuotas"]
    end
    Phase1 --> Phase2 --> Phase3
```

### สรุปขั้นตอนเร่งด่วน 4 ประการแรกที่ต้องทำทันที:
1. **ตัดวงจร Hypervisor Takeover:** ลบคีย์ SSH ของเครื่อง Proxmox (`admin@192.0.2.1`) ออกจากโฟลเดอร์ `/home/devops/.ssh/` บนเครื่อง Kubernetes Master VM ทันที
2. **ปิดช่องโหว่ RCE บนโหนด:** แก้ไข `ansible/playbook-zabbix-agent.yaml` ให้ `EnableRemoteCommands=0` แล้ว deploy ทันที
3. **ป้องกัน Local Privilege Escalation:** รันคำสั่ง `chmod 600 /etc/rancher/k3s/k3s.yaml` บน Master node และลบ `--write-kubeconfig-mode 644` ออกจาก Ansible playbook
4. **เปลี่ยนรหัสผ่านและลบประวัติ Git:** หมุนเวียนรหัสผ่าน Zabbix, Grafana, Database, API Tokens ทั้งหมด และใช้ `git-filter-repo` ขัดล้าง Git history ก่อนเผยแพร่ต่อสาธารณะ

---
*รายงานนี้จัดทำขึ้นตามมาตรฐานการตรวจสอบความมั่นคงปลอดภัยไซเบอร์ของ Cloudflare Security Audit โดยอาศัยหลักฐานเชิงประจักษ์จาก Source Code และ Configuration ภายในคลังจัดเก็บ*
