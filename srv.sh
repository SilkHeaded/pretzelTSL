#!/bin/bash
VERSION="1.0.1"
URL=""
R="\e[0m"
BOLD="\e[1m"
ITALIC="\e[3m"
UNDERLINE="\e[4m"
DIM="\e[2m"
RED="\e[31m"
GREEN="\e[32m"
YELLOW="\e[33m"
BLUE="\e[34m"
MAGENTA="\e[35m"
CYAN="\e[36m"
WHITE="\e[37m"
BRIGHT_RED="\e[91m"
BRIGHT_GREEN="\e[92m"
BG_RED="\e[41m"
BG_GREEN="\e[42m"
BG_BLUE="\e[44m"
ORANGE="\e[38;2;255;165;0m"

filedir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &> /dev/null && pwd)
vardir="$filedir/var"

if [ "$(id -u)" -ne 0 ]; then
  echo "error: must be run as root: run \"sudo /bin/bash $filedir/srv.sh\"" >&2
  exit 1
fi

if [ -n "$1" ]; then
    case "$1" in
        regen-config)
            if [ -f "$vardir" ]; then
                read -rp "$vardir exists, overwrite? [y/N] " yn
                [[ $yn == [yY] ]] || exit 0
            fi
            cat > "$vardir" <<'010001010100111101000110'
check="exists"                      # do not change

c_interface=""                      # set to none (recommended) to choose the interface
c_ip="1.1.1.1"                      # to check network
i_editor="vim"                      # editing a file
i_seditor="nano -liEBm -T 4"
i_viewer="nano -vlwc"               # viewing a file
c_upgrader="topgrade"               # the upgrader, like pacman -Syu, or apt update
s_brightness="default"              # set brightness, set to "default" for default, or set to 21% or something like that
top="htop"                          # set the top for top command
u_check="false"                     # check for a new version on start
s_audio="mute"                      # set volume, set to mute if no audio

servicefunctionality="false"        # turn on services on start/shutdown

# services to start on boot, do not enter if none
SERVICES=(
)

# services to stop on shutdown, do not enter if none
SERVICES_STOP=(
)

010001010100111101000110
            [ -f "$vardir" ] && source "$vardir"
            if [[ $check == "exists" ]]; then
                echo "regenerated at $vardir, contents:"
                echo "------------------------------------------------------------------------------"
                cat "$vardir"
                echo "------------------------------------------------------------------------------"
                exit 0
            else
                echo "manual intervention needed, not able to write"
                exit 1
            fi
            ;;
        *) echo "run as-is unless doing what instructed"; exit 1 ;;
    esac
fi

dependencies_p=(topgrade nano bash fzf figlet lolcat)
for dep in "${dependencies_p[@]}"; do
    command -v "$dep" &>/dev/null || echo "[warning] missing dependency: $dep"
done

clear
txt="$(figlet -f small "pretzelTSL" | lolcat -tfS 09814370 -p 6)"

error() {
    echo -e "[\e[91;1mcrash\e[0m] $1"; exit 1
}

warn() {
    echo -e "[\e[38;2;255;165;1mwarning\e[0m] $1"
}

k() {
    echo -e "[\e[32;1mok\e[0m] $1"
}

div() {
    echo -e " ${BOLD}----------${R} $1 ${BOLD}----------${R} "
}

info() {
    echo -e "[${BOLD}info${R}] $1"
}

att() {
    echo -e "  \e[34m...\e[0m $1"
}

if [ -f /etc/os-release ]; then
    . /etc/os-release
    info "on $PRETTY_NAME ($ID)"
else
    warn "nothing in /etc/os-release, won't break the script, but may not show correct distro/id"
fi

[ -f "$vardir" ] && source "$vardir"
if [[ $check == "exists" ]]; then
    k "loaded the config files ($vardir)"
else
    error "could not load config file \"$vardir\", please place the var file in that directory or create a new one: \"/bin/bash $filedir/srv.sh regen-config\""
fi

