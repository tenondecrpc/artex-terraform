# Security

## Report a vulnerability

Do not open a public issue. Use **Security → Report a vulnerability** in the GitHub page of this
repository.

A vulnerability of ARTEX itself goes to
[its own form](https://github.com/BaaRai/ARTEX/security/advisories/new).

## Authorized use

This repository deploys a tool that attacks. Use it only against systems that you own, or with
written permission of who owns them. Whoever deploys it answers for what it does.

## A tested site can attack ARTEX

The model reads the pages that it tests, and a page can hold text written to give it orders. ARTEX
marks that text as untrusted, but no mark stops a model every time.

In [CVE-2026-151911](https://nvd.nist.gov/vuln/detail/CVE-2026-151911), a page like that ran commands
in the panel, beside the credentials of the other tasks. ARTEX closed that way in 0.7.1 and 0.7.2, and
0.7.3 fixes another critical one, which took the credentials of the task itself. That is why this
repository installs 0.7.3, and refuses anything older.

What is left: a page can still trick the agent into running commands in the container of its own
task, and into misusing what that task knows. So:

- **Give a task only accounts made for the test**, which open nothing else, and delete them after.
- **Keep Turbo mode off**, so that a person sees what the agent asks for.
- **Use one deployment for each client**, so that no task is beside the data of another client.
- **Look at the [advisories of ARTEX](https://github.com/BaaRai/ARTEX/security/advisories)** before
  each round of tests, and upgrade if there is a new one.

## What stays in your hands

- **Who can enter.** Whoever can start a session in the instance, or administer the cluster, reaches
  the console and everything ARTEX found. Limit `ssm:StartSession` and `admin_role_arns`.
- **The data volume and its snapshots.** They hold vulnerabilities that are still open, and traffic
  that can include sessions and personal data. Delete them when you no longer need them. ARTEX
  records that traffic by default and keeps it forever, until you set a retention in **System →
  Settings**.
- **GitHub Actions, if you deploy with it.** Nothing is applied without your approval, but whoever
  writes to `main` decides what you approve, and the runs are public:
  [what anybody can see](docs/github-actions.md#what-anybody-can-see) and
  [what GitHub can do](docs/github-actions.md#what-github-can-do-in-your-account).
- **The runner on EC2.** It uses the Docker socket, which is the same as being root in that instance.
  That is why the instance is only for ARTEX, and its role gives no access to the account.
- **Docker on EC2.** Ubuntu updates itself, but not Docker, which comes from its own repository. An
  upgrade of ARTEX replaces the instance and installs the current one.
- **The code and the images of ARTEX.** They are fixed by version, not by commit or digest: whoever
  controls the repository or the registry of ARTEX could change what a version has.
- **The outbound traffic.** The security groups let everything out, because a target can be anywhere.
  The limit is the scope of each task, in ARTEX.
