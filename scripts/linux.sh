#!/usr/bin/env bash
# Sets up Arch or Ubuntu. bootstrap.sh clones the dotfiles, then runs this with:
#   DOTFILES_WITH                 services to install without asking
#   DOTFILES_ASSUME_YES           true to never ask
#   DOTFILES_SKIP_MANAGED_TOOLS   true to leave out the mise tools
set -Eeuo pipefail
STEP=start
trap 'echo "✗ Setup failed at: $STEP" >&2' ERR

DOTFILES_DIR="${DOTFILES_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export PATH="$HOME/.local/bin:$HOME/.local/share/mise/shims:$PATH"
# Keep mise from reading the config of the folder setup starts in.
cd "$HOME"

SERVICES=(docker tailscale pitchfork t3)
declare -A NAMES=([docker]=Docker [tailscale]=Tailscale [pitchfork]=Pitchfork [t3]='T3 Code')
IS_WSL=false
if grep -qi microsoft /proc/version; then
  IS_WSL=true
  SERVICES+=(wsl_interop)
  NAMES[wsl_interop]='WSL Windows PATH and automount off'
fi
# Only the Lima VM serves the app URLs.
if [[ -x /usr/local/bin/lima-guestagent ]]; then
  SERVICES+=(caddy)
  NAMES[caddy]=Caddy
fi
# Containers have no systemd to run services with.
[[ -d /run/systemd/system ]] || SERVICES=()
NOTES=()
WARNED=false
INTERACTIVE=false
if [[ -t 0 && -t 1 && ${DOTFILES_ASSUME_YES:-false} != true ]]; then
  INTERACTIVE=true
fi

# Output

# gum asks the terminal for its colors, and the replies can leak into the shell.
# It doesn't ask when TERM is screen. Version 2 asks anyway, and its menus ignore
# the space bar.
GUM_VERSION=0.17.0
gum() {
  TERM=screen-256color MISE_GUM_VERSION=$GUM_VERSION command gum "$@"
}

# Prints its last argument. The others are gum style flags.
say() {
  if [[ $INTERACTIVE == true ]]; then
    gum style "$@"
  else
    printf '%s\n' "${*: -1}"
  fi
}

section() {
  STEP="$1"
  say --margin '1 0 0 0' --bold --foreground 99 "▸ $1"
}

ok() {
  say --foreground 82 "$(printf '  ✓ %-22s %s' "$1" "${2:-}")"
}

warn() {
  say --foreground 214 "  ! $1"
  NOTES+=("$1")
  WARNED=true
}

# Runs a command behind a spinner, which prints its output only if it fails.
run() {
  local label="$1"
  STEP="$label"
  shift
  if [[ $INTERACTIVE == true ]]; then
    gum spin --show-error --title "  $label..." -- "$@"
  else
    printf '  %s...\n' "$label"
    "$@"
  fi
}

# The spinner would hide a password prompt, so ask before it starts.
ask_sudo() {
  sudo -n true 2> /dev/null && return
  [[ $INTERACTIVE == true ]] || { echo "✗ sudo needs a password. Run 'sudo -v', then rerun setup." >&2; return 1; }
  sudo -v
}

root() {
  local label="$1"
  shift
  # A caller that handles failure turns off errexit in here.
  ask_sudo || return
  run "$label" sudo "$@"
}

run_installer() {
  local script
  script="$(curl -fsSL --retry 3 "$2")"
  ask_sudo
  run "$1" sh -c "$script"
}

# The first version number a command prints, without letting mise install it.
version() {
  MISE_AUTO_INSTALL=false "$@" 2> /dev/null | grep -oEm1 '[0-9]+(\.[0-9]+)+' | head -n1 || true
}

# Menu

is_ready() {
  case "$1" in
  # Docker Desktop for Windows links its client into WSL and needs no setup here.
  docker) [[ -L /usr/bin/docker ]] || { systemctl is-enabled docker && id -nG "$USER" | grep -w docker; } ;;
  tailscale) systemctl is-enabled tailscaled && tailscale status ;;
  pitchfork) MISE_AUTO_INSTALL=false pitchfork supervisor status ;;
  caddy) systemctl is-active caddy-lab && has_porkbun_keys ;;
  wsl_interop) [[ $(wsl_conf interop.appendWindowsPath) == false && $(wsl_conf automount.enabled) == false ]] ;;
  # The desktop app brings its own server and command. Applying the dotfiles
  # deletes their old t3 script, so T3 Code must then install its command.
  t3)
    [[ -x $HOME/.t3/bin/t3 ]] || {
      [[ -f $HOME/.config/systemd/user/t3code.service && -x $HOME/.local/bin/t3 ]] \
        && ! grep -F 't3 service not installed; run bootstrap.sh' "$HOME/.local/bin/t3"
    }
    ;;
  esac > /dev/null 2>&1
}