if [[ -z "$c_interface" || "$c_interface" == "none" ]]; then
    echo "----------------------------------------------------------"
    ip -br -c link | column -t
    echo "----------------------------------------------------------"

    c_interface=$(ip -o link show | awk -F': ' '{print $2}' | sed 's/@.*//' | fzf --height=40% --border --prompt="select server interface " --header="arrow keys to navigate, enter to select")

    if [[ -z "$c_interface" ]]; then
        error "no iface selected :("
    fi
fi

if ip link show dev "$c_interface" | grep -q '<[^>]*UP'; then
    IP_ADDR=$(ip -4 addr show dev "$c_interface" | awk '/inet / {print $2; exit}')
    k "$c_interface is UP on ${IP_ADDR:-no IPv4 address}"
    if ping -c 1 -W 1 "$c_ip" >/dev/null 2>&1; then
        k "connected to network, currently connected to $(iw dev "$c_interface" link | sed -n 's/.*SSID: //p') (pinged $c_ip)"
    else
        warn "SSID not found / working or internet not up connection. check with nmtui or wpa_supplicant. here is the outlook, may take a while... \n $(nmcli -f SSID,CHAN,SIGNAL dev wifi list)"
    fi
else
    warn "$c_interface is DOWN"
fi

cins() {

unset p_inst p_rem p_ser p_ch p_is

# AUR helpers refuse to run as root, so run them as the invoking user
AUR_RUN=""
[ -n "$SUDO_USER" ] && AUR_RUN="sudo -u $SUDO_USER"

if command -v paru &>/dev/null; then
    p_inst="$AUR_RUN paru -S --noconfirm --needed"
    p_rem="$AUR_RUN paru -Rns --noconfirm"
    p_ser="$AUR_RUN paru -Ss"
    p_ch="pacman -Si"
    p_is="pacman -Q"
elif command -v yay &>/dev/null; then
    p_inst="$AUR_RUN yay -S --noconfirm --needed --answerclean None --answerdiff None --answeredit None"
    p_rem="$AUR_RUN yay -Rns --noconfirm"
    p_ser="$AUR_RUN yay -Ss"
    p_ch="pacman -Si"
    p_is="pacman -Q"
elif command -v pikaur &>/dev/null; then
    p_inst="$AUR_RUN pikaur -S --noconfirm --needed"
    p_rem="$AUR_RUN pikaur -Rns --noconfirm"
    p_ser="$AUR_RUN pikaur -Ss"
    p_ch="pacman -Si"
    p_is="pacman -Q"
elif command -v trizen &>/dev/null; then
    p_inst="$AUR_RUN trizen -S --noconfirm --needed"
    p_rem="$AUR_RUN trizen -Rns --noconfirm"
    p_ser="$AUR_RUN trizen -Ss"
    p_ch="pacman -Si"
    p_is="pacman -Q"
elif command -v pacman &>/dev/null; then
    p_inst="sudo pacman -S --noconfirm --needed"
    p_rem="sudo pacman -Rns --noconfirm"
    p_ser="pacman -Ss"
    p_ch="pacman -Si"
    p_is="pacman -Q"
elif command -v apt-get &>/dev/null; then
    p_inst="sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y"
    p_rem="sudo env DEBIAN_FRONTEND=noninteractive apt-get remove -y"
    p_ser="apt-cache search"
    p_ch="apt-cache show"
    p_is="dpkg-query -W -f=\${Status}"
elif command -v apt &>/dev/null; then
    p_inst="sudo env DEBIAN_FRONTEND=noninteractive apt install -y"
    p_rem="sudo env DEBIAN_FRONTEND=noninteractive apt remove -y"
    p_ser="apt search"
    p_ch="apt-cache show"
    p_is="dpkg-query -W -f=\${Status}"
elif command -v dnf5 &>/dev/null; then
    p_inst="sudo dnf5 install -y"
    p_rem="sudo dnf5 remove -y"
    p_ser="dnf5 search"
    p_ch="dnf5 repoquery --available"
    p_is="rpm -q"
elif command -v dnf &>/dev/null; then
    p_inst="sudo dnf install -y"
    p_rem="sudo dnf remove -y"
    p_ser="dnf search"
    p_ch="dnf repoquery --available"
    p_is="rpm -q"
elif command -v yum &>/dev/null; then
    p_inst="sudo yum install -y"
    p_rem="sudo yum remove -y"
    p_ser="yum search"
    p_ch="yum info"
    p_is="rpm -q"
elif command -v zypper &>/dev/null; then
    p_inst="sudo zypper --non-interactive install -y"
    p_rem="sudo zypper --non-interactive remove -y"
    p_ser="zypper search"
    p_ch="zypper info"
    p_is="rpm -q"
elif command -v apk &>/dev/null; then
    p_inst="sudo apk add --no-progress"
    p_rem="sudo apk del"
    p_ser="apk search"
    p_ch="apk search -e"
    p_is="apk info -e"
elif command -v xbps-install &>/dev/null; then
    p_inst="sudo xbps-install -Sy"
    p_rem="sudo xbps-remove -Ry"
    p_ser="xbps-query -Rs"
    p_ch="xbps-query -R"
    p_is="xbps-query"
elif command -v emerge &>/dev/null; then
    p_inst="sudo emerge --ask=n"
    p_rem="sudo emerge --unmerge"
    p_ser="emerge --search"
    p_ch="emerge --search"
    p_is="qlist -I"
elif command -v urpmi &>/dev/null; then
    p_inst="sudo urpmi --auto"
    p_rem="sudo urpme --auto"
    p_ser="urpmq --fuzzy"
    p_ch="urpmq"
    p_is="rpm -q"
elif command -v eopkg &>/dev/null; then
    p_inst="sudo eopkg install -y"
    p_rem="sudo eopkg remove -y"
    p_ser="eopkg search"
    p_ch="eopkg info"
    p_is="eopkg list-installed"
elif command -v pkgin &>/dev/null; then
    p_inst="sudo pkgin -y install"
    p_rem="sudo pkgin -y remove"
    p_ser="pkgin search"
    p_ch="pkg_info"
    p_is="pkg_info"
elif command -v pkg &>/dev/null; then
    p_inst="sudo pkg install -y"
    p_rem="sudo pkg delete -y"
    p_ser="pkg search"
    p_ch="pkg info"
    p_is="pkg info"
elif command -v pkg_add &>/dev/null; then
    p_inst="doas pkg_add -I"
    p_rem="doas pkg_delete"
    p_ser="pkg_info -Q"
    p_ch="pkg_info -Q"
    p_is="pkg_info"
elif command -v flatpak &>/dev/null; then
    p_inst="flatpak install --noninteractive -y"
    p_rem="flatpak uninstall --noninteractive -y"
    p_ser="flatpak search"
    p_ch="flatpak remote-info"
    p_is="flatpak info"
elif command -v brew &>/dev/null; then
    p_inst="brew install"
    p_rem="brew uninstall"
    p_ser="brew search"
    p_ch="brew info"
    p_is="brew list --versions"
elif command -v port &>/dev/null; then
    p_inst="sudo port install"
    p_rem="sudo port uninstall"
    p_ser="port search"
    p_ch="port info"
    p_is="port installed"
elif command -v guix &>/dev/null; then
    p_inst="guix install"
    p_rem="guix remove"
    p_ser="guix search"
    p_ch="guix show"
    p_is="guix package -I"
elif command -v snap &>/dev/null; then
    p_inst="sudo snap install"
    p_rem="sudo snap remove"
    p_ser="snap find"
    p_ch="snap info"
    p_is="snap list"
elif command -v nix &>/dev/null; then
    warn "NixOS/Nix p_inst is NOT suitable due to profiles being a problematic issue, you cannot do add or rem, but search is still allowed"
    p_inst=""
    p_rem=""
    p_ser="nix search nixpkgs"
    p_ch="nix eval nixpkgs#"
    p_is=""
fi
  if [ -z "$p_inst" ] && [ -z "$p_rem" ] && [ -z "$p_ser" ] && [ -z "$p_ch" ] && [ -z "$p_is" ]; then
    error "no package manager found. manually set them in $vardir"
  fi
}

