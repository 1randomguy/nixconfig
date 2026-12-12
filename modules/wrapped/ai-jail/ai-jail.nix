{
  inputs,
  self,
  ...
}:
{
  perSystem =
    { pkgs, ... }:
    let
      system = pkgs.stdenv.hostPlatform.system;
      hostUser = "bene";
      pkgs-unstable = import inputs.nixpkgs-unstable {
        inherit (pkgs.stdenv.hostPlatform) system;
        config.allowUnfree = true;
      };

      flakeRegistry = pkgs.writeText "flake-registry.json" (builtins.toJSON {
        version = 2;
        flakes = [
          {
            from = { id = "nixpkgs"; type = "indirect"; };
            to = { type = "path"; path = "${inputs.nixpkgs}"; };
          }
          {
            from = { id = "nixpkgs-unstable"; type = "indirect"; };
            to = { type = "path"; path = "${inputs.nixpkgs-unstable}"; };
          }
        ];
      });

      jail = inputs.jail-nix.lib.extend {
        inherit pkgs;
        basePermissions =
          combinators:
          with combinators;
          [
            base
            (readonly "/nix/store")
            fake-passwd
          ];
      };

      sandboxPackages = with pkgs; [
        git
        bash
        ripgrep
        fd
        jq
        nodejs
        python3
        gcc
        gnumake
        toybox
        htop
        fzf
        lazygit
        dig
        rename
        nix-prefetch-scripts
        direnv
        docker-client
        tmux
        nix
        pkgs-unstable.antigravity-cli
        opencode
        pkgs-unstable.codex
        self.packages.${system}.neovim
        self.packages.${system}.zsh
      ];
    in
    {
      packages.ai-jail = jail "ai-jail" self.packages.${system}.zsh (
        with jail.combinators;
        [
          (add-runtime ''
            AIJ_CDIR=""
            while [ "$#" -gt 0 ]; do
              case "$1" in
                --bind)
                  if [ "$#" -lt 2 ]; then
                    echo "ai-jail: --bind requires a path" >&2
                    exit 1
                  fi
                  if [ ! -e "$2" ]; then
                    echo "ai-jail: --bind: no such path: $2" >&2
                    exit 1
                  fi
                  P="$(realpath "$2")"
                  RUNTIME_ARGS+=(--bind "$P" "$P")
                  shift 2
                  ;;
                --ro-bind)
                  if [ "$#" -lt 2 ]; then
                    echo "ai-jail: --ro-bind requires a path" >&2
                    exit 1
                  fi
                  if [ ! -e "$2" ]; then
                    echo "ai-jail: --ro-bind: no such path: $2" >&2
                    exit 1
                  fi
                  P="$(realpath "$2")"
                  RUNTIME_ARGS+=(--ro-bind "$P" "$P")
                  shift 2
                  ;;
                --docker)
                  if [ ! -e /var/run/docker.sock ]; then
                    echo "ai-jail: --docker: no docker socket on this host" >&2
                    exit 1
                  fi
                  RUNTIME_ARGS+=(--bind /var/run/docker.sock /var/run/docker.sock)
                  shift
                  ;;
                -h | --help)
                  echo "ai-jail - isolated AI sandbox (jail.nix)"
                  echo ""
                  echo "Usage: ai-jail [--bind DIR | --ro-bind DIR | --docker] [DIR ...]"
                  echo ""
                  echo "Options:"
                  echo "  --bind DIR    Bind DIR into the sandbox read-write"
                  echo "  --ro-bind DIR Bind DIR into the sandbox read-only"
                  echo "  --docker      Bind the Docker socket into the sandbox"
                  echo "  -h, --help    Show this help and exit"
                  echo ""
                  echo "Arguments:"
                  echo "  DIR           Paths bound read-write; a directory sets the"
                  echo "                initial working directory (default: ~/Code)"
                  exit 0
                  ;;
                *)
                  if [ -e "$1" ]; then
                    P="$(realpath "$1")"
                    RUNTIME_ARGS+=(--bind "$P" "$P")
                    if [ -d "$1" ]; then
                      AIJ_CDIR="$P"
                    fi
                  fi
                  shift
                  ;;
              esac
            done
            RUNTIME_ARGS+=(--setenv AIJ_CDIR "$AIJ_CDIR")
          '')
          (set-argv [ ])
          (add-pkg-deps sandboxPackages)
          network
          (persist-home "ai-home")
          (add-runtime ''
            mkdir -p "/home/${hostUser}/.local/share/opencode/worktree"
          '')
          (try-rw-bind "/home/${hostUser}/.local/share/opencode/worktree" "/home/${hostUser}/.local/share/opencode/worktree")
          (try-rw-bind "/nix/var/nix/daemon-socket" "/nix/var/nix/daemon-socket")
          (try-rw-bind "/home/${hostUser}/Code" "/home/${hostUser}/Code")
          (try-rw-bind "/home/${hostUser}/nixconfig" "/home/${hostUser}/nixconfig")
          (try-rw-bind "/home/${hostUser}/.gemini" "/home/${hostUser}/.gemini")
          # OpenCode writes service.json and atomic temporary files alongside its config.
          (try-rw-bind "/home/${hostUser}/.config/opencode" "/home/${hostUser}/.config/opencode")
          (try-ro-bind "/etc/gitconfig" "/etc/gitconfig")
          (try-ro-bind "/home/${hostUser}/.gitconfig" "/home/${hostUser}/.gitconfig")
          (set-env "TERM" "xterm-256color")
          (set-env "COLORTERM" "truecolor")
          (set-env "NIX_REMOTE" "daemon")
          (set-env "NIX_PATH" "nixpkgs=${inputs.nixpkgs}")
          (set-env "NIX_CONFIG" ''
            experimental-features = nix-command flakes
            flake-registry = ${flakeRegistry}
          '')
          (set-env "LANG" "en_US.UTF-8")
          (set-env "LC_ALL" "en_US.UTF-8")
          (set-env "LOCALE_ARCHIVE" "${pkgs.glibcLocales}/lib/locale/locale-archive")
          no-new-session
          (wrap-entry
            (entry: ''
              echo "========================================================"
              echo " Isolated AI Sandbox (jail.nix)"
              echo " Usage: ai-jail [--bind DIR | --ro-bind DIR | --docker | --help | DIR ...]"
              echo "========================================================"
              if [ -n "$AIJ_CDIR" ]; then
                if ! cd "$AIJ_CDIR" 2>/dev/null; then
                  echo "ai-jail: could not cd to $AIJ_CDIR, starting in ~/Code" >&2
                  cd "/home/${hostUser}/Code" 2>/dev/null || true
                fi
              else
                cd "/home/${hostUser}/Code" 2>/dev/null || true
              fi
              exec ${entry} -i
            ''))
        ]
      );
    };
}
