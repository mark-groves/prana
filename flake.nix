{
  description = "Pure safe Blood Linux hardware companion, diagnostics, cockpit, LVFS/UEFI firmware staging, and power/thermal controls";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      version = "0.3.0";

      # Prebuilt portable x86_64-linux release package.
      # After cutting the v0.3.0 GitHub Release, update `hash` using:
      #   nix hash convert --hash-algo sha256 --to sri <hex-sha256-from-SHA256SUMS.txt>
      # To build from source locally instead, enter `nix develop` with Blood v0.0.30 on PATH and run:
      #   BLOOD_CPU=generic blood build --opt z --lto thin -o ./prana
      prana = pkgs.stdenv.mkDerivation {
        pname = "prana";
        inherit version;

        src = pkgs.fetchurl {
          url = "https://github.com/mark-groves/prana/releases/download/v${version}/prana-linux-x86_64.tar.gz";
          hash = "sha256-fxxoaaJVFvkH74GKQ+DnZKD4AbDgYbDyetUSSQqqCNs=";
        };

        sourceRoot = ".";

        nativeBuildInputs = [ pkgs.autoPatchelfHook ];
        buildInputs = [ pkgs.stdenv.cc.cc.lib ];

        dontConfigure = true;
        dontBuild = true;

        installPhase = ''
          runHook preInstall
          install -Dm755 prana "$out/bin/prana"
          install -Dm644 docs/prana.1 "$out/share/man/man1/prana.1"
          install -Dm644 completions/prana.bash "$out/share/bash-completion/completions/prana"
          install -Dm644 completions/_prana "$out/share/zsh/site-functions/_prana"
          install -Dm644 completions/prana.fish "$out/share/fish/vendor_completions.d/prana.fish"
          install -Dm644 skill/SKILL.md "$out/share/prana/skill/SKILL.md"
          install -Dm755 hooks/battery-low-prana.sh "$out/share/prana/hooks/battery-low-prana.sh"
          install -Dm755 hooks/prana-display-ac.sh "$out/share/prana/hooks/prana-display-ac.sh"
          install -Dm644 LICENSE "$out/share/licenses/prana/LICENSE"
          runHook postInstall
        '';

        meta = with pkgs.lib; {
          description = "Linux hardware companion, diagnostics, cockpit, LVFS/UEFI firmware staging, and power/thermal controls";
          homepage = "https://github.com/mark-groves/prana";
          license = licenses.mit;
          platforms = [ "x86_64-linux" ];
          mainProgram = "prana";
        };
      };
    in
    {
      packages.${system} = {
        default = prana;
        inherit prana;
      };

      devShells.${system}.default = pkgs.mkShell {
        packages = with pkgs; [
          clang
          lld
          jq
          curl
          openssl
          libarchive
        ];

        shellHook = ''
          echo "prana devShell ready (clang, lld, jq, curl, openssl, libarchive)."
          echo "Ensure Blood v0.0.30 is on PATH, then run: blood check && blood lint --offline && blood test"
        '';
      };
    };
}
