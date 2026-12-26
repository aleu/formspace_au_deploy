
﻿# Formspace AU Deployment

This repository creates a VirtualBox VM for the Formspace AU full-stack application using Vagrant.

## Agreement

By using this deployment, you agree to keep the persistent virtual hard disk at the
`DATA_DISK` location defined in `Vagrantfile`. In particular, the disk must be at:

```text
<VAGRANT_HOME>\formspace_data\formspace_data_disk.vdi
```

`VAGRANT_HOME` defaults to `~/.vagrant.d` unless it is set explicitly.

## Prerequisite

Before creating the VirtualBox VM, create the persistent data disk in the
`DATA_DISK` location. The VM will not start if this file is missing:

```powershell
$vagrantHome = if ($env:VAGRANT_HOME) { $env:VAGRANT_HOME } else { Join-Path $HOME ".vagrant.d" }
$disk = Join-Path $vagrantHome "formspace_data\formspace_data_disk.vdi"
VBoxManage createmedium disk --filename $disk --size 10240 --format VDI
```

## Start

```powershell
vagrant up
```