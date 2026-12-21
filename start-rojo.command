#!/bin/bash
cd "$(dirname "$0")"
export PATH="$HOME/.rokit/bin:$PATH"
echo "Pulling latest changes..."
git pull --ff-only || { echo "git pull failed. Fix this before starting Rojo."; read -n 1; exit 1; }
rojo serve