row() {
  printf '%-20s %-28s %s' "$@"
}

# Prints the chosen steps, one per line.
choose_steps() {
  local header service tools missing selected
  tools="$(mise ls --global --no-header)"
  missing="$(grep -c '(missing)' <<< "$tools" || true)"
  tools="$(wc -l <<< "$tools")"
  local -a options=("$(row 'Developer tools' "$((tools - missing))/$tools installed" Sync)|tools")
  selected="${options[0]%|*}"
  header="      $(row Tool 'Version / Status' Action)"
  for service in "${SERVICES[@]}"; do
    if is_ready "$service"; then
      header+=$'\n\e[38;5;82m'"    ✓ $(row "${NAMES[$service]}" "$(version "$service" --version)" Ready)"$'\e[0m'
    else
      options+=("$(row "${NAMES[$service]}" 'Not set up' Install)|$service")
      # Docker Desktop is the default on WSL, and the WSL step is a choice.
      [[ $IS_WSL == true && $service == @(docker|wsl_interop) ]] || selected+=",${options[-1]%|*}"
    fi
  done
  gum choose --no-limit --selected "$selected" --label-delimiter '|' \
    --header "$header"$'\n\nChoose setup steps' \
    --cursor-prefix '[ ] ' --selected-prefix '[x] ' --unselected-prefix '[ ] ' "${options[@]}"
}

# Sign-ins

is_signed_in() {
  local status
  case "$1" in
  GitHub) gh auth status ;;
  Tailscale) tailscale status ;;
  Claude) claude auth status ;;
  Codex) codex login status ;;
  # Its exit status is 0 when signed out.
  CodeRabbit) status="$(coderabbit auth status)" && [[ $status != *'signed out'* ]] ;;
  esac > /dev/null 2>&1 < /dev/null
}

# sign_in_row NAME LOGIN [RELOGIN]
sign_in_row() {
  if is_signed_in "$1"; then
    ok "$1" "signed in (relogin: ${3:-$2})"
  else
    say --foreground 196 "$(printf '  ✗ %-22s %s' "$1" "run: $2")"
  fi
}

show_sign_ins() {
  local ssh=''
  section Sign-ins
  sign_in_row GitHub 'gh auth login --web'
  # A plain 'up' does nothing while signed in, and a new sign-in drops the
  # connection that an SSH session uses. It must repeat the settings in use.
  if tailscale debug prefs 2> /dev/null | grep '"RunSSH": true' > /dev/null; then
    ssh=' --ssh'
  fi
  ! command -v tailscale > /dev/null || sign_in_row Tailscale 'sudo tailscale up' \
    "sudo tailscale up --force-reauth --operator=$USER$ssh, not over SSH"
  sign_in_row Claude 'claude auth login'
  sign_in_row Codex 'codex login'
  sign_in_row CodeRabbit 'coderabbit auth login'
}

# Services

setup_docker() {
  # Docker Desktop for Windows owns the engine. Its link dangles while it is stopped.
  [[ ! -L /usr/bin/docker ]] || return 0
  if ! command -v docker > /dev/null; then
    if command -v pacman > /dev/null; then
      root 'Installing Docker' pacman -S --needed --noconfirm docker docker-buildx docker-compose
    else
      run_installer 'Installing Docker' https://get.docker.com
    fi
  fi
  root 'Enabling Docker' systemctl enable --now docker
  if ! id -nG "$USER" | grep -qw docker; then
    root 'Adding you to the docker group' usermod -aG docker "$USER"
    NOTES+=('Log in again to run Docker without sudo.')
  fi
}

setup_tailscale() {
  command -v tailscale > /dev/null || run_installer 'Installing Tailscale' https://tailscale.com/install.sh
  root 'Enabling Tailscale' systemctl enable --now tailscaled
  if ! sudo tailscale status > /dev/null 2>&1; then
    if [[ $INTERACTIVE == false ]] || ! sudo tailscale up; then
      warn "Tailscale isn't signed in. Run 'sudo tailscale up', then rerun setup."
      return
    fi
  fi
  root 'Letting you run Tailscale without sudo' tailscale set --operator="$USER"
  root 'Turning on Tailscale SSH' tailscale set --ssh \
    || warn "Tailscale SSH is off. Check the tailnet's access rules."
}

