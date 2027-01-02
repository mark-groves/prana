# Prana

Prana helps you find out why your Linux laptop runs hot or drains its battery.
If the manufacturer's control panel only runs on Windows, Prana shows which
settings Linux exposes and lets you change them from the terminal.

[Install Prana](#try-it-on-your-machine) · [Troubleshoot a problem](docs/troubleshooting.md) · [Look up a command](docs/cli-reference.md)

## Why is my graphics card still awake?

Suppose your battery drains faster when you plug in a monitor, even with
all your games closed. On a simulated laptop with two graphics cards,
`prana status` shows this line.

```text
dGPU   : active (control=auto) | clients=0 (unreadable=0)
```

The dedicated graphics card is awake, but Prana found no apps using it.
Run `prana explain` to find out what else might be keeping it busy. In this
example, it reports `GPU_DISPLAY_WIRED_WAKE`. The monitor port connects
directly to the card, so it has to stay awake to drive the display.

On this laptop, Prana lists two ports that use the integrated graphics.
Try one of them, let the laptop settle, then run `prana status` again. Look
for `suspended` on the `dGPU` line.

## Try it on your machine

The [Linux release](https://github.com/mark-groves/prana/releases/tag/v0.3.0)
runs on x86-64 laptops and desktops with glibc. You can run the first checks
without `sudo` or a background service.

This Bash script checks the download against the release checksum, then
installs Prana in `~/.local/bin` for your account. It replaces any existing
copy there.

```bash
(
  set -e
  work=$(mktemp -d)
  trap 'rm -rf -- "$work"' EXIT
  cd "$work" || exit 1
  url=https://github.com/mark-groves/prana/releases/download/v0.3.0
  curl -fsSLO "$url/prana-linux-x86_64.tar.gz"
  curl -fsSLO "$url/SHA256SUMS.txt"
  sha256sum -c SHA256SUMS.txt
  tar -xzf prana-linux-x86_64.tar.gz
  install -Dm755 prana "$HOME/.local/bin/prana"
)
```

Once installation succeeds, run these checks in the same terminal.

```sh
export PATH="$HOME/.local/bin:$PATH"
prana status
prana explain
```

`status` shows what the machine is doing now. `explain` suggests likely causes
and shows the readings behind each one. Neither command changes your settings.
If you see `needs_root`, Prana couldn't read part of the system with your
current permissions. The rest of the report is still useful.

The `export` command sets the search path for this session. If a new terminal
can't find Prana or shows an older version, add the same line to your shell's
startup file. Run `prana --version` and `prana --help` to check.

Run `prana fix` to review suggestions without applying them. For optional
extras such as shell completions, `prana setup` shows what it would install.

<details>
<summary>Arch Linux, Nix, and source builds</summary>

- On Arch, the [prana-bin package recipe](https://github.com/mark-groves/prana/blob/main/packaging/aur/PKGBUILD) installs the
  binary, shell completions, and manual page.
- With Nix, try `nix run github:mark-groves/prana -- status`.
- To build from a checkout, install the [build tools](CONTRIBUTING.md) and run
  `BLOOD_CPU=generic blood build --opt z --lto thin -o prana`, then `./prana status`.

</details>

## What can I change?

Prana uses the drivers you already have. Run `prana ctl status` and look under
`Access`. You can change settings marked `writable`. For `needs_root`, see
the [permissions guide](docs/udev-rules.md). If the control is missing,
check whether your [model and driver expose it](docs/troubleshooting.md#missing-controls-and-permissions).

If the model line says `non-target`, you can still use standard Linux controls.
That label refers to a check for one Lenovo model.

For example, if your laptop supports a charge limit, preview stopping at 80%.

```sh
prana ctl charge-end-threshold 80 --dry-run
```

Check `Before` and `Target`. The [charge limit example](docs/troubleshooting.md#stop-charging-at-80)
shows how to apply the change and restore your original setting.

## What are you trying to do?

| Task | First command |
| --- | --- |
| [Find a sudden power drain](docs/troubleshooting.md#battery-drain) | `prana explain` |
| See which apps have the graphics card open | `prana gpu clients` |
| [Check for overheating](docs/troubleshooting.md#heat-and-slowdowns) | `prana doctor --only-issues` |
| [Check muffled headphones](docs/troubleshooting.md#bluetooth-audio) | `prana audio bt` |
| Preview a quieter power mode | `prana ctl preset quiet --dry-run` |
| [Preview the travel profile](docs/cli-reference.md#profiles) | `prana profile apply travel --dry-run` |
| Watch power use without changing settings | `prana watch --plain` |

In the interactive dashboard (`prana watch`), `1`, `2` and `3` switch power modes.
On supported machines, `c` changes battery conservation and `a` changes audio
mode. These shortcuts take effect immediately.

Before your next update, [save a snapshot for comparison](docs/troubleshooting.md#compare-settings-across-an-update).
If Prana misses a feature on your laptop, [report a hardware quirk](docs/troubleshooting.md#report-a-hardware-quirk).

## More ways to use Prana

- See the [command reference](docs/cli-reference.md) for the dashboard,
  power profiles, display controls and audio.
- [Check for firmware updates](docs/firmware-architecture.md) from the Linux
  Vendor Firmware Service or Lenovo. Staging an update requires extra tools
  and an explicit `--apply`.
- [Set up a low-battery hook on Omarchy](docs/omarchy-hooks.md).
- [Use Prana from scripts and AI agents](docs/agent-integration.md).
  The local MCP server starts in read-only mode. The [agent skill](docs/agent-integration.md#install-the-agent-skill)
  is optional.

[How it works](docs/architecture-and-blood.md) · [Security](SECURITY.md) · [Contributing](CONTRIBUTING.md) · [Release notes](CHANGELOG.md) · [Build status](https://github.com/mark-groves/prana/actions/workflows/ci.yml) · [MIT license](LICENSE)
