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
i_editor="nano -liEBm -T 4"         # editing a file
i_viewer="nano -vlwc"               # viewing a file
c_upgrader="topgrade"               # the upgrader, like pacman -Syu, or apt update
s_brightness="50%"                  # set brightness

servicefunctionality="true"         # turn on services on start/shutdown

# services to start on boot, do not enter if none
SERVICES=(
# "sshd"
)

# services to stop on shutdown, do not enter if none
SERVICES_STOP=(
# "sshd"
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
echo "$(figlet -f small "pretzelTSL" | lolcat -tfS 09814370 -p 6)"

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
