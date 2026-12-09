#!/bin/sh
set -eu

root_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
secret_dir="$root_dir/.dev/secrets"
backup_dir="$root_dir/.dev/osiris-backups"
key_file="$secret_dir/osiris_backup_key"

if [ ! -d "$secret_dir" ]; then
	printf '%s\n' "Run make dev-init first to create the local development secret directory." >&2
	exit 1
fi
if ! command -v openssl >/dev/null 2>&1; then
	printf '%s\n' "openssl is required to provision the OSIRIS backup key." >&2
	exit 1
fi

umask 077
if [ ! -e "$key_file" ]; then
	openssl rand -out "$key_file" 32
fi
if [ "$(wc -c < "$key_file" | tr -d ' ')" -ne 32 ]; then
	printf '%s\n' "The existing OSIRIS backup key must contain exactly 32 bytes; refusing to replace it." >&2
	exit 1
fi
chmod 600 "$key_file"
mkdir -p "$backup_dir"
chmod 700 "$backup_dir"
