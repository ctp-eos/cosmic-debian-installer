# cosmic-debian-installer

Script to install the COSMIC Desktop on Debian 13 by converting Fedora packages

COSMIC is a new Desktop Environment by System76 written in Rust.

For details see: https://system76.com/cosmic/

## Motivation

I want to test COSMIC regularly, but building (and linking!) a bunch of
optimized release Rust binaries can take (depending on your hardware) hours.

So the shortcut is to just take binary compatible packages from another
distributions.

Fedora 43 seems to match Debian 13 close enough to be able to run their
binaries. And alien is already availabe to convert from rpm to deb.

That way, one can savely remove the installed debian packages again for
cleaning up everything, if COSMIC is no longer wanted.

I consider this a hack, but it in practice it works well - for me ;)

## Requirements

- Debian 13 (trixie) on amd64 or arm64
- Installed packages: libseat1, alien, php-cli, php-xml, sudo (you do not need php for the .sh variant of this script)

## TODO

- Check if installed packages are present
- Clean up cache/ directory if newer packages get downloaded

## Running the script

There are two variants of the installer scripts, Both script should do the same,
the original php script is maintained by @ashimokawa, the shell script was
contributed by @readefries later.

```
php cosmic-debian-installer.php
```

or if you prefer the pure shell script

```
./cosmic-debian-installer.sh
```


## Running COSMIC (assuming gdm3 running here)

- log out of your session
- click on your user, choose COSMIC as session type
- enter your password

## How does this work?

The script does the following:

1) Get the directory listing of https://packages.redhat.com/api/pulp-content/public-copr/ryanabx/cosmic-epoch/fedora-43-YOURARCH/repodata/
2) indentify the the HASH-primary.xml.gz file, fetch the contents and uncompress
3) parse the xml and get the latest urls of packages
4) download packages to cache/ if not already there and install them via alien with sudo in case they are new

## NOTES

- sudo might ask for your password, depending on your configuration
- installing packages with alien takes a long time