ainst() {
    for package in "$@"; do
        if $p_is "$package" &>/dev/null; then
            k "$package is already installed"
        elif $p_ch "$package" &>/dev/null; then
            att "installing $package.,."
            if $p_inst "$package"; then
                k "$package installed"
            else
                warn "failed to install package"
            fi

        else
            warn "$package was not found in repositories :("
        fi
    done
}

csrv() {
    local SERVICE="$1"
    local INIT

    if command -v systemctl &>/dev/null; then
        INIT="systemd"
        info "systemd (or the systemctl command) being used"
    elif command -v rc-service &>/dev/null; then
        INIT="openrc"
        info "openrc (or rc-service/rc-update command) being used"
    else
        warn "no supported service manager found, please manually activate these"
        return 1
    fi

    case "$INIT" in
        systemd)
            if ! systemctl list-unit-files "${SERVICE}.service" --no-legend 2>/dev/null | grep -q .; then
                warn "service '$SERVICE' was not found"
                return 1
            fi

            if systemctl is-active --quiet "$SERVICE"; then
                k "service '$SERVICE' is running"
                return 0
            fi

            warn "service '$SERVICE' is not running. attempting restart..."

            if systemctl restart "$SERVICE" && systemctl is-active --quiet "$SERVICE"; then
                k "service '$SERVICE' successfully restarted"
                return 0
            fi
            ;;

        openrc)
            if ! rc-service "$SERVICE" status &>/dev/null && \
               ! rc-update show 2>/dev/null | grep -qw "$SERVICE"; then
                warn "service '$SERVICE' was not found"
                return 1
            fi

            if rc-service "$SERVICE" status &>/dev/null; then
                k "service '$SERVICE' is running"
                return 0
            fi

            warn "service '$SERVICE' is not running. attempting restart..."

            if rc-service "$SERVICE" restart && rc-service "$SERVICE" status &>/dev/null; then
                k "service '$SERVICE' successfully restarted"
                return 0
            fi
            ;;
    esac

    warn "failed to restart service \"$SERVICE\""; return 1

}
x_remote_version() {
    sed -n 's/^VERSION="\(.*\)"/\1/p' | head -n1
}

