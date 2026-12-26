if [ -f /etc/redhat-release ]; then
  import lib-systemctl
  source $SCRIPTS_FOLDER/ext_centos
  # Load AFTER ext_* : prefixes the distro's INSTALL_TOOL / UNINSTALL_TOOL with sudo when not root
  import lib-inst
fi
if [ -f /etc/lsb-release ]; then
  import lib-systemctl
  source $SCRIPTS_FOLDER/ext_debian
  source $SCRIPTS_FOLDER/ext_ubuntu
  # Load AFTER ext_* : prefixes the distro's INSTALL_TOOL / UNINSTALL_TOOL with sudo when not root
  import lib-inst
fi
if [ -f /etc/alpine-release ]; then
  source $SCRIPTS_FOLDER/ext_alpine
fi

alias sys=linuxdesc
# System metrics
syscpu() {
  echo "lscpu $@"
  lscpu "$@"
}
sysmem() {
  echo "free -m $@"
  free -m "$@"
}
sysdisk() {
  echo "lsblk $@"
  lsblk "$@"
}
# view and tune SATA/IDE hard disk drive (HDD) and solid-state drive (SSD) parameters, including cache settings, sleep modes, 
# power management, and DMA settings
sysbenchdisk() {
  usage $# "DISK_NAME:nvme0n1" "[ZOOKEEPER_HOSTNAME:zookeeper]" "[FILENAME_TO_PERSIST]"
  ## Display Usage and exit if insufficient parameters. Parameters prefix with [ are OPTIONAL.
  if [[ "$?" -ne 0 ]]; then 
    # List block devices
    sysdisk
    return 1
  fi

  local DISK_NAME=$1
  echo "sudo hdparm -t --direct /dev/${DISK_NAME}"
  sudo hdparm -t --direct /dev/${DISK_NAME}
}
# Displaying information about PCI buses in the system and devices connected to them.
# See disk speed (lnkstat 5GT/downgraded or 8GT))
syspcibus() {
  echo "sudo lspci -vvvv"
  sudo lspci -vvvv
}
# displays system startup messages, hardware detection, device driver messages, and critical errors,
# making it essential for troubleshooting.
syslog() {
  echo "dmesg --follow $@"
  dmesg --follow $@
}

inst_flak() {
  inst flatpak
  enablelib flatpak
}
inst_net() {
  inst curl wget net-tools nmap tcpdump ${NET_PKG_EXTRA}
}
# some basics for file manipulation, build processes, version control
inst_tools() {
  inst vim git jq ripgrep build-essential
}
inst_desktop() {
  inst gh ffmpeg chromium
}
inst_full() {
  inst_net
  inst_tools
  inst_desktop
}

