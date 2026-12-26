# -*- mode: ruby -*-
# vi: set ft=ruby :


VAGRANT_HOME = ENV.fetch("VAGRANT_HOME", File.join(Dir.home, ".vagrant.d"))
DATA_DISK = File.join(VAGRANT_HOME, "formspace_data", "formspace_data_disk.vdi")
MOUNT_POINT = "/mnt/formspace_data"

Vagrant.configure("2") do |config|
  config.vm.box = "bento/ubuntu-22.04"
  config.vm.hostname = "formspace"
  config.vm.boot_timeout = 300

  # Forward HTTP (5173), (80) and HTTPS (443) to host ports 8173, 8080 and 8443
  config.vm.network "forwarded_port", guest: 5173, host: 8173, auto_correct: true
  config.vm.network "forwarded_port", guest: 80, host: 80, auto_correct: true
  config.vm.network "forwarded_port", guest: 443, host: 443, auto_correct: true

  config.vm.provider "virtualbox" do |vb|
    vb.memory = "4096"
    vb.cpus = 2
    vb.customize [
      "storageattach", :id,
      "--storagectl", "SATA Controller",
      "--port", "1",
      "--device", "0",
      "--type", "hdd",
      "--medium", DATA_DISK
    ]
  end

  config.trigger.before :up do |trigger|
    trigger.info = "Checking required persistent data disk"
    trigger.ruby do |_env, _machine|
      unless File.file?(DATA_DISK)
        raise "Required DATA_DISK file does not exist: #{DATA_DISK}"
      end
    end
  end

  config.trigger.before :destroy do |trigger|
    trigger.info = "Detaching persistent data disk before destroying the VM"
    trigger.ruby do |_env, machine|
      next unless machine.id

      machine.action(:halt) unless [:not_created, :poweroff].include?(machine.state.id)
      machine.provider.driver.remove_disk("SATA Controller", 1, 0)
    end
  end

  # Mount the persistent secondary volume at /mnt/formspace_data.
  data_disk_mount_script = <<-SHELL
    set -eu

    MOUNT_POINT="#{MOUNT_POINT}"
    ROOT_SOURCE=$(findmnt -n -o SOURCE /)
    ROOT_DISK=$(lsblk -s -nrpo NAME,TYPE "$ROOT_SOURCE" | awk '$2 == "disk" {print $1; exit}')

    if [ -z "$ROOT_DISK" ]; then
      echo "Could not identify the VM's root disk; refusing to modify any disk." >&2
      exit 1
    fi

    DISK=""
    for CANDIDATE in $(lsblk -dnpo NAME,TYPE | awk '$2 == "disk" {print $1}'); do
      if [ "$CANDIDATE" != "$ROOT_DISK" ]; then
        if [ -n "$DISK" ]; then
          echo "Found more than one non-root disk; refusing to guess which is the data disk." >&2
          exit 1
        fi
        DISK="$CANDIDATE"
      fi
    done

    if [ -z "$DISK" ]; then
      echo "No secondary data disk is attached to the VM." >&2
      exit 1
    fi

    echo "Persistent data disk device : $DISK"
    PARTITION=$(lsblk -lnpo NAME,TYPE "$DISK" | awk '$2 == "part" {print $1; exit}')
    if [ -z "$PARTITION" ]; then
      FS_TYPE=$(blkid -p -o value -s TYPE "$DISK" 2>/dev/null || true)
      if [ -n "$FS_TYPE" ]; then
        PARTITION="$DISK"
      else
        if [ -n "$(wipefs -n --noheadings "$DISK")" ]; then
          echo "The data disk has unrecognized signatures; refusing to overwrite it." >&2
          exit 1
        fi
        parted -s "$DISK" mklabel gpt
        parted -s -a optimal "$DISK" mkpart primary ext4 0% 100%
        partprobe "$DISK"
        udevadm settle
        PARTITION=$(lsblk -lnpo NAME,TYPE "$DISK" | awk '$2 == "part" {print $1; exit}')
      fi
    fi

    if [ -z "$PARTITION" ]; then
      echo "Could not find a partition on the data disk." >&2
      exit 1
    fi

    FS_TYPE=$(blkid -p -o value -s TYPE "$PARTITION" 2>/dev/null || true)
    if [ -z "$FS_TYPE" ]; then
      if [ -n "$(wipefs -n --noheadings "$PARTITION")" ]; then
        echo "The data partition has unrecognized signatures; refusing to format it." >&2
        exit 1
      fi
      mkfs.ext4 -F "$PARTITION"
      FS_TYPE="ext4"
    fi

    if [ "$FS_TYPE" != "ext4" ]; then
      echo "Expected an ext4 data filesystem, found '$FS_TYPE'; refusing to reformat it." >&2
      exit 1
    fi

    UUID=$(blkid -s UUID -o value "$PARTITION")
    if [ -z "$UUID" ]; then
      echo "Could not read the data filesystem UUID." >&2
      exit 1
    fi

    mkdir -p "$MOUNT_POINT"
    # sed -i "\|^[[:space:]]*[^#].*[[:space:]]${MOUNT_POINT}[[:space:]]|d" /etc/fstab
    sed -i "\#^[[:space:]]*[^#].*[[:space:]]${MOUNT_POINT}[[:space:]]#d" /etc/fstab
    printf 'UUID=%s %s ext4 defaults,nofail 0 2\n' "$UUID" "$MOUNT_POINT" >> /etc/fstab

    if mountpoint -q "$MOUNT_POINT"; then
      MOUNTED_UUID=$(findmnt -n -o UUID --target "$MOUNT_POINT")
      if [ "$MOUNTED_UUID" != "$UUID" ]; then
        echo "Another filesystem is mounted at $MOUNT_POINT; refusing to use it." >&2
        exit 1
      fi
    else
      mount "$MOUNT_POINT"
    fi

    if ! mountpoint -q "$MOUNT_POINT"; then
      echo "Failed to mount the persistent data disk at $MOUNT_POINT." >&2
      exit 1
    fi

    chown vagrant:vagrant "$MOUNT_POINT"
    chown vagrant:vagrant "$MOUNT_POINT/groups" "$MOUNT_POINT/models" "$MOUNT_POINT/.users"
    echo "Mounted persistent data disk at $MOUNT_POINT (UUID=$UUID)."
  SHELL
  # Normalize Windows line endings before sending the script to the guest shell.
  config.vm.provision "shell",
    run: "always",
    privileged: true,
    inline: data_disk_mount_script.gsub("\r\n", "\n")

  # Install and run staging formspace_au from the project
  formspace_install_script = <<-SHELL
    set -Eeuo pipefail

    MOUNT_POINT="#{MOUNT_POINT}"
    PROJECT_DIR="$HOME/formspace_au"
    REPOSITORY="https://github.com/aleu/formspace_au.git"

    if ! mountpoint -q "$MOUNT_POINT"; then
      printf 'Error: persistent data disk is not mounted at %s.\\n' "$MOUNT_POINT" >&2
      exit 1
    fi

    cd "$HOME"
    if [[ -d "$PROJECT_DIR/.git" ]]; then
      printf 'Using existing checkout at %s.\\n' "$PROJECT_DIR"
    elif [[ -e "$PROJECT_DIR" ]]; then
      printf 'Error: %s exists but is not a Git checkout.\\n' "$PROJECT_DIR" >&2
      exit 1
    else
      git clone "$REPOSITORY"
    fi

    cd "$PROJECT_DIR/provision"
    ./setup_env.sh

    cd staging
    ./build.sh
    ./setup.sh
    ./run.sh
  SHELL

  config.vm.provision "shell",
    privileged: false,
    inline: formspace_install_script.gsub("\r\n", "\n")
end