# quiet check at startup (call it once before the loop, after the var file loads)
x_checkupdate() {
    [[ $u_check == "true" && -n $u_url ]] || return 0
    command -v curl &>/dev/null || return 0
    local remote
    remote=$(curl -fsSL --max-time 3 "$u_url" 2>/dev/null | x_remote_version)
    [ -z "$remote" ] && return 0
    if [ "$remote" != "$VERSION" ] && \
       [ "$(printf '%s\n%s\n' "$VERSION" "$remote" | sort -V | tail -n1)" = "$remote" ]; then
        info "pretzel $remote is available (you have $VERSION), run: selfup"
    fi
}

# selfup: download the new srv.sh, sanity check it, back up, swap, restart
x_selfupdate() {
    local self="$filedir/srv.sh" tmp remote yn

    [ -z "$u_url" ] && { warn "set u_url in $vardir (raw https link to srv.sh)"; return 1; }
    [[ $u_url == https://* ]] || { warn "u_url must be https, this script runs as root"; return 1; }
    command -v curl &>/dev/null || { warn "curl not installed (try: add curl)"; return 1; }
    [ -w "$self" ] || { warn "can't write to $self"; return 1; }

    tmp=$(mktemp) || return 1
    att "downloading $u_url"
    if ! curl -fsSL --max-time 15 "$u_url" -o "$tmp"; then
        warn "download failed"; rm -f "$tmp"; return 1
    fi

    # refuse anything that isn't a valid bash script
    if ! head -n1 "$tmp" | grep -q '^#!.*bash'; then
        warn "that doesn't look like a bash script, aborting"; rm -f "$tmp"; return 1
    fi
    if ! bash -n "$tmp" 2>/dev/null; then
        warn "downloaded script has syntax errors, aborting"; rm -f "$tmp"; return 1
    fi

    if cmp -s "$tmp" "$self"; then
        k "already up to date ($VERSION)"; rm -f "$tmp"; return 0
    fi

    remote=$(x_remote_version < "$tmp")
    info "installed: $VERSION, available: ${remote:-unknown}"

    read -rp "show diff? [y/N] " yn
    [[ $yn == [yY] ]] && diff -u "$self" "$tmp" | ${PAGER:-less -R}

    read -rp "install the update? [y/N] " yn
    if [[ $yn != [yY] ]]; then
        info "cancelled"; rm -f "$tmp"; return 0
    fi

    # backup, then swap in via a new file so the running script isn't edited in place
    local bak="$self.bak.$(date +%Y%m%d-%H%M%S)"
    cp -a "$self" "$bak" && info "backup at $bak"
    cat "$tmp" > "$self.new" && chmod --reference="$self" "$self.new" && mv "$self.new" "$self" \
        || { warn "swap failed, your original is untouched"; rm -f "$tmp" "$self.new"; return 1; }
    rm -f "$tmp"

    k "updated to ${remote:-new version}, restarting"
    exec /bin/bash "$self"
}

if [[ $servicefunctionality == "true" ]]; then
    for service in "${SERVICES[@]}"; do
        [[ -z $services ]] && continue
        csrv "$service"
    done
fi

x_bright() {
    local val="${1:-$s_brightness}"
    [[ $val =~ ^[0-9]+$ ]] && val="${val}%"
    if command -v brightnessctl &>/dev/null; then
        brightnessctl set "$val" && k "brightness set to $val"
    else
        echo "brightnessctl not installed (try: add brightnessctl)"
    fi
}

if [[ $s_brightness != "default" ]]; then
    x_bright
fi

if [[ $s_audio != "mute" ]]; then
    if command -v pactl &>/dev/null; then
        pactl set-sink-mute @DEFAULT_SINK@ 0 &>/dev/null
        pactl set-sink-volume @DEFAULT_SINK@ $s_audio &>/dev/null
        k "set volume to $s_audio via pactl"
    fi
else
    if command -v pactl &>/dev/null; then
        pactl set-sink-mute @DEFAULT_SINK@ 1 &>/dev/null
        k "set volume mute via pactl"
    fi
fi

# -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- commands -- -- -- -- -- -- -- -- -- -- -- -- -- -- --
x_usage() { warn "usage: $1"; return 1; }

# myip: local addresses + public ip
x_myip() {
    info "local:  $(ip -4 -br addr | awk '$1!="lo"{printf "%s=%s  ", $1, $3}')"
    if command -v curl &>/dev/null; then
        local pub
        pub=$(curl -fsS --max-time 3 https://ifconfig.me 2>/dev/null)
        [ -n "$pub" ] && info "public: $pub" || warn "couldn't get public ip (offline?)"
    else
        warn "curl not installed, skipping public ip"
    fi
}

# procs [cpu|mem]: top 10 processes
x_procs() {
    local key="-%cpu"
    [ "$1" = "mem" ] && key="-%mem"
    ps aux --sort="$key" | head -n 11
}

# kill <name|pid>: confirm before killing
x_kill() {
    [ -z "$1" ] && { x_usage "kill <name|pid>"; return 1; }
    local pids
    if [[ $1 =~ ^[0-9]+$ ]]; then
        pids="$1"
    else
        pids=$(pgrep -x "$1" | paste -sd,)
    fi
    [ -z "$pids" ] && { warn "no process matching '$1'"; return 1; }
    ps -o pid,user,etime,cmd -p "$pids"
    read -rp "kill these? [y/N] " yn
    if [[ $yn == [yY] ]]; then
        kill ${pids//,/ } && k "sent SIGTERM"
    else
        info "cancelled"
    fi
}

# port <n>: what's using a port
x_port() {
    [ -z "$1" ] && { x_usage "port <number>"; return 1; }
    ss -tulpn | awk -v p="$1" 'NR==1 || $5 ~ (":" p "$")'
}

# bak <file>: timestamped backup next to the original
x_bak() {
    [ -f "$1" ] || { warn "file not found: $1"; return 1; }
    local dest="$1.bak.$(date +%Y%m%d-%H%M%S)"
    cp -a "$1" "$dest" && k "backed up to $dest"
}

# view / edit <file>: use the viewer/editor from the var file
x_view() { [ -z "$1" ] && { x_usage "view <file>"; return 1; }; $i_viewer "$1"; }
x_edit() { [ -z "$1" ] && { x_usage "edit <file>"; return 1; }; $i_editor "$1"; }

# tailf <file>: follow a file (ctrl+c to stop, needs the INT trap, see notes)
x_tailf() {
    [ -f "$1" ] || { warn "file not found: $1"; return 1; }
    tail -n 30 -f "$1"
}

# find [dir]: fuzzy-find a file with fzf, opens it in the viewer
x_find() {
    local sel
    sel=$(find "${1:-.}" -type f 2>/dev/null | fzf --height=40% --border --prompt="file > " --header="enter to view, esc to cancel")
    [ -n "$sel" ] && $i_viewer "$sel"
}

# sizes [dir]: biggest things in a directory
x_sizes() {
    du -h --max-depth=1 "${1:-.}" 2>/dev/null | sort -h | tail -n 16
}

# disks: block devices and mounts
x_disks() {
    lsblk -f
}

# ping [host]: 4 pings, defaults to c_ip
x_ping() {
    ping -c 4 "${1:-$c_ip}"
}

# dns <host>: resolve a name
x_dns() {
    [ -z "$1" ] && { x_usage "dns <hostname>"; return 1; }
    if command -v dig &>/dev/null; then
        dig +short "$1"
    elif command -v nslookup &>/dev/null; then
        nslookup "$1"
    else
        getent hosts "$1" || warn "couldn't resolve $1"
    fi
}

# wifi: scan nearby networks
x_wifi() {
    if command -v nmcli &>/dev/null; then
        nmcli -f SSID,CHAN,SIGNAL,SECURITY dev wifi list
    elif command -v iw &>/dev/null; then
        iw dev "$c_interface" scan | grep -E 'SSID|signal'
    else
        warn "need nmcli or iw for scanning"
    fi
}

x_switchshell() {
  local target_shell=$(which "$1" 2>/dev/null)
  if [[ -z "$target_shell" ]]; then
    echo "error: shell '$1' not found in PATH."
    return 1
  fi

  if [[ "$EUID" -eq 0 ]] || [[ -n "$2" && "$2" == "root" ]]; then
    sudo chsh -s "$target_shell" root
    echo "root shell changed to $target_shell."
  else
    chsh -s "$target_shell"
    echo "Current user shell changed to $target_shell."
  fi
}

# failed: services that crashed
x_failed() {
    case "$INIT_SYS" in
        systemd) systemctl --failed --no-pager ;;
        openrc)  rc-status --crashed ;;
        *)       warn "no supported service manager" ;;
    esac
}

# svcs: running services
x_svcs() {
    case "$INIT_SYS" in
        systemd) systemctl list-units --type=service --state=running --no-pager ;;
        openrc)  rc-status ;;
        *)       warn "no supported service manager" ;;
    esac
}

