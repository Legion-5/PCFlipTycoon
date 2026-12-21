#!/bin/bash
cd "$(dirname "$0")"
export PATH="$HOME/.rokit/bin:$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
claude --model opus --effort medium "Read CLAUDE.md and HANDOVER.md, then do 'Start of every session' in HANDOVER.md section 5."