setup_pitchfork() {
  local ca="$HOME/.local/state/pitchfork/proxy/ca.pem" pitchfork
  run 'Installing Pitchfork' mise install pitchfork
  # Dev servers inherit its PATH, so don't start it through mise's shim.
  pitchfork="$(mise which pitchfork)"
  root 'Keeping your services running after logout' loginctl enable-linger "$USER"
  run 'Enabling Pitchfork at boot' "$pitchfork" boot enable
  "$pitchfork" supervisor status > /dev/null 2>&1 || run 'Starting Pitchfork' "$pitchfork" supervisor start
  # Pitchfork writes its certificate authority shortly after it starts.
  run "Waiting for Pitchfork's certificate" timeout 10 bash -c "until [[ -f '$ca' ]]; do sleep 0.5; done"
  if ! "$pitchfork" proxy status | grep 'Trusted: yes' > /dev/null; then
    root "Trusting Pitchfork's certificate" "$pitchfork" proxy trust
  fi
}

PORKBUN_ENV="$HOME/.config/caddy-lab/env"

has_porkbun_keys() {
  grep -qs '^PORKBUN_API_KEY=.' "$PORKBUN_ENV" && grep -qs '^PORKBUN_API_SECRET_KEY=.' "$PORKBUN_ENV"
}

ask_porkbun_keys() {
  local key secret
  [[ $INTERACTIVE == true ]] || return
  key="$(gum input --password --header 'Porkbun API key')" || return
  secret="$(gum input --password --header 'Porkbun secret API key')" || return
  [[ -n $key && -n $secret ]] || return
  mkdir -p "${PORKBUN_ENV%/*}"
  (umask 077 && printf 'PORKBUN_API_KEY=%s\nPORKBUN_API_SECRET_KEY=%s\n' "$key" "$secret" > "$PORKBUN_ENV.new") \
    && mv -f "$PORKBUN_ENV.new" "$PORKBUN_ENV"
}

# Caddy terminates TLS for the app URLs and proxies to Pitchfork. The config is
# home/dot_config/caddy-lab/Caddyfile.tmpl.
setup_caddy() {
  local caddy="$HOME/.local/bin/caddy" arch=amd64 tmp
  if ! has_porkbun_keys && ! ask_porkbun_keys; then
    warn "Caddy needs the Porkbun API keys. Rerun setup in a terminal and select Caddy to enter them."
    return
  fi
  tmp="$(mktemp -d)"
  # Standard Caddy has no Porkbun plugin. Caddy's download service compiles it
  # in, and 'caddy upgrade' keeps it.
  if ! "$caddy" list-modules 2> /dev/null | grep -x dns.providers.porkbun > /dev/null; then
    [[ $(uname -m) != aarch64 ]] || arch=arm64
    run 'Downloading Caddy' curl -fsSL --retry 3 -o "$tmp/caddy" \
      "https://caddyserver.com/api/download?os=linux&arch=$arch&p=github.com/caddy-dns/porkbun"
    install -D "$tmp/caddy" "$caddy"
  fi
  cat > "$tmp/caddy-lab.service" << EOF
[Unit]
Description=Caddy TLS edge for the app URLs
After=network-online.target tailscaled.service
Wants=network-online.target

[Service]
User=$USER
EnvironmentFile=$PORKBUN_ENV
ExecStart=$caddy run --watch --adapter caddyfile --config $HOME/.config/caddy-lab/Caddyfile
# Caddy binds the Tailscale IP, which appears after tailscaled connects.
Restart=always
RestartSec=5
AmbientCapabilities=CAP_NET_BIND_SERVICE
CapabilityBoundingSet=CAP_NET_BIND_SERVICE
NoNewPrivileges=true

[Install]
WantedBy=multi-user.target
EOF
  root "Installing Caddy's service" install -D -m 644 -t /etc/systemd/system "$tmp/caddy-lab.service"
  root 'Reloading systemd' systemctl daemon-reload
  root 'Enabling Caddy' systemctl enable caddy-lab
  root 'Restarting Caddy' systemctl restart caddy-lab
  rm -r "$tmp"
}