# cron: root crontab and timers
x_cron() {
    crontab -l 2>/dev/null || info "no root crontab"
    if [ "$INIT_SYS" = "systemd" ]; then
        div "TIMERS"
        systemctl list-timers --no-pager
    fi
}

# temp: cpu/board temperatures
x_temp() {
    if command -v sensors &>/dev/null; then
        sensors
    else
        local found=0 z
        for z in /sys/class/thermal/thermal_zone*/temp; do
            [ -r "$z" ] || continue
            found=1
            info "$(basename "$(dirname "$z")"): $(( $(cat "$z") / 1000 ))C"
        done
        [ "$found" -eq 0 ] && warn "no sensors found (try: add lm_sensors)"
    fi
}

# time: date, timezone, ntp sync state
x_time() {
    if command -v timedatectl &>/dev/null; then
        timedatectl
    else
        date
    fi
}

# host [newname]: show or change hostname
x_host() {
    if [ -z "$1" ]; then
        hostname
    elif command -v hostnamectl &>/dev/null; then
        hostnamectl set-hostname "$1" && k "hostname is now $1"
    else
        hostname "$1" && k "hostname is now $1 (until reboot)"
    fi
}


x_howto() {
  local guiee="$(command -v "$1" 2>/dev/null) || return 1).txt"
  if [[ -f "$guiee" ]]; then
    cat "$guiee"
  else
    echo "file not found: $guiee, make a new guide in"
    return 1
  fi
}

