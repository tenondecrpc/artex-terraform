# artex-terraform

[English](README.md)

Terraform para ejecutar [ARTEX](https://github.com/BaaRai/ARTEX), una plataforma autónoma de
pentesting, en tu propia cuenta de nube y probar con ella tus propias webs. Elige el despliegue que
encaje con tu empresa, rellena un archivo y aplícalo.

> **Prueba solo lo que sea tuyo o para lo que tengas permiso por escrito.** ARTEX ataca de verdad.
> Lee [Antes de la primera prueba](#antes-de-la-primera-prueba).

> **Estado:** el código pasa sus comprobaciones, que usan simulaciones de AWS. Todavía no se ha
> aplicado en una cuenta real. Pruébalo primero en una cuenta de pruebas.

## Elige un despliegue

| | [EC2](aws/deployments/ec2) | [EKS](aws/deployments/eks) |
| --- | --- | --- |
| **Para** | Casi todo el mundo: un equipo, algunas pruebas a la vez | Empresas que ya trabajan con Kubernetes |
| **Qué ejecuta** | Una instancia con Docker Compose | Un clúster con un nodo y el chart de Helm de ARTEX |
| **Aislamiento de cada prueba** | Contenedores y redes de Docker | Pods, NetworkPolicy y políticas de admisión |
| **Pagas por** | Una instancia, sus discos y una dirección pública | Lo mismo, más el plano de control de EKS y un NAT gateway |
| **Mantienes** | Nada en el día a día: Ubuntu instala sus parches de seguridad | La versión de Kubernetes y sus complementos |
| **Pasos** | Un `terraform apply` | Dos: el clúster y después ARTEX |

Si tienes dudas, usa EC2.

**ECS no está disponible.** ARTEX crea sus propios contenedores para cada prueba, y para eso
necesita el motor de Docker o la API de Kubernetes. Los detalles están en
[Why not ECS](docs/architecture.md#why-not-ecs) (en inglés).

| Nube | Estado |
| --- | --- |
| AWS | EC2 y EKS |
| [Google Cloud](gcp) | Previsto |
| [Azure](azure) | Previsto |

## Qué garantiza cada despliegue

- **Nadie llega a la consola desde internet.** Se abre a través de AWS Systems Manager o de
  `kubectl`, con tu identidad de AWS.
- **Una única dirección de salida fija**, la salida `egress_ip`, para que quien vigila las webs
  reconozca el tráfico.
- **Una prueba no puede llegar a las credenciales de la cuenta de nube.**
- **Ningún secreto en el estado de Terraform.** La clave de API del LLM se introduce en la consola
  de ARTEX.
- **Ninguna clave de acceso.** Las personas entran en AWS con su propio inicio de sesión, y GitHub
  Actions con OIDC.
- **Versiones fijas**: ARTEX se obtiene de un commit y sus imágenes de una versión completa.
- **Un registro que no depende de ARTEX**: los flow logs de la VPC, guardados 90 días.

## Inicio rápido con EC2

Necesitas [Terraform](https://developer.hashicorp.com/terraform/install) 1.12 o posterior, la
[AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) con su
[plugin de Session Manager](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html),
una cuenta de AWS y una clave de API de un proveedor de LLM. Entra en AWS con `aws sso login`, y no
con una clave de acceso.

```bash
git clone https://github.com/tenondecrpc/artex-terraform.git
cd artex-terraform/aws/deployments/ec2
cp terraform.tfvars.example terraform.tfvars   # indica la cuenta, la región y el entorno
terraform init
terraform apply
```

[La guía de ese despliegue](aws/deployments/ec2) (en inglés) sigue desde ahí: el primer acceso, las
actualizaciones, las copias de seguridad y cómo eliminarlo todo.

Para desplegarlo desde GitHub, y aprobar cada cambio con un botón, consulta
[Deploy from GitHub Actions, without access keys](docs/github-actions.md) (en inglés).

## Antes de la primera prueba

1. **Ten el permiso por escrito**, con los dominios, las fechas y un contacto. Ser cliente de una
   web, o quien la desarrolla, no es un permiso.
2. **Lee la política de la nube.** AWS permite
   [probar tus propios recursos](https://aws.amazon.com/security/penetration-testing/) en los
   servicios que enumera, sin pedirlo. Nunca permite la denegación de servicio ni la inundación de
   peticiones. Si la web está alojada en otro sitio, o detrás de una CDN, también se aplican las
   reglas de ese proveedor.
3. **Empieza con una copia de la web**, no con producción. Una prueba puede crear datos, bloquear
   cuentas y enviar correos.
4. **Comunica la `egress_ip`** a quien vigila las webs.
5. **En ARTEX, limita cada tarea a sus dominios y desactiva el modo Turbo** al crearla: aprueba las
   peticiones del agente sin preguntarte, y la consola lo activa por defecto.

Lo que ARTEX ve de las webs probadas se envía al proveedor de LLM que configures. Comprueba que tu
empresa lo permite.

## Varios entornos

Un mismo despliegue sirve para todos los entornos que necesites, cada uno con su `environment`, sus
variables y su estado: consulta [docs/environments.md](docs/environments.md) (en inglés).

## Más información

- [Arquitectura y decisiones](docs/architecture.md) (en inglés)
- [Cómo contribuir](CONTRIBUTING.md) (en inglés)
- [Seguridad](SECURITY.md) (en inglés)

## Licencia

[Apache 2.0](LICENSE). ARTEX es un proyecto aparte con su propia licencia, AGPL-3.0: este repositorio
lo descarga al desplegar y no incluye nada de su código.
