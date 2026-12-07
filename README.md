# Laboratorios AWS Compute, Integración y Arquitectura (Ruta Terraform Associate)

Este repositorio consume el módulo remoto [`vpc-module`](https://github.com/amenpunk/vpc-module) y extiende las prácticas hacia **cómputo, seguridad IAM, mensajería serverless, manejo de secretos, redes multi-región y Disaster Recovery**, cubriendo al mismo tiempo los objetivos restantes de la certificación **HashiCorp Certified: Terraform Associate** que no se evaluaron en el proyecto de VPC.

---

## Criterios Generales y Reglas de Laboratorio

* **Calidad de código en cada entrega:** Ejecutar siempre `terraform fmt -check` y `terraform validate` antes de cada `plan`.
* **Flujo seguro de despliegue:** Generar planes explícitos (`terraform plan -out=tfplan`) e inspeccionarlos antes de `terraform apply "tfplan"`.
* **Cero secretos en Git ni en texto plano:** Prohibido quemar contraseñas, llaves privadas o IPs personales en archivos `.tf` versionados.
* **Control estricto de costos (*FinOps de laboratorio*):**
  * Mantener `enable_nat = false` salvo en el momento exacto de probar descargas desde subredes privadas.
  * Recursos con cobro por hora o por mes (RDS, Secrets Manager tras 30 días/por secreto, NAT Gateway) deben destruirse al cerrar cada sesión (`terraform destroy`) verificando que `terraform state list` quede vacío.
* **Etiquetado consistente:** Aplicar `default_tags` a nivel del `provider "aws"` (funcionalidad clave de AWS Provider para etiquetar todos los recursos del proyecto sin repetir `merge()` en cada uno).

---

## Paso 0: Backend Remoto en S3, Locking y Manipulación de Estado (~45 min)

> **Objetivo Certificación:** Dominar el ciclo de vida del estado remoto, la diferencia entre `-migrate-state` y `-reconfigure`, el bloqueo de estado (*state locking*) y la refactorización sin tiempo de caída (*zero-downtime refactoring*).

- [x] **Bucket S3 para estado remoto:** Crear (o reutilizar) el bucket S3 con **versionado activo** y **cifrado SSE-S3 / KMS** para almacenar el `.tfstate` de este repositorio bajo una `key` dedicada (ej. `compute-project/terraform.tfstate`).
- [x] **Configurar `backend "s3"` con bloqueo nativo:** Declarar el bloque `backend "s3"` en `provider.tf` con `encrypt = true` y `use_lockfile = true` (bloqueo nativo en S3 sin tabla DynamoDB adicional; repasar para el examen cómo funcionaba el método clásico con `dynamodb_table`).
- [x] **Migración de estado local a remoto:** Ejecutar `terraform init -migrate-state`, comprobar que el objeto existe en S3 y verificar qué ocurre con el `terraform.tfstate` local (diferenciar cuándo usar `-migrate-state` vs `-reconfigure`).
- [x] **Inspección y refactorización de estado (CLI + bloques declarativos):**
  - [x] Inspeccionar recursos con `terraform state list` y `terraform state show aws_instance.public_ec2`.
  - [x] Renombrar un recurso en el código (ej. `aws_instance.public_ec2` ──► `aws_instance.web_public`) agregando un bloque declarativo **`moved {}`** para que `terraform plan` reporte **0 destrucciones**.
  - [x] Crear un recurso menor por AWS CLI (ej. un parámetro SSM o bucket secundario) y adoptarlo en Terraform usando el bloque declarativo **`import {}`** (Terraform 1.5+) junto con `terraform plan -generate-config-out=imported.tf`.
- [x] **Detección de *Configuration Drift*:** Modificar manualmente un tag en la consola de AWS, detectarlo con `terraform plan -refresh-only` y conciliarlo.

---

## Lab 1: IAM Roles de Mínimo Privilegio y Acceso SSM sin Puerto 22 (~1 hora)

> **Objetivo Certificación:** Reemplazar JSON estático por *data sources* tipados de IAM, validar entradas con `validation {}`, controlar el ciclo de vida con `lifecycle {}` y depurar con `TF_LOG`.

- [ ] **Políticas tipadas con `data "aws_iam_policy_document"`:** Construir las políticas de confianza (*AssumeRole* para `ec2.amazonaws.com` y `lambda.amazonaws.com`) y de permisos usando bloques HCL `data "aws_iam_policy_document"` en lugar de `jsonencode()`.
- [ ] **IAM Role + Instance Profile para EC2 (SSM):** Crear `aws_iam_role`, adjuntar `AmazonSSMManagedInstanceCore` con `aws_iam_role_policy_attachment`, envolverlo en `aws_iam_instance_profile` y asignarlo a las instancias EC2 para conectarte con `aws ssm start-session` sin depender de llaves SSH.
- [ ] **Estructura reutilizable de roles por servicio:** Diseñar los roles base de mínimo privilegio que usarán los siguientes laboratorios (EC2 lectora de secretos y Lambda procesadora de eventos) restringiendo siempre el atributo `resources` a ARNs específicos (nunca `"*"` cuando el servicio soporte ARN).
- [ ] **Validaciones de variables (`validation {}`):** Agregar en `variable.tf` un bloque `validation` (por ejemplo, validar con `can(cidrnetmask(var.admin_cidr))` que `admin_cidr` sea un CIDR válido, o restringir los tipos de instancia permitidos a `["t3.micro", "t3.small"]`).
- [ ] **Meta-argumento `lifecycle`:** Probar `create_before_destroy = true` e `ignore_changes = [tags["LastChecked"]]` en una instancia, y practicar el diagnóstico de llamadas a la API activando `TF_LOG=INFO` y `TF_LOG_PATH=./terraform-debug.log` (ignorado en `.gitignore`).

---

## Lab 2: EC2 ──► Secrets Manager ──► MySQL Privado (~1.5 horas)

> **Objetivo Certificación:** Manejo de múltiples providers (`random`), archivo `.terraform.lock.hcl`, variables/outputs con `sensitive = true`, comportamiento real de secretos en el `.tfstate` y plantillas con `templatefile()`.

- [ ] **Generación segura de credenciales (`hashicorp/random`):** Agregar el provider `hashicorp/random` en `provider.tf`, actualizar `.terraform.lock.hcl` con `terraform init -upgrade` y generar la contraseña de base de datos con `random_password`.
- [ ] **Guardar credenciales en AWS Secrets Manager:** Crear `aws_secretsmanager_secret` (con `recovery_window_in_days = 0` para poder destruirlo al instante en laboratorio sin esperar 7 días) y `aws_secretsmanager_secret_version` guardando un JSON con `username`, `password`, `host` y `port`.
- [ ] **Base de datos MySQL en subred privada:** Desplegar MySQL aislado en la capa privada (ya sea con `aws_db_subnet_group` + `aws_db_instance` `db.t3.micro` `skip_final_snapshot = true`, o MariaDB en `private_ec2` en puerto `3306`) aceptando conexiones únicamente desde `module.vpc.public_sg`.
- [ ] **IAM Role Reader en `public_ec2`:** Adjuntar una política IAM que permita únicamente `secretsmanager:GetSecretValue` sobre el ARN exacto del secreto creado.
- [ ] **Conexión dinámica con `templatefile()`:** Parametrizar el script de arranque de `public_ec2` usando `templatefile("${path.module}/scripts/db_check.sh.tftpl", { secret_arn = ... })` para que la EC2 consulte el secreto con AWS CLI + `jq` en tiempo de ejecución y ejecute `mysql -h <host> -u <user> -p<pass> -e "SELECT 1;"` sin escribir nunca la contraseña en disco ni en código.
- [ ] **Auditoría de datos sensibles en el estado:** Marcar outputs de prueba con `sensitive = true` y comprobar abriendo el `.tfstate` por qué `sensitive = true` **oculta el valor en consola pero NO lo cifra ni lo borra del archivo de estado** (explorar también atributos *write-only* como `password_wo` en versiones recientes del provider).

---

## Lab 3: Contador de Visitas Event-Driven (EC2 ──► SQS ──► Lambda ──► DynamoDB) (~1.5 horas)

> **Objetivo Certificación:** Uso del provider `archive`, bloques `dynamic`, validaciones continuas con `check {}` / `postcondition` y uso responsable de `-replace` y `-target`.

- [ ] **Tabla DynamoDB (`PAY_PER_REQUEST`):** Crear `aws_dynamodb_table` (ej. `visit_counter`, clave de partición `page_id` tipo `S`) en modo bajo demanda (costo $0 en reposo) y configurar una *Dead-Letter Queue* opcional usando un bloque **`dynamic`** para parámetros repetitivos.
- [ ] **Cola SQS + Política de envío desde EC2:** Crear `aws_sqs_queue` y otorgar permiso IAM `sqs:SendMessage` al Instance Profile de `public_ec2` para que un endpoint/script en la EC2 publique un mensaje JSON en cada visita.
- [ ] **Empaquetado automático de Lambda (`data "archive_file"`):** Escribir una función sencilla en Python (`boto3`) que consuma mensajes del evento SQS y ejecute un `UpdateItem` atómico (`ADD visits :inc`) en DynamoDB; empaquetarla al vuelo con `data "archive_file"` usando `source_code_hash` en `aws_lambda_function`.
- [ ] **Integración SQS ──► Lambda:** Conectar la cola a la función mediante `aws_lambda_event_source_mapping` y un IAM Role exclusivo para Lambda (`sqs:ReceiveMessage`, `sqs:DeleteMessage`, `sqs:GetQueueAttributes`, `dynamodb:UpdateItem` y logs en CloudWatch).
- [ ] **Validaciones post-despliegue (`check {}` y `postcondition`):** Agregar un bloque `check` (Terraform 1.5+) con `data "http"` verificando que el servidor web responda `HTTP 200`, y probar el reemplazo limpio de un recurso con `terraform apply -replace="..."` (sustituto oficial del comando obsoleto `terraform taint`).

---

## Lab 4: Evolución de `vpc-module` (`v1.1.0`) y VPC Peering Inter-Región (~1.5 horas)

> **Objetivo Certificación:** Configuración de múltiples instancias de un provider con `alias`, paso de `providers = {}` a módulos hijos, versionado semántico de módulos en Git y `terraform_remote_state`.

- [ ] **Actualizar `vpc-module` a `v1.1.0`:** En el repositorio de tu módulo VPC, agregar los outputs `public_route_table_id`, `private_route_table_id` y `vpc_cidr_block`; hacer commit, crear el tag `v1.1.0` y actualizar la referencia `?ref=v1.1.0` con `terraform init -upgrade`.
- [ ] **Segundo Provider AWS con `alias`:** Declarar en `provider.tf` un segundo bloque `provider "aws"` con `alias = "secondary"` apuntando a `us-east-2` (Ohio).
- [ ] **Desplegar 2 VPCs sin traslape de IPs:** Invocar `module "vpc_primary"` en `us-east-1` (`10.0.0.0/21`) y `module "vpc_secondary"` en `us-east-2` (`10.1.0.0/21`, pasando `providers = { aws = aws.secondary }`).
- [ ] **VPC Peering Inter-Región:** Crear `aws_vpc_peering_connection` en `us-east-1` (`peer_region = "us-east-2"`, `auto_accept = false`) y aceptarlo del otro lado con `aws_vpc_peering_connection_accepter` usando `provider = aws.secondary`.
- [ ] **Enrutamiento y Security Groups cruzados:** Inyectar los recursos `aws_route` en las tablas privadas de ambas regiones apuntando a `vpc_peering_connection_id`, permitir el CIDR remoto (`10.0.0.0/21` ◄──► `10.1.0.0/21`) en los Security Groups privados y comprobar conexión TCP directa entre una EC2 privada en Virginia y una EC2 privada en Ohio.
- [ ] **Práctica de `data "terraform_remote_state"`:** Documentar o probar en un mini-directorio anexo cómo leer outputs directamente desde el `.tfstate` en S3 cuando dos regiones o capas viven en repositorios separados.

---

## Lab 5: Arquitectura Multi-Región con Disaster Recovery (*Pilot Light*) (~2 horas)

> **Objetivo Certificación:** Tipos estructurales complejos (`object` con `optional`), orquestación condicional multi-región, conmutación ante desastres controlada por variables y destrucción limpia sin dependencias huérfanas.

- [ ] **Modelado tipado de topología (`object` + `optional`):** Definir una variable estructurada `regions_config = object({ primary = ..., dr = object({ cidr = string, failover_active = optional(bool, false) }) })` para gobernar toda la arquitectura desde un solo objeto tipado.
- [ ] **Capa de datos replicada entre regiones:** Configurar una **DynamoDB Global Table** (agregando un bloque `replica { region_name = "us-east-2" }` a la tabla del contador) o replicación S3 Cross-Region para que los datos escritos en `us-east-1` aparezcan automáticamente en `us-east-2`.
- [ ] **Modo *Pilot Light* en la región de DR (`us-east-2`):** Mantener la red y los datos listos en `us-east-2` con costo mínimo (cómputo en `count = var.failover_active ? 1 : 0`), lista para encenderse en segundos ante una caída de `us-east-1`.
- [ ] **Health Check y simulacro de Failover:**
  - [ ] Configurar un `aws_route53_health_check` (o salida primaria/secundaria verificada con un bloque `check {}`) monitoreando el endpoint público de `us-east-1`.
  - [ ] Simular un desastre apagando el servicio en `us-east-1`, activar `failover_active = true` en `terraform.tfvars`, aplicar el plan y verificar que `us-east-2` levanta el servicio leyendo exactamente los mismos datos replicados en DynamoDB.
- [ ] **Cierre y auditoría de limpieza:** Ejecutar `terraform destroy`, resolver posibles dependencias de orden entre regiones (Peering / réplicas) y confirmar `0` recursos restantes tanto en `us-east-1` como en `us-east-2`.

---

## Cobertura de Temas del Examen Terraform Associate en este Repo

| Dominio / Tema de Examen | Dónde se practica |
| :--- | :--- |
| Backend remoto S3, cifrado y *State Locking* (`use_lockfile`) | Paso 0 |
| `terraform init -migrate-state` vs `-reconfigure` | Paso 0 |
| `state list`, `state show`, bloques `moved {}` e `import {}` | Paso 0 |
| *Drift detection* con `terraform plan -refresh-only` | Paso 0 |
| `default_tags` en el provider y `data "aws_iam_policy_document"` | Criterios + Lab 1 |
| Bloques `validation {}`, `lifecycle {}` y logs con `TF_LOG` | Lab 1 |
| Múltiples providers (`random`, `archive`) y `.terraform.lock.hcl` | Lab 2 y Lab 3 |
| Datos sensibles en `.tfstate`, `sensitive = true` y `templatefile()` | Lab 2 |
| Bloques `dynamic`, `check {}` y reemplazo con `-replace` | Lab 3 |
| `provider` con `alias`, paso de `providers` a módulos y SemVer (`v1.1.0`) | Lab 4 |
| `data "terraform_remote_state"` entre estados S3 | Lab 4 |
| Tipos complejos `object()` + `optional()` y orquestación multi-región | Lab 5 |