## Grub : display the boot options (READ ONLY). Edit the file then run 'sudo update-grub', or use 'inst_grub_customizer'
export SYS_GRUB_CONF=/etc/default/grub
# Print the lines matching a regex (internal). ${SYS_GRUB_CONF}.d/*.cfg are read last by grub, so they win
_sysgrubgrep() {
  local FILE LINES STATUS=1
  if [[ ! -f "${SYS_GRUB_CONF}" ]]; then
    echo "'${SYS_GRUB_CONF}' doesn't exist! Is grub installed?" >&2
    return 2
  fi
  for FILE in "${SYS_GRUB_CONF}" "${SYS_GRUB_CONF}.d"/*.cfg; do
    if [[ ! -f "${FILE}" ]]; then continue; fi
    LINES=$(grep -E "$1" "${FILE}")
    if [[ -z "${LINES}" ]]; then continue; fi
    STATUS=0
    echo "== ${FILE} =="
    echo "${LINES}"
  done
  return ${STATUS}
}
# Options in use
sysgrub() {
  _sysgrubgrep '^[[:space:]]*(export[[:space:]]+)?[A-Z_]+='
}
# Options in use AND the commented ones (#), that can be enabled
sysgruball() {
  _sysgrubgrep '^[[:space:]]*#?[[:space:]]*(export[[:space:]]+)?[A-Z_]+='
}
sysgrubget() {
  usage $# "OPTION:TIMEOUT or GRUB_TIMEOUT" "[OPTION...]"
  ## Display Usage and exit if insufficient parameters. Parameters prefix with [ are OPTIONAL.
  if [[ "$?" -ne 0 ]]; then return 1; fi

  local OPTION NAMES=""
  for OPTION in "$@"; do
    if [[ ! "${OPTION}" =~ ^[A-Za-z_]+$ ]]; then
      echo "Invalid OPTION '${OPTION}' : list them with 'sysgruball'" >&2
      return 1
    fi
    OPTION=$(echo "${OPTION}" | tr '[:lower:]' '[:upper:]')
    NAMES="${NAMES:+${NAMES}|}${OPTION#GRUB_}"
  done

  _sysgrubgrep "^[[:space:]]*(export[[:space:]]+)?GRUB_(${NAMES})="
  local STATUS=$?
  if [[ "${STATUS}" -eq 1 ]]; then
    echo "Not set, grub uses its default : GRUB_${NAMES//|/, GRUB_}" >&2
  fi
  return ${STATUS}
}
# Entry started by default
sysgrubdefault() {
  sysgrubget DEFAULT SAVEDEFAULT
}
# Is the menu displayed, and for how long?
sysgrubtimeout() {
  sysgrubget TIMEOUT TIMEOUT_STYLE HIDDEN_TIMEOUT RECORDFAIL_TIMEOUT
}
# Kernel parameters
sysgrubcmdline() {
  sysgrubget CMDLINE_LINUX_DEFAULT CMDLINE_LINUX
}

## Google Drive
inst_gdrive() {
  inst rclone
  enablelib sys-rclone
}
## Samba
export SMB_CONF=/etc/samba/smb.conf
inst_samba() {
  inst samba samba-common-bin
}
uninst_samba() {
  uninst samba samba-common-bin
}
smbstart() {
  srvstart smbd
}
smbstop() {
  srvstop smbd
}
smbrestart() {
  srvrestart smbd
}
smbconf() {
  ${SUDO_CONDITIONAL} vi ${SMB_CONF}
}
# Samba needs BOTH a Linux account (file permissions) and a Samba password (login)
smbadduser() {
  usage $# "USERNAME"
  ## Display Usage and exit if insufficient parameters. Parameters prefix with [ are OPTIONAL.
  if [[ "$?" -ne 0 ]]; then return -1; fi

  local USERNAME=$1
  if ! id "${USERNAME}" >/dev/null 2>&1; then
    echo "Linux user '${USERNAME}' doesn't exist : creating it for Samba only (no home, no shell login)"
    echo "${SUDO_CONDITIONAL}useradd -M -s /usr/sbin/nologin ${USERNAME}"
    ${SUDO_CONDITIONAL} useradd -M -s /usr/sbin/nologin "${USERNAME}" || return 1
  fi

  echo "${SUDO_CONDITIONAL}smbpasswd -a ${USERNAME}"
  ${SUDO_CONDITIONAL} smbpasswd -a "${USERNAME}"
}
# Share a folder with ONE Samba user (no guest access)
smbaddshare() {
  usage $# "SHARE_NAME" "FOLDER_PATH" "USERNAME" "[READ_ONLY:no]"
  ## Display Usage and exit if insufficient parameters. Parameters prefix with [ are OPTIONAL.
  if [[ "$?" -ne 0 ]]; then return 1; fi

  local SHARE_NAME=$1
  local FOLDER_PATH=$2
  local USERNAME=$3
  local READ_ONLY=${4:-no}

  if [[ ! "${SHARE_NAME}" =~ ^[A-Za-z0-9_.-]+$ ]] || echo "${SHARE_NAME}" | grep -qiE '^(global|homes|printers)$'; then
    echo "Invalid SHARE_NAME '${SHARE_NAME}' : use letters, digits, _ . - (global, homes & printers are reserved)" >&2
    return 1
  fi
  # % and \ have a special meaning in smb.conf
  if [[ "${FOLDER_PATH}" != /* || "${FOLDER_PATH}" == *[%\\]* || "${FOLDER_PATH}" == *$'\n'* ]]; then
    echo "Invalid FOLDER_PATH '${FOLDER_PATH}' : must be absolute, without % or \\" >&2
    return 1
  fi
  if [[ "${READ_ONLY}" != "yes" && "${READ_ONLY}" != "no" ]]; then
    echo "Invalid READ_ONLY '${READ_ONLY}' : yes or no" >&2
    return 1
  fi
  if ! ${SUDO_CONDITIONAL} test -f "${SMB_CONF}"; then
    echo "'${SMB_CONF}' doesn't exist! Run 'inst_samba' first" >&2
    return 1
  fi
  if ! ${SUDO_CONDITIONAL} pdbedit -L -u "${USERNAME}" >/dev/null 2>&1; then
    echo "'${USERNAME}' is not a Samba user! Run 'smbadduser ${USERNAME}' first" >&2
    return 1
  fi
  if ${SUDO_CONDITIONAL} cat "${SMB_CONF}" | tr -d ' \t' | grep -qixF "[${SHARE_NAME}]"; then
    echo "Share '${SHARE_NAME}' already exists! Edit it with 'smbconf'" >&2
    return 1
  fi

  # Validate a copy, so that a mistake never reaches the live config
  local TMP_CONF=$(mktemp)
  ${SUDO_CONDITIONAL} cat "${SMB_CONF}" > "${TMP_CONF}"
  cat >> "${TMP_CONF}" <<EOF

[${SHARE_NAME}]
   path = ${FOLDER_PATH}
   browseable = yes
   guest ok = no
   valid users = ${USERNAME}
   read only = ${READ_ONLY}
   create mask = 0664
   directory mask = 0775
EOF
  if ! testparm -s "${TMP_CONF}" >/dev/null 2>&1; then
    echo "Invalid config, '${SMB_CONF}' is unchanged :" >&2
    testparm -s "${TMP_CONF}" >/dev/null
    rm -f "${TMP_CONF}"
    return 1
  fi

  # Only a NEW folder gets its owner set : never change permissions of existing files
  if ! ${SUDO_CONDITIONAL} test -d "${FOLDER_PATH}"; then
    echo "Create folder ${FOLDER_PATH} owned by ${USERNAME}"
    if ! ${SUDO_CONDITIONAL} mkdir -p "${FOLDER_PATH}" || ! ${SUDO_CONDITIONAL} chown "${USERNAME}:" "${FOLDER_PATH}"; then
      rm -f "${TMP_CONF}"
      return 1
    fi
  fi

  echo "Add [${SHARE_NAME}] to ${SMB_CONF} (previous version : ${SMB_CONF}.bak)"
  if ! ${SUDO_CONDITIONAL} cp -p "${SMB_CONF}" "${SMB_CONF}.bak" || ! ${SUDO_CONDITIONAL} tee "${SMB_CONF}" < "${TMP_CONF}" >/dev/null; then
    rm -f "${TMP_CONF}"
    return 1
  fi
  rm -f "${TMP_CONF}"

  # Samba can't give more access than Linux does
  local ACCESS="-r"
  if [[ "${READ_ONLY}" == "no" ]]; then ACCESS="-w"; fi
  if ! ${SUDO_CONDITIONAL} su -s /bin/sh "${USERNAME}" -c "test ${ACCESS} \"\$0\" && test -x \"\$0\"" "${FOLDER_PATH}"; then
    echo "== ATTENTION '${USERNAME}' lacks Linux permissions on ${FOLDER_PATH} (test ${ACCESS} & -x). Check with : namei -l ${FOLDER_PATH} ==" >&2
  fi

  # Reload keeps the current connections open, unlike smbrestart
  if ! ${SUDO_CONDITIONAL} smbcontrol smbd reload-config; then
    echo "Samba is not running? Start it with 'smbrestart'" >&2
  fi
  echo "Share ready : //$(hostname)/${SHARE_NAME} (user ${USERNAME})"
}

## MiniDLNA : stream media to TVs, consoles... on the local network (NO login, unlike Samba)
export DLNA_CONF=/etc/minidlna.conf
inst_minidlna() {
  inst minidlna
}
uninst_minidlna() {
  uninst minidlna
}
dlnastart() {
  srvstart minidlna
}
dlnastop() {
  srvstop minidlna
}
dlnarestart() {
  srvrestart minidlna
}
dlnaconf() {
  ${SUDO_CONDITIONAL} vi ${DLNA_CONF}
}
dlnaaddfolder() {
  usage $# "FOLDER_PATH" "[MEDIA_TYPE:A=audio,V=video,P=pictures,PV=both. All by default]"
  ## Display Usage and exit if insufficient parameters. Parameters prefix with [ are OPTIONAL.
  if [[ "$?" -ne 0 ]]; then return 1; fi

  local FOLDER_PATH=$1
  local MEDIA_TYPE=$2

  if [[ "${FOLDER_PATH}" != /* || "${FOLDER_PATH}" == *$'\n'* ]]; then
    echo "Invalid FOLDER_PATH '${FOLDER_PATH}' : must be absolute" >&2
    return 1
  fi
  if [[ -n "${MEDIA_TYPE}" && ! "${MEDIA_TYPE}" =~ ^(A|V|P|PV)$ ]]; then
    echo "Invalid MEDIA_TYPE '${MEDIA_TYPE}' : A, V, P or PV" >&2
    return 1
  fi
  if ! ${SUDO_CONDITIONAL} test -f "${DLNA_CONF}"; then
    echo "'${DLNA_CONF}' doesn't exist! Run 'inst_minidlna' first" >&2
    return 1
  fi
  if ! ${SUDO_CONDITIONAL} test -d "${FOLDER_PATH}"; then
    echo "Folder '${FOLDER_PATH}' doesn't exist!" >&2
    return 1
  fi
  if ${SUDO_CONDITIONAL} sed -nE 's/^media_dir=([AVP]+,)?//p' "${DLNA_CONF}" | grep -qxF "${FOLDER_PATH}"; then
    echo "'${FOLDER_PATH}' is already shared! Edit it with 'dlnaconf'" >&2
    return 1
  fi
  # The service runs as its own Linux user, which needs to read the folder
  if ! ${SUDO_CONDITIONAL} su -s /bin/sh minidlna -c 'test -r "$0" && test -x "$0"' "${FOLDER_PATH}"; then
    echo "User 'minidlna' can't read ${FOLDER_PATH}. Check with : namei -l ${FOLDER_PATH}" >&2
    return 1
  fi

  local MEDIA_DIR="media_dir=${MEDIA_TYPE:+${MEDIA_TYPE},}${FOLDER_PATH}"
  echo "Add ${MEDIA_DIR} to ${DLNA_CONF} (previous version : ${DLNA_CONF}.bak)"
  ${SUDO_CONDITIONAL} cp -p "${DLNA_CONF}" "${DLNA_CONF}.bak" || return 1
  printf '\n%s\n' "${MEDIA_DIR}" | ${SUDO_CONDITIONAL} tee -a "${DLNA_CONF}" >/dev/null || return 1

  if ! dlnarestart; then
    echo "Folder added, but MiniDLNA failed to restart! Check with : srvstatus minidlna" >&2
    return 1
  fi
  # MiniDLNA rejects hostnames (400 Bad Request) : use the IP
  echo "Status page : http://$(hostname -I | awk '{print $1}'):8200"
}

inst_brew() {
  echo "Install Homebrew on Linux : https://docs.brew.sh/Homebrew-on-Linux"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
}
inst_zsh() {
  # switch to zsh to mirror Mac (optional)
  inst zsh
  # change default shell
  chsh -s $(which zsh)

  sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
}
inst_proc() {
  inst procps
}
inst_node() {
  # get Node22 and install it globally
  curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
  sudo apt install nodejs -y

  # make a global npm directory that your user can have access
  # to rather than in /lib where the default is.
  mkdir ~/.npm-global
  npm config set prefix '~/.npm-global'
  
  # update path to ensure you can install and run npm modules from CLI
  echo "export PATH=$HOME/.npm-global/bin:$PATH" >> ~/.zshrc
}
inst_pip() {
  inst python3-pip
}
inst_youtube() {
  inst youtube-dl
}
inst_vlc() {
  inst vlc
}
inst_docker() {
  sh -c "$(curl -fsSL https://get.docker.com)"
}
inst_ollama() {
  upg_ollama
  enablelib ai-ollama
}
upg_ollama() {
  curl -fsSL https://ollama.com/install.sh | sh
}
# Install yt-dlp (was autoinstaller4curl-ytdl.bash, which ran on every shell start from this folder)
instytdl() {
  sudo apt-get update && sudo apt-get -y install curl git python3-pip && pip3 install yt-dlp
}
