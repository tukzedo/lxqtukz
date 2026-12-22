#!/usr/bin/env bash

##	- Purpose: The memory cap every pipeline script runs under, so a runaway
##	  step dies alone, before the OOM killer reaches for the desktop.
##	- CICD_MEM_CAP is a docker size such as 24g, or none. The default is a
##	  third of the RAM, 4g to 32g. Anything else fails, and nothing starts.
##	  No step has a recorded peak that needs more (none recorded to
##	  2026-11-09).
##	- A step killed at the cap exits 137, and fails.
##	- fMemCap_Init script [args...]
##	    sets memCap, empty for none, and ctrMem[], which every docker run
##	    takes: the cap with no swap, first in line for the OOM killer. Then,
##	    where a user systemd works, runs the script again once, in a user
##	    scope with the same cap, so what runs on the host is capped too.
##	    Containers are dockerd's children, not ours, so they're capped apart.
##	    With no user systemd, as in a container or on a bare runner, the
##	    script carries on as before.
##	- Syntax: source this file after echo.bash; it defines functions only.

##	Copyright © 2026 t00mietum (CryptogID: ปʬϝღถɔ4რఠΔթะ9ƾǝu)
##	Licensed under The MIT License (MIT). Full text at:
##		https://mit-license.org/
##	SPDX-License-Identifier: MIT


memCap=""
ctrMem=()

## Sets memCap, and fails on anything that isn't a size or none.
fMemCap(){
	local kb=""
	memCap="${CICD_MEM_CAP:-}"
	if [[ "${memCap}" == none ]]; then memCap=""; return 0; fi
	if [[ -z "${memCap}" ]]; then
		kb="$(awk '/^MemTotal:/ { print $2 }' /proc/meminfo 2>/dev/null || true)"
		[[ "${kb}" =~ ^[0-9]{1,12}$ ]] || kb=0
		memCap=$((kb / 3 / 1048576)); ((memCap <= 32)) || memCap=32; ((memCap >= 4)) || memCap=4
		memCap+="g"
	fi
	## Matched, never read as arithmetic, so x[$(cmd)] can't run.
	[[ "${memCap}" =~ ^[1-9][0-9]{0,14}[kmgKMG]?$ ]] || return 1
	memCap="${memCap,,}"
}

fMemCap_Init(){ ## script [args...]
	local script="$1"
	shift
	fMemCap || fDie "CICD_MEM_CAP '${CICD_MEM_CAP:-}' isn't a size like 24g, or none"
	ctrMem=()
	# shellcheck disable=2034  ## Read by the scripts that source this.
	[[ -z "${memCap}" ]] || ctrMem=(--memory "${memCap}" --memory-swap "${memCap}" --oom-score-adj 1000)
	## Once: the run in the scope has LXQTUKZ_MEM_SCOPE set. OOMPolicy continue,
	## so a step the kernel kills fails, and the script's traps still run.
	if [[ -n "${memCap}" && -z "${LXQTUKZ_MEM_SCOPE:-}" ]] && command -v choom >/dev/null 2>&1 \
		&& systemd-run --user --scope --quiet true >/dev/null 2>&1; then
		export LXQTUKZ_MEM_SCOPE="${memCap}"
		exec systemd-run --user --scope --quiet -p "MemoryMax=${memCap^^}" -p MemorySwapMax=0 -p OOMPolicy=continue \
			choom -n 1000 -- bash "${script}" "$@"
	fi
}


##	History:
##		- 2026-11-09: Created.