# git config edits INI files by section, and keeps other settings and comments.
wsl_conf() {
  git config -f /etc/wsl.conf --type=bool "$@"
}

setup_wsl_interop() {
  root 'Removing the Windows PATH' git config -f /etc/wsl.conf interop.appendWindowsPath false
  root 'Turning off Windows drive mounts' git config -f /etc/wsl.conf automount.enabled false
  NOTES+=("Run 'wsl.exe --shutdown' on Windows to apply the WSL settings.")
}

setup_t3() {
  local t3="$HOME/.local/bin/t3"
  run_installer 'Installing T3 Code' https://t3.codes/install.sh
  run "Installing T3 Code's service" "$t3" service install
  # sudo changes HOME, so name the folder that holds this user's T3 data.
  root "Preparing T3 Code's browser" "$t3" browser setup --base-dir "$HOME/.t3"
  NOTES+=($'Pair a device, then scan the QR code:\n  t3 pair --tailscale --tailscale-serve-port 8443')
}

main() {
  # A zsh from mise or Nix under $HOME disappears with its tool, and sshd then
  # rejects every login.
  local step choice zsh=/usr/bin/zsh with="${DOTFILES_WITH:-}"
  local -a steps=()
  [[ ${DOTFILES_SKIP_MANAGED_TOOLS:-false} == true ]] || steps=(tools)
  for step in ${with//,/ }; do
    [[ -v NAMES[$step] ]] || { echo "unknown service: $step" >&2; exit 2; }
    steps+=("$step")
  done

  command -v mise > /dev/null || curl -fsSL https://mise.run | sh
  # Use the repo's tool list until the dotfiles link it into place.
  export MISE_CONFIG_DIR="$DOTFILES_DIR/mise-global"
  mise install --quiet "gum@$GUM_VERSION"
  say --border double --border-foreground 212 --padding '1 3' --margin '1 0' \
    --align center --width 44 $'dotfiles\ngithub.com/sahandamini/dotfiles'
  if [[ $INTERACTIVE == true && -z $with ]]; then
    choice="$(choose_steps)"
    mapfile -t steps <<< "$choice"
  fi

  section System
  # The CodeRabbit CLI installer needs unzip.
  if command -v pacman > /dev/null; then
    # No -y: refreshing without a full upgrade can leave Arch partly upgraded.
    root 'Installing base packages' pacman -S --needed --noconfirm base-devel git unzip zsh
  else
    root 'Updating the package index' apt-get -o Acquire::Retries=3 update
    root 'Installing base packages' env DEBIAN_FRONTEND=noninteractive \
      apt-get install -y build-essential git unzip zsh
  fi
  if [[ "$(getent passwd "$USER" | cut -d: -f7)" != "$zsh" ]]; then
    root 'Making Zsh your login shell' usermod -s "$zsh" "$USER"
    NOTES+=('Restart to use Zsh everywhere.')
  fi
  ok Zsh "$(version zsh --version)"
  ok Git "$(version git --version)"
  ok Mise "$(version mise --version)"

  # Before the dotfiles, because Vite+ adds a line to .zshrc and .zshenv.
  if [[ " ${steps[*]} " == *' tools '* ]]; then
    section 'Developer tools'
    mise install
    ok 'Developer tools' 'up to date'
  else
    # The gh-stack script reads this.
    export DOTFILES_SKIP_MANAGED_TOOLS=true
  fi

  section Dotfiles
  if [[ $INTERACTIVE == true ]]; then
    chezmoi --source "$DOTFILES_DIR" apply
  else
    # With no input, this stops at a file you changed and names it.
    chezmoi --source "$DOTFILES_DIR" --no-tty apply < /dev/null
  fi
  unset MISE_CONFIG_DIR
  ok Dotfiles applied

  for step in "${steps[@]}"; do
    [[ -v NAMES[$step] ]] || continue
    section "${NAMES[$step]}"
    WARNED=false
    "setup_$step"
    [[ $WARNED == true ]] || ok "${NAMES[$step]}" "$(version "$step" --version)"
  done

  [[ " ${steps[*]} " != *' tools '* ]] || show_sign_ins

  say --border rounded --border-foreground 82 --padding '0 3' --margin '1 0' '✓ Setup complete'
  for step in "${NOTES[@]}"; do
    say --foreground 214 "$step"
  done
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
  main
fi
