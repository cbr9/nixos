default:
	#!/usr/bin/env bash
	if [[ "$(hostname)" == kamino* ]]; then
		home-manager switch --flake ".#kamino-full"
	elif [[ "$(uname)" == "Darwin" ]]; then
		sudo darwin-rebuild switch --flake .
	else
		sudo nixos-rebuild switch --flake .
	fi

switch:
	#!/usr/bin/env bash
	if [[ "$(hostname)" == kamino* ]]; then
		home-manager switch --flake ".#kamino-full"
	elif [[ "$(uname)" == "Darwin" ]]; then
		sudo darwin-rebuild switch --flake .
	else
		sudo nixos-rebuild switch --flake .
	fi

update:
	#!/usr/bin/env bash
	nix flake update
	if [[ "$(hostname)" == kamino* ]]; then
		home-manager switch --flake ".#kamino-full"
	elif [[ "$(uname)" == "Darwin" ]]; then
		sudo darwin-rebuild switch --flake .
	else
		sudo nixos-rebuild switch --flake .
	fi
