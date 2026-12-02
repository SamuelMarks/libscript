# Linux Packaging Assets (`synthesis/linux/assets/`)

This directory holds optional custom desktop icons (`.svg`, `.png`) and license templates consumed
by `synthesis/linux/synthesize_branding.{sh,cmd}`. When no custom binary icon is present,
`synthesize_branding.{sh,cmd}` procedurally generates deterministic vector `.svg` and raster `.png`
application icons on the fly so zero binary blobs need to be committed to Git.
