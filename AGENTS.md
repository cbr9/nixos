# Repository Guidelines

## Version Control
- This is a colocated **Jujutsu (`jj`) + Git** repository. Prefer `jj` commands (`jj status`, `jj diff`, `jj commit`, `jj log`) over `git commit`.
- Always commit atomically (one focused, self-contained change per commit).
- Follow Conventional Commits (e.g. `fix(servarr): ...`, `feat(ssh): ...`, `test(ci): ...`).

## Testing Policy
Test as much as possible, and keep tests fast, deterministic, and offline so they run in `nix flake check` and CI:

- **Every behavioral change or bug fix should add or update a test** when practical:
  - Pure Nix helpers (`lib/`): add unit tests in `tests/lib.nix` using `lib.runTests`.
  - NixOS / Home Manager configuration invariants (networking, firewall/nftables, SSH config, sops secret references, assertions): add checks in `tests/config-invariants.nix`.
  - Runtime networking, firewall, container, or service interactions (e.g. `servarr` NAT/killswitch/WireGuard): add or extend NixOS VM tests (`pkgs.testers.runNixOSTest`) such as `tests/servarr-vm.nix`.
  - Standalone scripts (Python, shell, jj skills): add unit/self-tests and wire them into `tests/default.nix`.
- **Keep `checks` offline and credential-free**:
  - Do not make default flake checks depend on private work repositories. The work configuration lives in the private `andres.busto/nixos-work` repo, fetched by `lib/work-src.nix`, so `dagobah` and `kamino` can only be evaluated with SSH access to it and are not part of the offline checks.
  - Never commit plaintext secrets; encrypt secrets with `sops` into `secrets/*.yaml` and verify key presence via `config-invariants`.
- **Format Nix files**: run `nix fmt` (checked by `nix-lints`, along with `deadnix`).
- **Run relevant checks before committing**:
  - Fast checks: `nix build --no-link -L .#checks.x86_64-linux.{lib-unit,config-invariants,endor-fan-control,jj-consolidate-stack-selftest,jj-split-commit-selftest,jj-ws-selftest,script-lints,nix-lints,deploy-schema}`
  - VM integration test (Linux with KVM): `nix build --no-link -L .#checks.x86_64-linux.servarr-vm`
  - All checks: `nix flake check`