# adduser <name> / deluser <name>  (uses useradd, so not busybox/alpine)
x_adduser() {
    local u="$1"
    [ -z "$u" ] && { x_usage "adduser <name>"; return 1; }
    id "$u" &>/dev/null && { warn "$u already exists"; return 1; }
    useradd -m -s /bin/bash "$u" && k "created $u" && passwd "$u"
}

x_deluser() {
    local u="$1" c
    [ -z "$u" ] && { x_usage "deluser <name>"; return 1; }
    id "$u" &>/dev/null || { warn "no such user: $u"; return 1; }
    [ "$u" = "root" ] && { warn "not deleting root"; return 1; }
    read -rp "type '$u' to delete the user AND their home dir: " c
    [ "$c" = "$u" ] || { info "cancelled"; return 0; }
    userdel -r "$u" && k "deleted $u"
}

# banner: reprint the logo
x_banner() {
    echo "$txt"
}

echo "$txt"
cat <<'010001010100111101000110'
welcome to Pretzel. 
help for help
configurations are located in the var file 

1. install services/packages with add "example"
2. remove with rem "example"
3. search if a service is active with ser "example"
4. and more commands!
check with "help" if help is needed.

010001010100111101000110
while read -r -p "> " -a rest; do
    ch="${rest[0]}"
    rest=("${rest[@]:1}")
    case $ch in
        exit|quit|q|ex|qa|imout) exit 0 ;;
        install) ainst $@ ;;
        cd|direnter|dir) cd "${rest[0]:-$HOME}" || warn "no such directory" ;;
        ls|ll|sl) ls --color=auto -lah "${rest[@]}" ;;
        pwd) pwd ;;
        myip|ip|ifconfig|ipconfig|ifcon) x_myip ;;
        ping|pong) x_ping "${rest[@]}" ;;
        dns)  x_dns "${rest[@]}" ;;
        wifi|router|wf) x_wifi ;;
        port) x_port "${rest[@]}" ;;
        procs|ps) x_procs "${rest[@]}" ;;
        kill|oof|processkill|kl) x_kill "${rest[@]}" ;;
        failed|fail|servicecrash) x_failed ;;
        listservices) x_svcs ;;
        cron|wire|send|filetrans) x_cron ;;
        view) x_view "${rest[@]}" ;;
        edit) x_edit "${rest[@]}" ;;
        backup) x_bak "${rest[@]}" ;;
        tailf|follow) x_tailf "${rest[@]}" ;;
        find) x_find "${rest[@]}" ;;
        sizes) x_sizes "${rest[@]}" ;;
        disks) x_disks ;;
        tempatures) x_temp ;;
        brightness|br) x_bright "${rest[@]}" ;;
        time|date|td) x_time ;;
        hostname) x_host "${rest[@]}" ;;
        adduser) x_adduser "${rest[@]}" ;;
        deluser) x_deluser "${rest[@]}" ;;
        banner) x_banner ;;
        update|upd)      x_selfupdate ;;
        top|pro|btop|htop|gotop) $top ;;
        ncdu) sudo ncdu -xe --group-directories-first --confirm-quit --exclude-kernfs / ;;
        ff|neofetch|fastfetch|fast) fastfetch ;;
        bashrc|bashconfig) $x_edit ~/.bashrc ;;
        pacnumber|numberpkg) pacman -Q | wc -l ;;
        switchshell) x_switchshell "${rest[@]}" ;;
        config) x_edit $filedir/c.txt ;;
        help) x_view "$filedir/help.txt" ;;
        "/") ${rest[@]} ;;
        "") ;;
        *) echo "pretzel: $ch: command not found, run bash commands like \"/(bash)\"" ;;
    esac
done
