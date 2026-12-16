# NGINX deployment playbook

Creator: Thierry Louis

`software_deploy.yml` is an Ansible playbook for RHEL-family hosts, including
RHEL, Rocky Linux, and AlmaLinux.

## What it does

- Checks that each target host belongs to the Red Hat operating-system family.
- Creates the `webserveradmin` group and the `NGNX` user.
- Adds `NGNX` to `webserveradmin` without removing the user's other groups.
- Installs the `nginx` package.
- Creates `/NGNX/web/resources`, with each directory owned by `NGNX:webserveradmin`
  and permissions set to `0750`.
- Enables the NGINX service at boot and starts it immediately.

The playbook does not configure NGINX to serve files from `/NGNX/web/resources`;
that would require additional NGINX configuration.

## Requirements

- Ansible installed on the control machine.
- An inventory containing the intended RHEL-family hosts.
- SSH access to the hosts and privilege escalation rights (for example, sudo).
- A package repository enabled on the hosts that provides the `nginx` package.

## Run

From this directory, replace `<inventory>` with your inventory file or inventory
source:

```sh
ansible-playbook -i <inventory> software_deploy.yml
```

The playbook uses `become: true`, so Ansible may need a privilege-escalation
password. If required, add `-K` to the command to prompt for it.
